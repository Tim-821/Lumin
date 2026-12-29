import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

enum _EditorMode { simple, pro, external }

enum _SimpleSubTab { adjust, crop, filter, markup }

enum _MarkupTool { pen, marker, arrow }

class _MarkupStroke {
  final _MarkupTool tool;
  final int colorValue;
  final double width;
  final List<Offset> points;

  _MarkupStroke({
    required this.tool,
    required this.colorValue,
    required this.width,
    required this.points,
  });

  Map<String, dynamic> toJson() => {
        'tool': tool.name,
        'color': colorValue,
        'width': width,
        'points': points.map((p) => [p.dx, p.dy]).toList(),
      };

  factory _MarkupStroke.fromJson(Map<String, dynamic> j) {
    final toolName = j['tool'] as String? ?? 'pen';
    final tool = _MarkupTool.values
            .where((t) => t.name == toolName)
            .firstOrNull ??
        _MarkupTool.pen;
    final pts = ((j['points'] as List?) ?? []).map((e) {
      final pair = e as List;
      return Offset((pair[0] as num).toDouble(), (pair[1] as num).toDouble());
    }).toList();
    return _MarkupStroke(
      tool: tool,
      colorValue: (j['color'] as num?)?.toInt() ?? 0xFFFFFFFF,
      width: (j['width'] as num?)?.toDouble() ?? 4.0,
      points: pts,
    );
  }
}

class StudioEditorView extends StatefulWidget {
  final AppState state;

  const StudioEditorView({super.key, required this.state});

  @override
  State<StudioEditorView> createState() => _StudioEditorViewState();
}

class _StudioEditorViewState extends State<StudioEditorView> {
  final FocusNode _focusNode = FocusNode();

  _EditorMode _mode = _EditorMode.simple;
  _SimpleSubTab _simpleSub = _SimpleSubTab.adjust;
  _MarkupTool _markupTool = _MarkupTool.pen;
  int _markupColor = 0xFFFFFFFF;
  double _markupWidth = 4.0;

  late EditParams _params;
  List<_MarkupStroke> _strokes = [];
  _MarkupStroke? _activeStroke;

  bool _holdingOriginal = false;
  bool _saving = false;
  Asset? _fetchedAsset;
  String? _loadedAssetId;

  List<ExternalAppInfo> _externalApps = [];
  bool _loadingApps = false;

  static const _filterPresets = <(String, String)>[
    ('original', '原图'),
    ('vivid', '鲜明'),
    ('warm', '暖调'),
    ('cool', '冷调'),
    ('dramatic', '戏剧'),
    ('film', '胶片'),
    ('mono', '黑白'),
    ('silver', '银盐'),
  ];

  static const _cropAspects = <(String, String)>[
    ('free', '自由'),
    ('1:1', '1:1'),
    ('4:3', '4:3'),
    ('3:2', '3:2'),
    ('16:9', '16:9'),
    ('9:16', '9:16'),
  ];

  static const _swatchColors = <int>[
    0xFFFFFFFF,
    0xFF111113,
    0xFFFF3B30,
    0xFFFF9500,
    0xFFFFCC00,
    0xFF34C759,
    0xFF0A84FF,
    0xFFBF5AF2,
  ];

