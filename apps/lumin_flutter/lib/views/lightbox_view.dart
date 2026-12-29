import 'dart:async';
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class LightboxView extends StatefulWidget {
  final AppState state;

  const LightboxView({super.key, required this.state});

  @override
  State<LightboxView> createState() => _LightboxViewState();
}

class _LightboxViewState extends State<LightboxView>
    with SingleTickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  final TransformationController _transformCtrl = TransformationController();
  final ScrollController _filmstripCtrl = ScrollController();

  bool _hudVisible = true;
  bool _albumPickerOpen = false;
  bool _livePrefsOpen = false;
  Asset? _fetchedAsset;
  String? _lastAssetId;

  // Double-tap zoom state
  Offset _doubleTapPos = Offset.zero;

  // Live Photo motion state
  late final AnimationController _liveAnimCtrl;
  bool _livePlaying = false;

  // Native AVPlayer video playback state
  NativeVideoController? _videoCtrl;
  NativeVideoState _videoState = const NativeVideoState();
  bool _videoMuted = false;
  double _videoSpeed = 1.0;
  Timer? _videoPollTimer;

  // Inline inspector controllers
  bool _editingDate = false;
  bool _editingLocation = false;
  bool _editingDevice = false;
  final TextEditingController _dateCtrl = TextEditingController();
  final TextEditingController _locCtrl = TextEditingController();
  final TextEditingController _devCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _liveAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (widget.state.liveLoop && _livePlaying) {
            _liveAnimCtrl.reverse();
          } else {
            _liveAnimCtrl.reverse().then((_) {
              if (mounted && !widget.state.liveLoop) {
                setState(() => _livePlaying = false);
              }
            });
          }
        } else if (status == AnimationStatus.dismissed &&
            widget.state.liveLoop &&
            _livePlaying) {
          _liveAnimCtrl.forward();
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      _syncCurrentAsset(initial: true);
    });
  }

  @override
  void didUpdateWidget(covariant LightboxView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCurrentAsset();
  }

  @override
  void dispose() {
    _videoPollTimer?.cancel();
    _videoCtrl?.dispose();
    _liveAnimCtrl.dispose();
    _transformCtrl.dispose();
    _filmstripCtrl.dispose();
    _focusNode.dispose();
    _dateCtrl.dispose();
    _locCtrl.dispose();
    _devCtrl.dispose();
    super.dispose();
  }

  Asset? get _currentAsset {
    final id = widget.state.lightboxAssetId;
    if (id == null) return null;
    final fromList = widget.state.assets.where((a) => a.id == id).firstOrNull;
    if (fromList != null) return fromList;
    if (_fetchedAsset?.id == id) return _fetchedAsset;
    return null;
  }

  int get _currentIndex {
    final id = widget.state.lightboxAssetId;
    if (id == null) return -1;
    return widget.state.assets.indexWhere((a) => a.id == id);
  }

  void _syncCurrentAsset({bool initial = false}) {
    final id = widget.state.lightboxAssetId;
    if (id == null) return;
    if (id == _lastAssetId && !initial) return;
    _lastAssetId = id;

    // Reset zoom & overlays when asset changes
    _transformCtrl.value = Matrix4.identity();
    _albumPickerOpen = false;
    _livePrefsOpen = false;
    _editingDate = false;
    _editingLocation = false;
    _editingDevice = false;

    final inList = widget.state.assets.where((a) => a.id == id).firstOrNull;
    if (inList == null) {
      widget.state.api.getAsset(id).then((loaded) {
        if (mounted && loaded != null && widget.state.lightboxAssetId == id) {
          setState(() => _fetchedAsset = loaded);
          _initMediaForAsset(loaded);
        }
      });
    } else {
      _initMediaForAsset(inList);
    }

    _centerFilmstrip();
  }

  void _initMediaForAsset(Asset asset) {
    _videoPollTimer?.cancel();
    _videoState = NativeVideoState(
      durationMs: asset.durationMs ?? 0,
      playing: asset.isVideo,
      rate: _videoSpeed,
      muted: _videoMuted,
    );

    _liveAnimCtrl.stop();
    _liveAnimCtrl.value = 0;
    _livePlaying = false;

    if (asset.isLivePhoto && widget.state.liveAutoPlay) {
      _livePlaying = true;
      _liveAnimCtrl.forward(from: 0);
    } else if (asset.isVideo) {
      _startVideoPolling();
    }
  }

  void _centerFilmstrip() {
    final idx = _currentIndex;
    if (idx < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_filmstripCtrl.hasClients) return;
      const itemSpan = 48.0;
      final viewport = _filmstripCtrl.position.viewportDimension;
      final target = (idx * itemSpan) - (viewport / 2) + (itemSpan / 2);
      final clamped = target.clamp(
        0.0,
        _filmstripCtrl.position.maxScrollExtent,
      );
      _filmstripCtrl.animateTo(
        clamped,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _step(int delta) {
    final list = widget.state.assets;
    if (list.isEmpty) return;
    final idx = _currentIndex;
    if (idx < 0) return;
    final next = idx + delta;
    if (next < 0 || next >= list.length) return;
    widget.state.openLightbox(list[next].id);
  }

  void _startLivePlayback() {
    setState(() => _livePlaying = true);
    _liveAnimCtrl.forward(from: 0);
  }

  void _stopLivePlayback() {
    _liveAnimCtrl.stop();
    _liveAnimCtrl.animateTo(0, duration: const Duration(milliseconds: 180));
    setState(() => _livePlaying = false);
  }

  void _toggleLivePlayback() {
    if (_livePlaying) {
      _stopLivePlayback();
    } else {
      _startLivePlayback();
    }
  }

  void _startVideoPolling() {
    _videoPollTimer?.cancel();
    _videoPollTimer = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      final ctrl = _videoCtrl;
      if (!mounted || ctrl == null || !ctrl.isAttached) return;
      final s = await ctrl.getState();
      if (mounted) {
        setState(() => _videoState = s);
      }
    });
  }

  Future<void> _toggleVideoPlay() async {
    final ctrl = _videoCtrl;
    if (ctrl == null || !ctrl.isAttached) return;
    if (_videoState.playing) {
      await ctrl.pause();
    } else {
      await ctrl.play();
    }
    final s = await ctrl.getState();
    if (mounted) setState(() => _videoState = s);
  }

  Future<void> _cycleVideoSpeed() async {
    const speeds = [1.0, 1.5, 2.0, 0.5];
    final idx = speeds.indexOf(_videoSpeed);
    final next = speeds[(idx + 1) % speeds.length];
    setState(() => _videoSpeed = next);
    await _videoCtrl?.setRate(next);
    widget.state.showToast('${_formatSpeed(next)} 倍速');
  }

  Future<void> _toggleVideoMute() async {
    final next = !_videoMuted;
    setState(() => _videoMuted = next);
    await _videoCtrl?.setMuted(next);
  }

  String _formatSpeed(double sp) {
    if (sp == sp.roundToDouble()) return '${sp.toInt()}x';
    return '${sp}x';
  }

  void _handleDoubleTap() {
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    if (currentScale > 1.05) {
      _transformCtrl.value = Matrix4.identity();
    } else {
      const targetScale = 2.5;
      final x = -_doubleTapPos.dx * (targetScale - 1);
      final y = -_doubleTapPos.dy * (targetScale - 1);
      _transformCtrl.value = Matrix4.identity()
        ..translateByDouble(x, y, 0.0, 1.0)
        ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final asset = _currentAsset;
    if (asset == null) return KeyEventResult.ignored;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft) {
      _step(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _step(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.space) {
      widget.state.closeLightbox();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyI) {
      widget.state.toggleInspector();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF) {
      widget.state.toggleFavorite([asset.id], !asset.isFavorite);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyE) {
      widget.state.openEditor(asset.id);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete || key == LogicalKeyboardKey.backspace) {
      widget.state.trashAssets([asset.id], !asset.isTrashed);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final asset = _currentAsset;
    if (asset == null) {
      return const ColoredBox(
        color: LuminColors.lightboxBg,
        child: Center(
          child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2),
        ),
      );
    }

    final idx = _currentIndex;
    final total = widget.state.assets.length;
    final hasPrev = idx > 0;
    final hasNext = idx >= 0 && idx < total - 1;
    final showInspector = widget.state.showInspector && _hudVisible;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: Material(
        color: LuminColors.lightboxBg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Full-bleed Media Canvas (occupies 100% of screen without squeezing!)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (_albumPickerOpen || _livePrefsOpen) {
                    setState(() {
                      _albumPickerOpen = false;
                      _livePrefsOpen = false;
                    });
                    return;
                  }
                  setState(() => _hudVisible = !_hudVisible);
                },
                onDoubleTapDown: (d) => _doubleTapPos = d.localPosition,
                onDoubleTap: _handleDoubleTap,
                onLongPressStart: asset.isLivePhoto
                    ? (_) => _startLivePlayback()
                    : null,
                onLongPressEnd: asset.isLivePhoto
                    ? (_) => _stopLivePlayback()
                    : null,
                child: InteractiveViewer(
                  transformationController: _transformCtrl,
                  minScale: 1.0,
                  maxScale: 4.0,
                  boundaryMargin: const EdgeInsets.all(80),
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _liveAnimCtrl,
                      builder: (context, child) {
                        final liveScale = _livePlaying
                            ? 1.0 + (_liveAnimCtrl.value * 0.08)
                            : 1.0;
                        return Transform.scale(
                          scale: liveScale,
                          child: child,
                        );
                      },
                      child: SizedBox.expand(
                        child: asset.isVideo
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  EditedAssetImage(
                                    url: widget.state.api.thumbUrl(asset.id),
                                    edit: asset.editParams,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.medium,
                                  ),
                                  NativeVideoView(
                                    url: widget.state.api.originalUrl(asset.id),
                                    autoPlay: true,
                                    muted: _videoMuted,
                                    loop: true,
                                    rate: _videoSpeed,
                                    onControllerCreated: (ctrl) {
                                      _videoCtrl = ctrl;
                                      _startVideoPolling();
                                    },
                                    fallback: EditedAssetImage(
                                      url: widget.state.api.thumbUrl(asset.id),
                                      edit: asset.editParams,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ],
                              )
                            : EditedAssetImage(
                                url: widget.state.api.originalUrl(asset.id),
                                edit: asset.editParams,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                errorBuilder: (_, _, _) => Image.network(
                                  widget.state.api.thumbUrl(asset.id),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.broken_image_outlined,
                                    color: Colors.white38,
                                    size: 48,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 2. Left / Right Side Hover Navigation Arrows
            if (hasPrev)
              Positioned(
                left: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _hudFade(
                    GlassCircleButton(
                      icon: Icons.chevron_left_rounded,
                      smoked: true,
                      size: 38,
                      iconSize: 22,
                      onTap: () => _step(-1),
                    ),
                  ),
                ),
              ),
            if (hasNext)
              Positioned(
                right: showInspector ? 316 : 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _hudFade(
                    GlassCircleButton(
                      icon: Icons.chevron_right_rounded,
                      smoked: true,
                      size: 38,
                      iconSize: 22,
                      onTap: () => _step(1),
                    ),
                  ),
                ),
              ),

            // 3. Bottom Filmstrip Wheel (strictly BELOW media capsules in Z-order)
            if (total > 1)
              Positioned(
                left: 0,
                right: showInspector ? 300 : 0,
                bottom: 16,
                child: _hudFade(_buildFilmstrip(asset)),
              ),

            // 4. Floating Live Photo Pill / Video Bar — strictly ABOVE filmstrip & higher z-order!
            if (asset.isLivePhoto)
              Positioned(
                left: 0,
                right: showInspector ? 300 : 0,
                bottom: total > 1 ? 82 : 24,
                child: _hudFade(_buildLivePhotoControls(asset)),
              )
            else if (asset.isVideo)
              Positioned(
                left: 0,
                right: showInspector ? 300 : 0,
                bottom: total > 1 ? 82 : 24,
                child: _hudFade(_buildVideoControlBar(asset)),
              ),

            // 5. Top Smoked-Glass Unified Bar
            Positioned(
              left: 18,
              right: showInspector ? 318 : 18,
              top: 16,
              child: _hudFade(_buildTopBar(asset)),
            ),

            // 6. Anchored Add-to-Album Popover
            if (_albumPickerOpen && _hudVisible)
              Positioned(
                top: 64,
                right: showInspector ? 380 : 80,
                child: _buildAlbumPopover(asset),
              ),

            // 7. Right 300px Liquid Glass Inspector Panel
            AnimatedPositioned(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              top: 0,
              bottom: 0,
              right: showInspector ? 0 : -310,
              width: 300,
              child: _buildInspectorPanel(asset),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hudFade(Widget child) {
    return AnimatedOpacity(
      opacity: _hudVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 180),
      child: IgnorePointer(ignoring: !_hudVisible, child: child),
    );
  }

  Widget _buildTopBar(Asset asset) {
    final dateText = formatDateLabel(asset.takenAt);
    final locText = asset.locationName?.trim() ?? '';

    return Row(
      children: [
        // Left back pill
        GlassSurface(
          smoked: true,
          height: 38,
          borderRadius: 19,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: InkWell(
            onTap: widget.state.closeLightbox,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: Colors.white),
                SizedBox(width: 4),
                Text(
                  '返回',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Center date & location header
        Expanded(
          child: Center(
            child: GlassSurface(
              smoked: true,
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    dateText.isEmpty ? asset.fileName : dateText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  if (locText.isNotEmpty)
                    Text(
                      locText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Right unified smoked-glass action capsule
        GlassSurface(
          smoked: true,
          height: 38,
          borderRadius: 19,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassIconButton(
                icon: Icons.tune_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                tooltip: '修图',
                onTap: () => widget.state.openEditor(asset.id),
              ),
              GlassIconButton(
                icon: asset.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                color: asset.isFavorite ? const Color(0xFFFF453A) : Colors.white,
                tooltip: '收藏',
                onTap: () =>
                    widget.state.toggleFavorite([asset.id], !asset.isFavorite),
              ),
              GlassIconButton(
                icon: Icons.rotate_right_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                tooltip: '旋转',
                onTap: () => widget.state.rotateAssets90([asset.id]),
              ),
              GlassIconButton(
                icon: Icons.photo_library_outlined,
                smoked: true,
                size: 32,
                iconSize: 17,
                active: _albumPickerOpen,
                tooltip: '相簿',
                onTap: () => setState(() => _albumPickerOpen = !_albumPickerOpen),
              ),
              GlassIconButton(
                icon: Icons.ios_share_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                tooltip: '分享',
                onTap: () => widget.state.openShare(asset.id),
              ),
              GlassIconButton(
                icon: Icons.archive_outlined,
                smoked: true,
                size: 32,
                iconSize: 17,
                active: asset.isArchived,
                tooltip: '归档',
                onTap: () =>
                    widget.state.setArchived([asset.id], !asset.isArchived),
              ),
              GlassIconButton(
                icon: asset.isHidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                smoked: true,
                size: 32,
                iconSize: 17,
                active: asset.isHidden,
                tooltip: '隐藏',
                onTap: () =>
                    widget.state.setHidden([asset.id], !asset.isHidden),
              ),
              GlassIconButton(
                icon: Icons.info_outline_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                active: widget.state.showInspector,
                tooltip: '简介',
                onTap: () => widget.state.toggleInspector(),
              ),
              GlassIconButton(
                icon: Icons.folder_open_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                tooltip: '定位',
                onTap: () => NativeBridge.revealInFinder(asset.filePath),
              ),
              GlassIconButton(
                icon: asset.isTrashed
                    ? Icons.restore_from_trash_rounded
                    : Icons.delete_outline_rounded,
                smoked: true,
                size: 32,
                iconSize: 17,
                color: asset.isTrashed ? Colors.white : const Color(0xFFFF6961),
                tooltip: asset.isTrashed ? '恢复' : '删除',
                onTap: () =>
                    widget.state.trashAssets([asset.id], !asset.isTrashed),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAlbumPopover(Asset asset) {
    return GlassSurface(
      smoked: true,
      width: 220,
      borderRadius: 14,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              '加到相簿',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          const Divider(height: 8, color: Colors.white12),
          if (widget.state.albums.isEmpty)
            const Padding(
              padding: EdgeInsets.all(10),
              child: Text(
                '暂无相簿',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: widget.state.albums.map((a) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      widget.state.addToAlbum(a.id, [asset.id]);
                      setState(() => _albumPickerOpen = false);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 7),
                      child: Row(
                        children: [
                          const Icon(Icons.photo_album_outlined,
                              size: 15, color: Colors.white70),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              a.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, color: Colors.white),
                            ),
                          ),
                          Text(
                            '${a.assetCount}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLivePhotoControls(Asset asset) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_livePrefsOpen)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassSurface(
              smoked: true,
              width: 210,
              borderRadius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _livePrefRow(
                    '翻页自动播放',
                    widget.state.liveAutoPlay,
                    (v) => widget.state.setLivePrefs(autoPlay: v),
                  ),
                  _livePrefRow(
                    '循环播放',
                    widget.state.liveLoop,
                    (v) => widget.state.setLivePrefs(loop: v),
                  ),
                  _livePrefRow(
                    '播放声音',
                    widget.state.liveSound,
                    (v) => widget.state.setLivePrefs(sound: v),
                  ),
                ],
              ),
            ),
          ),
        Center(
          child: GestureDetector(
            onTap: _toggleLivePlayback,
            onLongPress: () => setState(() => _livePrefsOpen = !_livePrefsOpen),
            onSecondaryTap: () =>
                setState(() => _livePrefsOpen = !_livePrefsOpen),
            child: GlassSurface(
              smoked: true,
              height: 30,
              borderRadius: 15,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _livePlaying
                        ? Icons.motion_photos_pause_rounded
                        : Icons.motion_photos_on_rounded,
                    size: 14,
                    color: _livePlaying ? const Color(0xFFFFD60A) : Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _livePlaying ? '停止动态照片' : '查看动态照片',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _livePrefRow(String label, bool val, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
          Transform.scale(
            scale: 0.72,
            child: Switch(
              value: val,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: Colors.white38,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoControlBar(Asset asset) {
    final rawTotal = _videoState.durationMs > 0
        ? _videoState.durationMs
        : (asset.durationMs ?? 12000);
    final totalMs = rawTotal.clamp(1000, 3600000).toDouble();
    final posMs = _videoState.positionMs.toDouble().clamp(0.0, totalMs);
    final playing = _videoState.playing;

    return Center(
      child: GlassSurface(
        smoked: true,
        height: 34,
        borderRadius: 17,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: _toggleVideoPlay,
              onLongPress: _cycleVideoSpeed,
              child: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 19,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${formatDuration(posMs.round())} / ${formatDuration(totalMs.round())}',
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 150,
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 2.5,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 5),
                  overlayShape: SliderComponentShape.noOverlay,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                ),
                child: Slider(
                  value: posMs,
                  min: 0,
                  max: totalMs,
                  onChanged: (v) {
                    setState(() {
                      _videoState = NativeVideoState(
                        positionMs: v.round(),
                        durationMs: _videoState.durationMs,
                        playing: _videoState.playing,
                        rate: _videoState.rate,
                        muted: _videoState.muted,
                      );
                    });
                    _videoCtrl?.seek(v.round());
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _cycleVideoSpeed,
              onLongPress: _cycleVideoSpeed,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _formatSpeed(_videoSpeed),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: _toggleVideoMute,
              child: Icon(
                _videoMuted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                size: 16,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => NativeBridge.openInExternalApp(asset.filePath),
              child: Tooltip(
                message: '系统播放',
                child: Icon(
                  Icons.open_in_new_rounded,
                  size: 15,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilmstrip(Asset current) {
    final list = widget.state.assets;
    return SizedBox(
      height: 54,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ListView.builder(
            controller: _filmstripCtrl,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 180),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final item = list[i];
              final isCurrent = item.id == current.id;
              return GestureDetector(
                onTap: () => widget.state.openLightbox(item.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: isCurrent ? 50 : 40,
                  height: 46,
                  margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isCurrent ? Colors.white : Colors.white24,
                      width: isCurrent ? 2 : 0.6,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4.5),
                    child: EditedAssetImage(
                      url: widget.state.api.thumbUrl(item.id),
                      edit: item.editParams,
                      cacheWidth: 120,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              );
            },
          ),
          // Active needle indicator
          IgnorePointer(
            child: Container(
              width: 2,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspectorPanel(Asset asset) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xCC141418),
            border: const Border(
              left: BorderSide(color: LuminColors.smokedGlassBorder, width: 0.8),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text(
                    '简介',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  GlassIconButton(
                    icon: Icons.close_rounded,
                    smoked: true,
                    size: 28,
                    iconSize: 16,
                    onTap: () => widget.state.toggleInspector(false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    _infoBlock([
                      _infoRow('文件名', asset.fileName),
                      _infoRow(
                        '尺寸',
                        (asset.width > 0 && asset.height > 0)
                            ? '${asset.width} × ${asset.height}'
                            : '—',
                      ),
                      _infoRow('大小', formatBytes(asset.fileSize)),
                      _infoRow('类型', _mediaTypeLabel(asset)),
                      _infoRow('云端', _cloudLabel(asset.cloudStatus)),
                    ]),
                    const SizedBox(height: 12),

                    // Date inline editor
                    _editableSection(
                      title: '日期',
                      value: asset.takenAt,
                      editing: _editingDate,
                      controller: _dateCtrl,
                      hint: '2026-01-01T12:00:00',
                      onEditStart: () {
                        _dateCtrl.text = asset.takenAt;
                        setState(() => _editingDate = true);
                      },
                      onCancel: () => setState(() => _editingDate = false),
                      onSave: () async {
                        final v = _dateCtrl.text.trim();
                        if (v.isNotEmpty) {
                          await widget.state.updateAssetDate([asset.id], v);
                        }
                        if (mounted) setState(() => _editingDate = false);
                      },
                    ),
                    const SizedBox(height: 12),

                    // Location inline editor
                    _editableSection(
                      title: '地点',
                      value: asset.locationName ?? '未标记',
                      editing: _editingLocation,
                      controller: _locCtrl,
                      hint: '输入地点名称',
                      onEditStart: () {
                        _locCtrl.text = asset.locationName ?? '';
                        setState(() => _editingLocation = true);
                      },
                      onCancel: () => setState(() => _editingLocation = false),
                      onSave: () async {
                        final v = _locCtrl.text.trim();
                        await widget.state.updateAssetLocation(
                          [asset.id],
                          name: v.isEmpty ? null : v,
                        );
                        if (mounted) setState(() => _editingLocation = false);
                      },
                    ),
                    const SizedBox(height: 12),

                    // Device inline editor + device preset chips
                    _buildDeviceEditor(asset),
                    const SizedBox(height: 12),

                    // Camera EXIF
                    _infoBlock([
                      if ((asset.cameraMake ?? '').isNotEmpty ||
                          (asset.cameraModel ?? '').isNotEmpty)
                        _infoRow(
                          '相机',
                          [asset.cameraMake, asset.cameraModel]
                              .where((e) => (e ?? '').isNotEmpty)
                              .join(' '),
                        ),
                      if ((asset.lensModel ?? '').isNotEmpty)
                        _infoRow('镜头', asset.lensModel!),
                      if ((asset.focalLength ?? '').isNotEmpty)
                        _infoRow('焦距', asset.focalLength!),
                      if ((asset.aperture ?? '').isNotEmpty)
                        _infoRow('光圈', asset.aperture!),
                      if ((asset.shutterSpeed ?? '').isNotEmpty)
                        _infoRow('快门', asset.shutterSpeed!),
                      if ((asset.iso ?? '').isNotEmpty)
                        _infoRow('ISO', asset.iso!),
                    ]),
                    const SizedBox(height: 12),

                    // Quick add to album chips
                    if (widget.state.albums.isNotEmpty) ...[
                      const Text(
                        '相簿',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: widget.state.albums.map((a) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () =>
                                widget.state.addToAlbum(a.id, [asset.id]),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: Colors.white12, width: 0.6),
                              ),
                              child: Text(
                                '+ ${a.name}',
                                style: const TextStyle(
                                    fontSize: 11.5, color: Colors.white),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceEditor(Asset asset) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '设备',
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  _devCtrl.text = asset.deviceTag ?? '';
                  setState(() => _editingDevice = !_editingDevice);
                },
                child: Text(
                  _editingDevice ? '取消' : '编辑',
                  style: const TextStyle(
                      fontSize: 11.5, color: Color(0xFF64D2FF)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_editingDevice) ...[
            TextField(
              controller: _devCtrl,
              style: const TextStyle(fontSize: 12, color: Colors.white),
              decoration: InputDecoration(
                isDense: true,
                hintText: '输入设备名',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.white38),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () async {
                  final v = _devCtrl.text.trim();
                  await widget.state.updateAssetDevice(
                    [asset.id],
                    v.isEmpty ? null : v,
                  );
                  if (mounted) setState(() => _editingDevice = false);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '保存',
                    style: TextStyle(fontSize: 11.5, color: Colors.white),
                  ),
                ),
              ),
            ),
          ] else
            Text(
              (asset.deviceTag ?? '').isNotEmpty ? asset.deviceTag! : '未标记',
              style: const TextStyle(fontSize: 12.5, color: Colors.white),
            ),
          if (widget.state.devices.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.state.devices.map((d) {
                final selected = asset.deviceTag == d.name;
                return GestureDetector(
                  onTap: () => widget.state.updateAssetDevice(
                    [asset.id],
                    selected ? null : d.name,
                  ),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.24)
                          : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? Colors.white60 : Colors.white12,
                        width: 0.6,
                      ),
                    ),
                    child: Text(
                      d.name,
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _editableSection({
    required String title,
    required String value,
    required bool editing,
    required TextEditingController controller,
    required String hint,
    required VoidCallback onEditStart,
    required VoidCallback onCancel,
    required VoidCallback onSave,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70),
              ),
              const Spacer(),
              GestureDetector(
                onTap: editing ? onCancel : onEditStart,
                child: Text(
                  editing ? '取消' : '编辑',
                  style: const TextStyle(
                      fontSize: 11.5, color: Color(0xFF64D2FF)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (editing) ...[
            TextField(
              controller: controller,
              style: const TextStyle(fontSize: 12, color: Colors.white),
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 12, color: Colors.white38),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: onSave,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '保存',
                    style: TextStyle(fontSize: 11.5, color: Colors.white),
                  ),
                ),
              ),
            ),
          ] else
            Text(
              value,
              style: const TextStyle(fontSize: 12.5, color: Colors.white),
            ),
        ],
      ),
    );
  }

  Widget _infoBlock(List<Widget> rows) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12, width: 0.6),
      ),
      child: Column(children: rows),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Colors.white54),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  String _mediaTypeLabel(Asset a) {
    if (a.isVideo) return '视频';
    if (a.isLivePhoto) return '动态照片';
    return '照片';
  }

  String _cloudLabel(String status) {
    switch (status) {
      case 'synced':
        return '已同步';
      case 'cloud_only':
        return '仅云端';
      default:
        return '仅本地';
    }
  }
}
