import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class LuminTopbar extends StatefulWidget {
  final AppState state;
  final FocusNode? searchFocusNode;

  const LuminTopbar({
    super.key,
    required this.state,
    this.searchFocusNode,
  });

  @override
  State<LuminTopbar> createState() => _LuminTopbarState();
}

class _LuminTopbarState extends State<LuminTopbar> {
  final LayerLink _filterLink = LayerLink();
  final LayerLink _searchLink = LayerLink();
  final LayerLink _albumMenuLink = LayerLink();
  final LayerLink _newAlbumLink = LayerLink();
  final LayerLink _trashDeleteLink = LayerLink();
  final LayerLink _emptyTrashLink = LayerLink();
  final LayerLink _selMoreLink = LayerLink();

  OverlayEntry? _activeOverlay;
  late final FocusNode _internalSearchFocus;
  late final TextEditingController _searchCtrl;
  final TextEditingController _newAlbumCtrl = TextEditingController();
  bool _searchExpanded = false;

  FocusNode get _searchFocus => widget.searchFocusNode ?? _internalSearchFocus;

  @override
  void initState() {
    super.initState();
    _internalSearchFocus = FocusNode();
    _searchCtrl = TextEditingController(text: widget.state.searchQuery);
    _searchExpanded = widget.state.searchQuery.isNotEmpty;
    _searchFocus.addListener(_onSearchFocusChange);
  }