  @override
  void initState() {
    super.initState();
    _params = EditParams();
    _syncAsset(initial: true);
    _loadExternalApps();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant StudioEditorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAsset();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Asset? get _asset {
    final id = widget.state.editorAssetId;
    if (id == null) return null;
    final found = widget.state.assets.where((a) => a.id == id).firstOrNull;
    if (found != null) return found;
    if (_fetchedAsset?.id == id) return _fetchedAsset;
    return null;
  }

  void _syncAsset({bool initial = false}) {
    final id = widget.state.editorAssetId;
    if (id == null) return;
    if (id == _loadedAssetId && !initial) return;
    _loadedAssetId = id;

    final inList = widget.state.assets.where((a) => a.id == id).firstOrNull;
    if (inList != null) {
      _initParamsFromAsset(inList);
    } else {
      widget.state.api.getAsset(id).then((loaded) {
        if (mounted && loaded != null && widget.state.editorAssetId == id) {
          setState(() {
            _fetchedAsset = loaded;
            _initParamsFromAsset(loaded);
          });
        }
      });
    }
  }

  void _initParamsFromAsset(Asset asset) {
    _params = (asset.editParams ?? EditParams()).clone();
    _strokes = _decodeMarkup(_params.markup);
  }

  List<_MarkupStroke> _decodeMarkup(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => _MarkupStroke.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  String? _encodeMarkup() {
    if (_strokes.isEmpty) return null;
    return jsonEncode(_strokes.map((s) => s.toJson()).toList());
  }

  Future<void> _loadExternalApps() async {
    setState(() => _loadingApps = true);
    final apps = await NativeBridge.listExternalApps();
    if (mounted) {
      setState(() {
        _externalApps = apps;
        _loadingApps = false;
      });
    }
  }

  void _applyAutoEnhance() {
    setState(() {
      _params.exposure = 6;
      _params.brightness = 5;
      _params.contrast = 14;
      _params.highlights = -12;
      _params.shadows = 16;
      _params.saturation = 12;
      _params.sharpness = 18;
    });
    widget.state.showToast('已自动增强');
  }

  void _resetAll() {
    setState(() {
      _params = EditParams();
      _strokes = [];
      _activeStroke = null;
    });
    widget.state.showToast('已复原');
  }

  Future<void> _saveAndClose() async {
    final asset = _asset;
    if (asset == null || _saving) return;
    setState(() => _saving = true);
    _params.markup = _encodeMarkup();
    try {
      await widget.state.saveAssetEdit(asset.id, _params);
      if (mounted) widget.state.closeEditor();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = _asset;
    if (asset == null) {
      return const ColoredBox(
        color: LuminColors.lightboxBg,
        child: Center(
          child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2),
        ),
      );
    }

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.state.closeEditor();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        color: LuminColors.lightboxBg,
        child: Column(
          children: [
            // Topbar
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: _buildTopBar(),
            ),

            // Live GPU Preview Stage
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: _buildPreviewStage(asset),
              ),
            ),

            // Bottom Control Panel
            _buildBottomControls(asset),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        // Cancel pill
        GlassSurface(
          smoked: true,
          height: 36,
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: InkWell(
            onTap: widget.state.closeEditor,
            child: const Center(
              child: Text(
                '取消',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),

        const Spacer(),

        // 3-tab GlassSegmentedControl: 简单 / 专业 / 外接
        GlassSegmentedControl<_EditorMode>(
          smoked: true,
          height: 36,
          value: _mode,
          items: const [
            (_EditorMode.simple, '简单'),
            (_EditorMode.pro, '专业'),
            (_EditorMode.external, '外接'),
          ],
          onChanged: (m) => setState(() => _mode = m),
        ),

        const SizedBox(width: 12),

        // Smoked-glass quick actions pill: 长按对比原图, 旋转, 自动, 复原
        GlassSurface(
          smoked: true,
          height: 36,
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Listener(
                onPointerDown: (_) => setState(() => _holdingOriginal = true),
                onPointerUp: (_) => setState(() => _holdingOriginal = false),
                onPointerCancel: (_) =>
                    setState(() => _holdingOriginal = false),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _holdingOriginal
                        ? Colors.white.withValues(alpha: 0.22)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.compare_rounded,
                          size: 15, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        '原图',
                        style: TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
              GlassIconButton(
                icon: Icons.rotate_90_degrees_cw_rounded,
                smoked: true,
                size: 30,
                iconSize: 16,
                tooltip: '旋转',
                onTap: () => setState(
                  () => _params.rotateDeg = (_params.rotateDeg + 90) % 360,
                ),
              ),
              GlassIconButton(
                icon: Icons.auto_fix_high_rounded,
                smoked: true,
                size: 30,
                iconSize: 16,
                tooltip: '自动',
                onTap: _applyAutoEnhance,
              ),
              GlassIconButton(
                icon: Icons.restart_alt_rounded,
                smoked: true,
                size: 30,
                iconSize: 16,
                tooltip: '复原',
                onTap: _resetAll,
              ),
            ],
          ),
        ),

        const Spacer(),

        // Done button
        GestureDetector(
          onTap: _saving ? null : _saveAndClose,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF1D1D1F),
                    ),
                  )
                : const Text(
                    '完成',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1D1D1F),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewStage(Asset asset) {
    final isMarkupActive =
        _mode == _EditorMode.simple && _simpleSub == _SimpleSubTab.markup;
    final activeEdit = _holdingOriginal ? null : _params;

    final mediaWidget = Center(
      child: AspectRatio(
        aspectRatio: _effectiveAspect(asset),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return Stack(
              fit: StackFit.expand,
              children: [
                // Base image with GPU ColorFiltered + Transform + Vignette
                ClipRect(
                  child: EditedAssetImage(
                    url: widget.state.api.originalUrl(asset.id),
                    edit: activeEdit,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => Image.network(
                      widget.state.api.thumbUrl(asset.id),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                // Subtle film grain overlay
                if (!_holdingOriginal && _params.grain > 0.5)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _GrainPainter(amount: _params.grain),
                    ),
                  ),

                // Crop aspect overlay
                if (!_holdingOriginal && _params.cropAspect != 'free')
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _CropAspectPainter(aspectKey: _params.cropAspect),
                    ),
                  ),

                // Doodle / Markup layer
                if (!_holdingOriginal)
                  CustomPaint(
                    painter: _MarkupPainter(
                      strokes: [
                        ..._strokes,
                        ?_activeStroke,
                      ],
                    ),
                  ),

                // Interactive drawing surface when in 标注 mode
                if (isMarkupActive)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (d) {
                      final norm = Offset(
                        (d.localPosition.dx / size.width).clamp(0.0, 1.0),
                        (d.localPosition.dy / size.height).clamp(0.0, 1.0),
                      );
                      setState(() {
                        _activeStroke = _MarkupStroke(
                          tool: _markupTool,
                          colorValue: _markupColor,
                          width: _markupWidth,
                          points: [norm],
                        );
                      });
                    },
                    onPanUpdate: (d) {
                      if (_activeStroke == null) return;
                      final norm = Offset(
                        (d.localPosition.dx / size.width).clamp(0.0, 1.0),
                        (d.localPosition.dy / size.height).clamp(0.0, 1.0),
                      );
                      setState(() {
                        _activeStroke!.points.add(norm);
                      });
                    },
                    onPanEnd: (_) {
                      if (_activeStroke != null) {
                        setState(() {
                          _strokes.add(_activeStroke!);
                          _activeStroke = null;
                        });
                      }
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );

    return Stack(
      children: [
        mediaWidget,
        if (_holdingOriginal)
          Positioned(
            top: 10,
            left: 0,
            right: 0,
            child: Center(
              child: GlassSurface(
                smoked: true,
                borderRadius: 12,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: const Text(
                  '原图',
                  style: TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }

  double _effectiveAspect(Asset asset) {
    final base = asset.aspectRatio > 0 ? asset.aspectRatio : 1.0;
    final rotated = (_params.rotateDeg % 180) != 0;
    return rotated ? (1.0 / base) : base;
  }

  Widget _buildBottomControls(Asset asset) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      child: GlassSurface(
        smoked: true,
        borderRadius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: switch (_mode) {
          _EditorMode.simple => _buildSimpleControls(),
          _EditorMode.pro => _buildProControls(),
          _EditorMode.external => _buildExternalControls(asset),
        },
      ),
    );
  }

  Widget _buildSimpleControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Sub-tabs: 调节 / 裁切 / 滤镜 / 标注
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _subTabChip(_SimpleSubTab.adjust, '调节', Icons.tune_rounded),
            const SizedBox(width: 8),
            _subTabChip(_SimpleSubTab.crop, '裁切', Icons.crop_rounded),
            const SizedBox(width: 8),
            _subTabChip(_SimpleSubTab.filter, '滤镜', Icons.palette_outlined),
            const SizedBox(width: 8),
            _subTabChip(_SimpleSubTab.markup, '标注', Icons.edit_outlined),
          ],
        ),
        const SizedBox(height: 12),

        switch (_simpleSub) {
          _SimpleSubTab.adjust => _buildSimpleAdjust(),
          _SimpleSubTab.crop => _buildSimpleCrop(),
          _SimpleSubTab.filter => _buildSimpleFilters(),
          _SimpleSubTab.markup => _buildSimpleMarkup(),
        },
      ],
    );
  }

  Widget _subTabChip(_SimpleSubTab tab, String label, IconData icon) {
    final active = _simpleSub == tab;
    return GestureDetector(
      onTap: () => setState(() => _simpleSub = tab),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? Colors.white54 : Colors.white12,
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleAdjust() {
    return Wrap(
      spacing: 20,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        _paramSlider('亮度', _params.brightness, -100, 100,
            (v) => setState(() => _params.brightness = v)),
        _paramSlider('对比度', _params.contrast, -100, 100,
            (v) => setState(() => _params.contrast = v)),
        _paramSlider('饱和度', _params.saturation, -100, 100,
            (v) => setState(() => _params.saturation = v)),
        _paramSlider('暖色', _params.warmth, -100, 100,
            (v) => setState(() => _params.warmth = v)),
        _paramSlider('锐化', _params.sharpness, 0, 100,
            (v) => setState(() => _params.sharpness = v)),
      ],
    );
  }

  Widget _buildSimpleCrop() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _actionChip(
              Icons.rotate_left_rounded,
              '左转',
              () => setState(
                  () => _params.rotateDeg = (_params.rotateDeg + 270) % 360),
            ),
            _actionChip(
              Icons.rotate_right_rounded,
              '右转',
              () => setState(
                  () => _params.rotateDeg = (_params.rotateDeg + 90) % 360),
            ),
            _actionChip(
              Icons.flip_rounded,
              '左右',
              () => setState(() => _params.flipH = !_params.flipH),
              active: _params.flipH,
            ),
            _actionChip(
              Icons.swap_vert_rounded,
              '上下',
              () => setState(() => _params.flipV = !_params.flipV),
              active: _params.flipV,
            ),
            _paramSlider('拉直', _params.tiltDeg, -45, 45,
                (v) => setState(() => _params.tiltDeg = v)),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: _cropAspects.map((entry) {
            final active = _params.cropAspect == entry.$1;
            return GestureDetector(
              onTap: () => setState(() => _params.cropAspect = entry.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.24)
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: active ? Colors.white60 : Colors.white12,
                    width: 0.6,
                  ),
                ),
                child: Text(
                  entry.$2,
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSimpleFilters() {
    return SizedBox(
      height: 56,
      child: Center(
        child: ListView.separated(
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
          itemCount: _filterPresets.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final preset = _filterPresets[i];
            final active = _params.filter == preset.$1;
            return GestureDetector(
              onTap: () => setState(() => _params.filter = preset.$1),
              child: Container(
                width: 68,
                decoration: BoxDecoration(
                  color: active
                      ? Colors.white.withValues(alpha: 0.26)
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? Colors.white : Colors.white12,
                    width: active ? 1.2 : 0.6,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  preset.$2,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSimpleMarkup() {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _actionChip(
          Icons.edit_rounded,
          '画笔',
          () => setState(() => _markupTool = _MarkupTool.pen),
          active: _markupTool == _MarkupTool.pen,
        ),
        _actionChip(
          Icons.brush_rounded,
          '荧光',
          () => setState(() => _markupTool = _MarkupTool.marker),
          active: _markupTool == _MarkupTool.marker,
        ),
        _actionChip(
          Icons.north_east_rounded,
          '箭头',
          () => setState(() => _markupTool = _MarkupTool.arrow),
          active: _markupTool == _MarkupTool.arrow,
        ),
        const SizedBox(width: 6),
        ..._swatchColors.map((hex) {
          final selected = _markupColor == hex;
          return GestureDetector(
            onTap: () => setState(() => _markupColor = hex),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: Color(hex),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? Colors.white : Colors.white30,
                  width: selected ? 2.2 : 1,
                ),
              ),
            ),
          );
        }),
        _paramSlider('粗细', _markupWidth, 2, 16,
            (v) => setState(() => _markupWidth = v)),
        _actionChip(
          Icons.undo_rounded,
          '撤销',
          _strokes.isEmpty
              ? () {}
              : () => setState(() => _strokes.removeLast()),
        ),
        _actionChip(
          Icons.delete_sweep_outlined,
          '清空',
          _strokes.isEmpty
              ? () {}
              : () => setState(() => _strokes.clear()),
        ),
      ],
    );
  }

  Widget _buildProControls() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Live simulated RGB tonal histogram
        Container(
          width: 170,
          height: 96,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12, width: 0.6),
          ),
          child: CustomPaint(
            painter: _HistogramPainter(params: _params),
          ),
        ),
        const SizedBox(width: 16),

        // Full tonal & color parameter sliders
        Expanded(
          child: Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _paramSlider('曝光', _params.exposure, -100, 100,
                  (v) => setState(() => _params.exposure = v)),
              _paramSlider('亮度', _params.brightness, -100, 100,
                  (v) => setState(() => _params.brightness = v)),
              _paramSlider('高光', _params.highlights, -100, 100,
                  (v) => setState(() => _params.highlights = v)),
              _paramSlider('阴影', _params.shadows, -100, 100,
                  (v) => setState(() => _params.shadows = v)),
              _paramSlider('对比度', _params.contrast, -100, 100,
                  (v) => setState(() => _params.contrast = v)),
              _paramSlider('饱和度', _params.saturation, -100, 100,
                  (v) => setState(() => _params.saturation = v)),
              _paramSlider('暖色', _params.warmth, -100, 100,
                  (v) => setState(() => _params.warmth = v)),
              _paramSlider('锐化', _params.sharpness, 0, 100,
                  (v) => setState(() => _params.sharpness = v)),
              _paramSlider('褪色', _params.fade, 0, 100,
                  (v) => setState(() => _params.fade = v)),
              _paramSlider('暗角', _params.vignette, 0, 100,
                  (v) => setState(() => _params.vignette = v)),
              _paramSlider('颗粒', _params.grain, 0, 100,
                  (v) => setState(() => _params.grain = v)),
            ],
          ),
        ),
        const SizedBox(width: 12),

        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _actionChip(Icons.auto_fix_high_rounded, '自动', _applyAutoEnhance),
            const SizedBox(height: 8),
            _actionChip(Icons.restart_alt_rounded, '复原', _resetAll),
          ],
        ),
      ],
    );
  }

  Widget _buildExternalControls(Asset asset) {
    return SizedBox(
      height: 86,
      child: Row(
        children: [
          if (_loadingApps)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: CircularProgressIndicator(
                  color: Colors.white54, strokeWidth: 2),
            )
          else if (_externalApps.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '未检测到外接应用',
                style: TextStyle(fontSize: 12.5, color: Colors.white60),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _externalApps.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final app = _externalApps[i];
                  return GestureDetector(
                    onTap: () => NativeBridge.openInExternalApp(
                      asset.filePath,
                      appPath: app.path,
                    ),
                    child: Container(
                      width: 132,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white12, width: 0.7),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.open_in_new_rounded,
                                  size: 14, color: Colors.white),
                              const Spacer(),
                              if (app.tag.isNotEmpty)
                                Text(
                                  app.tag,
                                  style: const TextStyle(
                                      fontSize: 10.5, color: Colors.white54),
                                ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(width: 12),
          _actionChip(
            Icons.folder_open_rounded,
            '定位',
            () => NativeBridge.revealInFinder(asset.filePath),
          ),
        ],
      ),
    );
  }

  Widget _actionChip(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? Colors.white.withValues(alpha: 0.24)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? Colors.white60 : Colors.white12,
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paramSlider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return SizedBox(
      width: 196,
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 2.5,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                overlayShape: SliderComponentShape.noOverlay,
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 32,
            child: Text(
              '${value.round()}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.white60,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CropAspectPainter extends CustomPainter {
  final String aspectKey;

  _CropAspectPainter({required this.aspectKey});

  @override
  void paint(Canvas canvas, Size size) {
    final targetRatio = switch (aspectKey) {
      '1:1' => 1.0,
      '4:3' => 4.0 / 3.0,
      '3:2' => 3.0 / 2.0,
      '16:9' => 16.0 / 9.0,
      '9:16' => 9.0 / 16.0,
      _ => size.width / math.max(1.0, size.height),
    };

    double cw = size.width;
    double ch = cw / targetRatio;
    if (ch > size.height) {
      ch = size.height;
      cw = ch * targetRatio;
    }
    final cropRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: cw,
      height: ch,
    );

    final maskPath = Path()
      ..addRect(Offset.zero & size)
      ..addRect(cropRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      maskPath,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 0.7;
    for (var i = 1; i <= 2; i++) {
      final dx = cropRect.left + cropRect.width * (i / 3);
      final dy = cropRect.top + cropRect.height * (i / 3);
      canvas.drawLine(
        Offset(dx, cropRect.top),
        Offset(dx, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, dy),
        Offset(cropRect.right, dy),
        gridPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CropAspectPainter oldDelegate) =>
      oldDelegate.aspectKey != aspectKey;
}

class _MarkupPainter extends CustomPainter {
  final List<_MarkupStroke> strokes;

  _MarkupPainter({required this.strokes});

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = Color(s.colorValue).withValues(
          alpha: s.tool == _MarkupTool.marker ? 0.38 : 1.0,
        )
        ..strokeWidth = s.tool == _MarkupTool.marker ? s.width * 2.4 : s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      if (s.tool == _MarkupTool.arrow && s.points.length >= 2) {
        final start = Offset(
          s.points.first.dx * size.width,
          s.points.first.dy * size.height,
        );
        final end = Offset(
          s.points.last.dx * size.width,
          s.points.last.dy * size.height,
        );
        canvas.drawLine(start, end, paint);

        final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
        const headLen = 16.0;
        const headAngle = 0.48;
        final p1 = Offset(
          end.dx - headLen * math.cos(angle - headAngle),
          end.dy - headLen * math.sin(angle - headAngle),
        );
        final p2 = Offset(
          end.dx - headLen * math.cos(angle + headAngle),
          end.dy - headLen * math.sin(angle + headAngle),
        );
        canvas.drawLine(end, p1, paint);
        canvas.drawLine(end, p2, paint);
      } else {
        final path = Path();
        final first = s.points.first;
        path.moveTo(first.dx * size.width, first.dy * size.height);
        for (var i = 1; i < s.points.length; i++) {
          final p = s.points[i];
          path.lineTo(p.dx * size.width, p.dy * size.height);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarkupPainter oldDelegate) => true;
}

class _GrainPainter extends CustomPainter {
  final double amount;

  _GrainPainter({required this.amount});

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = (amount / 100.0 * 0.14).clamp(0.0, 0.18);
    if (alpha <= 0.005) return;
    final rand = math.Random(42);
    final paint = Paint()..color = Colors.white.withValues(alpha: alpha);
    final count = (amount * 14).round().clamp(40, 1200);
    for (var i = 0; i < count; i++) {
      final x = rand.nextDouble() * size.width;
      final y = rand.nextDouble() * size.height;
      canvas.drawRect(Rect.fromLTWH(x, y, 1.3, 1.3), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GrainPainter oldDelegate) =>
      oldDelegate.amount != amount;
}

class _HistogramPainter extends CustomPainter {
  final EditParams params;

  _HistogramPainter({required this.params});

  @override
  void paint(Canvas canvas, Size size) {
    final shift = (params.exposure + params.brightness) / 200.0;
    final spread = (1.0 + params.contrast / 180.0).clamp(0.45, 1.8);
    final warm = params.warmth / 140.0;

    void drawChannel(Color color, double channelShift) {
      final path = Path()..moveTo(0, size.height);
      const bins = 36;
      for (var i = 0; i <= bins; i++) {
        final t = i / bins;
        final x = t * size.width;
        final center = (0.5 + shift + channelShift).clamp(0.15, 0.85);
        final dist = (t - center) * spread * 3.1;
        final bell = math.exp(-dist * dist);
        final wave = 0.86 + 0.14 * math.sin(t * 14 + channelShift * 8);
        final h = (bell * wave * size.height * 0.88).clamp(2.0, size.height);
        path.lineTo(x, size.height - h);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();

      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.28)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    drawChannel(const Color(0xFFFF453A), warm * 0.12);
    drawChannel(const Color(0xFF32D74B), 0.0);
    drawChannel(const Color(0xFF0A84FF), -warm * 0.12);
  }

  @override
  bool shouldRepaint(covariant _HistogramPainter oldDelegate) => true;
}