  @override
  void didUpdateWidget(covariant LuminTopbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchFocusNode != widget.searchFocusNode) {
      (oldWidget.searchFocusNode ?? _internalSearchFocus)
          .removeListener(_onSearchFocusChange);
      _searchFocus.addListener(_onSearchFocusChange);
    }
    if (widget.state.searchQuery != _searchCtrl.text && !_searchFocus.hasFocus) {
      _searchCtrl.text = widget.state.searchQuery;
      if (widget.state.searchQuery.isNotEmpty) {
        _searchExpanded = true;
      }
    }
  }

  @override
  void dispose() {
    _closeOverlay();
    _searchFocus.removeListener(_onSearchFocusChange);
    _internalSearchFocus.dispose();
    _searchCtrl.dispose();
    _newAlbumCtrl.dispose();
    super.dispose();
  }

  void _onSearchFocusChange() {
    if (_searchFocus.hasFocus) {
      if (!_searchExpanded) {
        setState(() => _searchExpanded = true);
      }
      _showTagSuggestPopover();
    } else if (_searchCtrl.text.isEmpty) {
      setState(() => _searchExpanded = false);
    }
  }

  void _closeOverlay() {
    _activeOverlay?.remove();
    _activeOverlay = null;
  }

  void _showAnchoredOverlay({
    required LayerLink link,
    required Offset offset,
    required WidgetBuilder builder,
    bool dismissOnTapOutside = true,
  }) {
    _closeOverlay();
    final overlay = Overlay.of(context);
    _activeOverlay = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          if (dismissOnTapOutside)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeOverlay,
                child: const SizedBox.expand(),
              ),
            ),
          CompositedTransformFollower(
            link: link,
            showWhenUnlinked: false,
            offset: offset,
            child: Material(
              color: Colors.transparent,
              child: builder(ctx),
            ),
          ),
        ],
      ),
    );
    overlay.insert(_activeOverlay!);
  }

  bool get _hasActiveFilters {
    final s = widget.state;
    return (s.filterDevice?.isNotEmpty ?? false) ||
        (s.filterMediaType?.isNotEmpty ?? false) ||
        (s.filterCloudStatus?.isNotEmpty ?? false) ||
        s.sortBy != 'taken_at';
  }

  void _toggleFilterPopover() {
    if (_activeOverlay != null) {
      _closeOverlay();
      return;
    }
    _showAnchoredOverlay(
      link: _filterLink,
      offset: const Offset(-130, 42),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPopState) {
          final s = widget.state;
          final c = ctx.lc;
          return GlassSurface(
            width: 300,
            borderRadius: 16,
            blur: 36,
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '筛选',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        s.setFilters(
                          clearDevice: true,
                          clearMediaType: true,
                          clearCloud: true,
                          sort: 'taken_at',
                        );
                        setPopState(() {});
                      },
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Text(
                          '重置',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (s.devices.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '设备',
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _FilterChip(
                        label: '全部',
                        active: s.filterDevice == null,
                        onTap: () {
                          s.setFilters(clearDevice: true);
                          setPopState(() {});
                        },
                      ),
                      ...s.devices.map(
                        (d) => _FilterChip(
                          label: d.name,
                          active: s.filterDevice == d.name,
                          onTap: () {
                            s.setFilters(device: d.name);
                            setPopState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  '类型',
                  style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _FilterChip(
                      label: '全部',
                      active: s.filterMediaType == null,
                      onTap: () {
                        s.setFilters(clearMediaType: true);
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '照片',
                      active: s.filterMediaType == 'photo',
                      onTap: () {
                        s.setFilters(mediaType: 'photo');
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '视频',
                      active: s.filterMediaType == 'video',
                      onTap: () {
                        s.setFilters(mediaType: 'video');
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '动态',
                      active: s.filterMediaType == 'live_photo',
                      onTap: () {
                        s.setFilters(mediaType: 'live_photo');
                        setPopState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '云端',
                  style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _FilterChip(
                      label: '全部',
                      active: s.filterCloudStatus == null,
                      onTap: () {
                        s.setFilters(clearCloud: true);
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '仅本地',
                      active: s.filterCloudStatus == 'local_only',
                      onTap: () {
                        s.setFilters(cloud: 'local_only');
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '已同步',
                      active: s.filterCloudStatus == 'synced',
                      onTap: () {
                        s.setFilters(cloud: 'synced');
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '仅云端',
                      active: s.filterCloudStatus == 'cloud_only',
                      onTap: () {
                        s.setFilters(cloud: 'cloud_only');
                        setPopState(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '排序',
                  style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _FilterChip(
                      label: '最新',
                      active: s.sortBy == 'taken_at',
                      onTap: () {
                        s.setFilters(sort: 'taken_at');
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '最早',
                      active: s.sortBy == 'taken_at_asc',
                      onTap: () {
                        s.setFilters(sort: 'taken_at_asc');
                        setPopState(() {});
                      },
                    ),
                    _FilterChip(
                      label: '最大',
                      active: s.sortBy == 'size_desc',
                      onTap: () {
                        s.setFilters(sort: 'size_desc');
                        setPopState(() {});
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showTagSuggestPopover() {
    _showAnchoredOverlay(
      link: _searchLink,
      offset: const Offset(-10, 42),
      dismissOnTapOutside: true,
      builder: (ctx) => GlassSurface(
        width: 240,
        borderRadius: 14,
        blur: 32,
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '快捷标签',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ctx.lc.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                '#视频',
                '#动态照片',
                '#收藏',
                '#截屏',
                '#RAW',
              ].map((tag) {
                return _FilterChip(
                  label: tag,
                  active: widget.state.searchQuery == tag,
                  onTap: () {
                    _searchCtrl.text = tag;
                    widget.state.setSearch(tag);
                    _closeOverlay();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showNewAlbumPopover() {
    _newAlbumCtrl.clear();
    _showAnchoredOverlay(
      link: _newAlbumLink,
      offset: const Offset(-170, 42),
      builder: (ctx) => GlassSurface(
        width: 224,
        borderRadius: 14,
        blur: 34,
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '新建相簿',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ctx.lc.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 34,
              child: TextField(
                controller: _newAlbumCtrl,
                autofocus: true,
                style: TextStyle(fontSize: 13, color: ctx.lc.textPrimary),
                decoration: InputDecoration(
                  hintText: '相簿名称',
                  hintStyle: TextStyle(fontSize: 12, color: ctx.lc.textTertiary),
                  filled: true,
                  fillColor: ctx.lc.hoverBg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: ctx.lc.hairline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: ctx.lc.hairline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: ctx.lc.accent),
                  ),
                ),
                onSubmitted: (_) async {
                  final name = _newAlbumCtrl.text.trim();
                  _closeOverlay();
                  if (name.isNotEmpty) await widget.state.createAlbum(name);
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _TextPillButton(
                  label: '取消',
                  onTap: _closeOverlay,
                ),
                const SizedBox(width: 6),
                _TextPillButton(
                  label: '新建',
                  primary: true,
                  onTap: () async {
                    final name = _newAlbumCtrl.text.trim();
                    _closeOverlay();
                    if (name.isNotEmpty) await widget.state.createAlbum(name);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAlbumMenuPopover() {
    final albumId = widget.state.activeAlbumId;
    if (albumId == null) return;
    _showAnchoredOverlay(
      link: _albumMenuLink,
      offset: const Offset(-110, 42),
      builder: (ctx) => GlassSurface(
        width: 150,
        borderRadius: 14,
        blur: 32,
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PopoverMenuItem(
              icon: Icons.play_circle_outline_rounded,
              label: '幻灯片',
              onTap: () {
                _closeOverlay();
                if (widget.state.assets.isNotEmpty) {
                  widget.state.openLightbox(widget.state.assets.first.id);
                } else {
                  widget.state.showToast('相簿为空');
                }
              },
            ),
            _PopoverMenuItem(
              icon: Icons.delete_outline_rounded,
              label: '删除相簿',
              danger: true,
              onTap: () async {
                _closeOverlay();
                await widget.state.deleteAlbum(albumId);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showEmptyTrashPopover() {
    _showAnchoredOverlay(
      link: _emptyTrashLink,
      offset: const Offset(-130, 42),
      builder: (ctx) => GlassSurface(
        width: 190,
        borderRadius: 14,
        blur: 34,
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '清空全部已删除项目',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ctx.lc.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _TextPillButton(label: '取消', onTap: _closeOverlay),
                const SizedBox(width: 6),
                _TextPillButton(
                  label: '清空',
                  danger: true,
                  onTap: () async {
                    _closeOverlay();
                    await widget.state.emptyTrash();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSelectionMorePopover(List<String> selected) {
    final s = widget.state;
    final selectedAssets =
        s.assets.where((a) => selected.contains(a.id)).toList();
    final allArchived =
        selectedAssets.isNotEmpty && selectedAssets.every((a) => a.isArchived);
    final allHidden =
        selectedAssets.isNotEmpty && selectedAssets.every((a) => a.isHidden);
    final inTrash = s.currentNav == LuminNav.toolTrash;
    final inAlbum = s.currentNav == LuminNav.album && s.activeAlbumId != null;

    _showAnchoredOverlay(
      link: _selMoreLink,
      offset: const Offset(-132, 42),
      builder: (ctx) => GlassSurface(
        width: 164,
        borderRadius: 14,
        blur: 34,
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected.length >= 2)
              _PopoverMenuItem(
                icon: Icons.compare_rounded,
                label: '对比',
                onTap: () {
                  _closeOverlay();
                  s.openCompare();
                },
              ),
            if (inTrash)
              _PopoverMenuItem(
                icon: Icons.restore_from_trash_rounded,
                label: '恢复',
                onTap: () {
                  _closeOverlay();
                  s.trashAssets(selected, false);
                },
              ),
            if (inAlbum)
              _PopoverMenuItem(
                icon: Icons.remove_circle_outline_rounded,
                label: '移出相簿',
                onTap: () {
                  _closeOverlay();
                  s.removeFromAlbum(s.activeAlbumId!, selected);
                },
              ),
            if (s.albums.isNotEmpty)
              _PopoverMenuItem(
                icon: Icons.photo_album_outlined,
                label: '加入相簿',
                onTap: () => _showAddToAlbumSubPopover(selected),
              ),
            _PopoverMenuItem(
              icon: allArchived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined,
              label: allArchived ? '取消归档' : '归档',
              onTap: () {
                _closeOverlay();
                s.setArchived(selected, !allArchived);
              },
            ),
            _PopoverMenuItem(
              icon: allHidden
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              label: allHidden ? '取消隐藏' : '隐藏',
              onTap: () {
                _closeOverlay();
                s.setHidden(selected, !allHidden);
              },
            ),
            _PopoverMenuItem(
              icon: Icons.cloud_upload_outlined,
              label: '备份',
              onTap: () {
                _closeOverlay();
                s.cloudBackup(selected);
              },
            ),
            _PopoverMenuItem(
              icon: Icons.cleaning_services_outlined,
              label: '释空',
              onTap: () {
                _closeOverlay();
                s.cloudUploadFree(selected);
              },
            ),
            _PopoverMenuItem(
              icon: Icons.cloud_download_outlined,
              label: '召回',
              onTap: () {
                _closeOverlay();
                s.cloudRecall(selected);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddToAlbumSubPopover(List<String> selected) {
    final s = widget.state;
    _showAnchoredOverlay(
      link: _selMoreLink,
      offset: const Offset(-148, 42),
      builder: (ctx) => GlassSurface(
        width: 180,
        borderRadius: 14,
        blur: 34,
        padding: const EdgeInsets.all(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: ListView(
            shrinkWrap: true,
            children: s.albums.map((a) {
              return _PopoverMenuItem(
                icon: Icons.photo_album_outlined,
                label: a.name,
                onTap: () {
                  _closeOverlay();
                  s.addToAlbum(a.id, selected);
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showTrashDeletePopover(List<String> selected) {
    _showAnchoredOverlay(
      link: _trashDeleteLink,
      offset: const Offset(-110, 42),
      builder: (ctx) => GlassSurface(
        width: 156,
        borderRadius: 14,
        blur: 34,
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PopoverMenuItem(
              icon: Icons.laptop_mac_rounded,
              label: '仅删本地',
              onTap: () {
                _closeOverlay();
                widget.state.deleteWithScope(selected, 'local_only');
              },
            ),
            _PopoverMenuItem(
              icon: Icons.cloud_off_outlined,
              label: '仅删云端',
              onTap: () {
                _closeOverlay();
                widget.state.deleteWithScope(selected, 'cloud_only');
              },
            ),
            _PopoverMenuItem(
              icon: Icons.delete_forever_outlined,
              label: '彻底删除',
              danger: true,
              onTap: () {
                _closeOverlay();
                widget.state.deleteWithScope(selected, 'all');
              },
            ),
          ],
        ),
      ),
    );
  }

  String _subtitleText() {
    final s = widget.state;
    if (s.isGridNav) {
      return '${s.totalAssets} 项';
    }
    switch (s.currentNav) {
      case LuminNav.album:
        return '${s.albums.length} 个相簿';
      case LuminNav.memories:
        return '${s.memories.length} 组回忆';
      case LuminNav.toolDuplicates:
        return '${s.duplicates.length} 组重复';
      case LuminNav.sharing:
        return '${s.friends.length} 位好友';
      case LuminNav.places:
        return '${s.assets.length} 个位置';
      case LuminNav.cloud:
        return s.cloudStatus.connected ? '已连接' : '未连接';
      default:
        return '';
    }
  }

  bool get _canGoBack {
    final s = widget.state;
    return (s.currentNav == LuminNav.album && s.activeAlbumId != null) ||
        s.currentNav == LuminNav.folder ||
        s.activeMemoryId != null;
  }

  void _goBack() {
    final s = widget.state;
    if (s.activeMemoryId != null) {
      s.navigate(LuminNav.memories);
    } else if (s.currentNav == LuminNav.album ||
        s.currentNav == LuminNav.folder) {
      s.openAlbumOverview();
    } else {
      s.navigate(LuminNav.library);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final c = context.lc;
    final selected = s.selectedIds.toList();
    final hasSelection = selected.isNotEmpty;
    final subtitle = _subtitleText();

    final selectedAssets = hasSelection
        ? s.assets.where((a) => s.selectedIds.contains(a.id)).toList()
        : const <Asset>[];
    final allSelectedFav =
        selectedAssets.isNotEmpty && selectedAssets.every((a) => a.isFavorite);
    final allSelectedSelected =
        s.assets.isNotEmpty && s.selectedIds.length >= s.totalAssets;

    final topInset = MediaQuery.paddingOf(context).top;
    final compact = LuminSpace.isCompact(context);
    final px = LuminSpace.pageX(context);
    return Container(
      height: LuminColors.topbarHeight + topInset,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            c.topbarVignette,
            c.topbarVignette.withValues(alpha: 0.45),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
      padding: EdgeInsets.fromLTRB(px, topInset + 10, px, 8),
      child: Row(
        children: [
          // Left: traffic light clearance + sidebar toggle (only when collapsed) + back + title
          if (s.sidebarCollapsed) ...[
            if (Platform.isMacOS) const SizedBox(width: 68),
            GlassCircleButton(
              icon: Icons.view_sidebar_outlined,
              size: 36,
              iconSize: 17,
              tooltip: '边栏',
              onTap: s.toggleSidebar,
            ),
          ],
          if (_canGoBack) ...[
            const SizedBox(width: 8),
            GlassCircleButton(
              icon: Icons.chevron_left_rounded,
              size: 36,
              iconSize: 20,
              tooltip: '返回',
              onTap: _goBack,
            ),
          ],
          if (s.sidebarCollapsed || _canGoBack) const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.currentTitle,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: c.textPrimary,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: c.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),

          const Spacer(),

          // Center: zoom + scale segmented control + aspect/filter/upload
          if (s.isGridNav && !compact) ...[
            Flexible(
              fit: FlexFit.loose,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GlassSurface(
                      height: 36,
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlassIconButton(
                            icon: Icons.remove_rounded,
                            size: 28,
                            iconSize: 17,
                            tooltip: '缩小',
                            onTap: s.zoomLevel < 6 ? () => s.changeZoom(1) : null,
                          ),
                          Container(
                            width: 1,
                            height: 14,
                            color: c.hairline,
                          ),
                          GlassIconButton(
                            icon: Icons.add_rounded,
                            size: 28,
                            iconSize: 17,
                            tooltip: '放大',
                            onTap: s.zoomLevel > 1 ? () => s.changeZoom(-1) : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassSegmentedControl<ViewScale>(
                      height: 36,
                      value: s.viewScale,
                      items: const [
                        (ViewScale.years, '年'),
                        (ViewScale.months, '月'),
                        (ViewScale.all, '所有照片'),
                      ],
                      onChanged: s.setViewScale,
                    ),
                    const SizedBox(width: 8),
                    GlassSurface(
                      height: 36,
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlassIconButton(
                            icon: s.squareAspect
                                ? Icons.aspect_ratio_rounded
                                : Icons.crop_square_rounded,
                            size: 28,
                            iconSize: 16,
                            active: !s.squareAspect,
                            tooltip: '比例',
                            onTap: s.toggleSquareAspect,
                          ),
                          CompositedTransformTarget(
                            link: _filterLink,
                            child: GlassIconButton(
                              icon: Icons.tune_rounded,
                              size: 28,
                              iconSize: 16,
                              active: _hasActiveFilters,
                              tooltip: '筛选',
                              onTap: _toggleFilterPopover,
                            ),
                          ),
                          GlassIconButton(
                            icon: Icons.file_upload_outlined,
                            size: 28,
                            iconSize: 16,
                            tooltip: '上传',
                            onTap: s.uploadFromPicker,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const Spacer(),

          // Right: selection chip & actions + view context actions + expandable search
          if (hasSelection) ...[
            GlassSurface(
              height: 36,
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TextPillButton(
                    label: allSelectedSelected ? '取消' : '全选',
                    onTap: allSelectedSelected
                        ? s.clearSelection
                        : s.selectAllInCurrentView,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${selected.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 2),
                  GlassIconButton(
                    icon: Icons.close_rounded,
                    size: 24,
                    iconSize: 14,
                    tooltip: '取消',
                    onTap: s.clearSelection,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GlassSurface(
              height: 36,
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassIconButton(
                    icon: Icons.info_outline_rounded,
                    size: 28,
                    iconSize: 16,
                    tooltip: '简介',
                    onTap: () {
                      s.openLightbox(selected.first);
                      s.toggleInspector(true);
                    },
                  ),
                  GlassIconButton(
                    icon: Icons.ios_share_rounded,
                    size: 28,
                    iconSize: 16,
                    tooltip: '分享',
                    onTap: () => s.openShare(selected.first),
                  ),
                  GlassIconButton(
                    icon: allSelectedFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 28,
                    iconSize: 16,
                    active: allSelectedFav,
                    tooltip: '收藏',
                    onTap: () => s.toggleFavorite(selected, !allSelectedFav),
                  ),
                  GlassIconButton(
                    icon: Icons.rotate_right_rounded,
                    size: 28,
                    iconSize: 16,
                    tooltip: '旋转',
                    onTap: () => s.rotateAssets90(selected),
                  ),
                  if (s.currentNav == LuminNav.toolTrash)
                    CompositedTransformTarget(
                      link: _trashDeleteLink,
                      child: GlassIconButton(
                        icon: Icons.delete_outline_rounded,
                        size: 28,
                        iconSize: 16,
                        color: c.danger,
                        tooltip: '删除',
                        onTap: () => _showTrashDeletePopover(selected),
                      ),
                    )
                  else
                    GlassIconButton(
                      icon: Icons.delete_outline_rounded,
                      size: 28,
                      iconSize: 16,
                      color: c.danger,
                      tooltip: '删除',
                      onTap: () => s.trashAssets(selected, true),
                    ),
                  CompositedTransformTarget(
                    link: _selMoreLink,
                    child: GlassIconButton(
                      icon: Icons.more_horiz_rounded,
                      size: 28,
                      iconSize: 16,
                      tooltip: '更多',
                      onTap: () => _showSelectionMorePopover(selected),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],

          if (s.currentNav == LuminNav.toolTrash && s.assets.isNotEmpty) ...[
            CompositedTransformTarget(
              link: _emptyTrashLink,
              child: GlassSurface(
                height: 36,
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: _showEmptyTrashPopover,
                    child: Center(
                      child: Text(
                        '清空',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.danger,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],

          if (s.currentNav == LuminNav.toolHidden && s.hiddenUnlocked) ...[
            GlassSurface(
              height: 36,
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: s.lockHidden,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          size: 14, color: c.textPrimary),
                      const SizedBox(width: 5),
                      Text(
                        '锁定',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],

          if (s.currentNav == LuminNav.toolSync) ...[
            GlassSurface(
              height: 36,
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: s.scanStatus.running ? null : s.triggerScan,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sync_rounded, size: 15, color: c.accent),
                      const SizedBox(width: 5),
                      Text(
                        s.scanStatus.running ? '扫描中' : '扫描',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],

          if (s.currentNav == LuminNav.album && s.activeAlbumId == null) ...[
            CompositedTransformTarget(
              link: _newAlbumLink,
              child: GlassCircleButton(
                icon: Icons.add_rounded,
                size: 36,
                iconSize: 18,
                tooltip: '新建相簿',
                onTap: _showNewAlbumPopover,
              ),
            ),
            const SizedBox(width: 8),
          ],

          if (s.currentNav == LuminNav.album && s.activeAlbumId != null) ...[
            CompositedTransformTarget(
              link: _albumMenuLink,
              child: GlassCircleButton(
                icon: Icons.more_horiz_rounded,
                size: 36,
                iconSize: 18,
                tooltip: '更多',
                onTap: _showAlbumMenuPopover,
              ),
            ),
            const SizedBox(width: 8),
          ],

          // Expandable Search Pill
          CompositedTransformTarget(
            link: _searchLink,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: _searchExpanded ? 230 : 36,
              height: 36,
              child: GlassSurface(
                height: 36,
                borderRadius: 18,
                child: _searchExpanded
                    ? Row(
                        children: [
                          const SizedBox(width: 11),
                          Icon(
                            Icons.search_rounded,
                            size: 15,
                            color: c.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              focusNode: _searchFocus,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: '搜索或 #标签',
                                hintStyle: TextStyle(
                                  fontSize: 12.5,
                                  color: c.textTertiary,
                                ),
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (v) {
                                setState(() {});
                                s.setSearch(v);
                              },
                              onSubmitted: (v) {
                                _closeOverlay();
                                s.setSearch(v);
                              },
                            ),
                          ),
                          if (_searchCtrl.text.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                s.setSearch('');
                                setState(() {});
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  Icons.cancel_rounded,
                                  size: 15,
                                  color: c.textTertiary,
                                ),
                              ),
                            )
                          else
                            GestureDetector(
                              onTap: () {
                                _closeOverlay();
                                _searchFocus.unfocus();
                                setState(() => _searchExpanded = false);
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 15,
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                        ],
                      )
                    : GlassIconButton(
                        icon: Icons.search_rounded,
                        size: 36,
                        iconSize: 17,
                        tooltip: '搜索',
                        onTap: () {
                          setState(() => _searchExpanded = true);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _searchFocus.requestFocus();
                          });
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active ? c.accent : c.hoverBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: active ? Colors.white : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _TextPillButton extends StatelessWidget {
  final String label;
  final bool primary;
  final bool danger;
  final VoidCallback onTap;

  const _TextPillButton({
    required this.label,
    this.primary = false,
    this.danger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary
                ? c.accent
                : (danger ? c.danger : c.hoverBg),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: (primary || danger) ? Colors.white : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PopoverMenuItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final VoidCallback onTap;

  const _PopoverMenuItem({
    required this.icon,
    required this.label,
    this.danger = false,
    required this.onTap,
  });

  @override
  State<_PopoverMenuItem> createState() => _PopoverMenuItemState();
}

class _PopoverMenuItemState extends State<_PopoverMenuItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final fg = widget.danger ? c.danger : c.textPrimary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _hovered ? c.hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 15, color: fg),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
