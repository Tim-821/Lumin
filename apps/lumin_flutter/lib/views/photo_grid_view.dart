import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class PhotoGridView extends StatefulWidget {
  final AppState state;

  const PhotoGridView({super.key, required this.state});

  @override
  State<PhotoGridView> createState() => _PhotoGridViewState();
}

class _PhotoGridViewState extends State<PhotoGridView> {
  double _pinchAccum = 1.0;

  AppState get s => widget.state;

  List<Asset> get _selectedAssets {
    final ids = s.selectedIds;
    return s.assets.where((a) => ids.contains(a.id)).toList();
  }

  Map<String, List<Asset>> _groupAssets(String Function(Asset) keyOf) {
    final map = <String, List<Asset>>{};
    for (final a in s.assets) {
      final k = keyOf(a);
      map.putIfAbsent(k, () => []).add(a);
    }
    return map;
  }

  String _yearKey(Asset a) => a.takenAt.length >= 4 ? a.takenAt.substring(0, 4) : '未知';

  String _monthKey(Asset a) => a.takenAt.length >= 7 ? a.takenAt.substring(0, 7) : '未知';

  String _dayKey(Asset a) => a.takenAt.length >= 10 ? a.takenAt.substring(0, 10) : '未知';

  void _onScaleStart(ScaleStartDetails _) {
    _pinchAccum = 1.0;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount < 2) return;
    final ratio = details.scale / _pinchAccum;
    if (ratio > 1.2) {
      s.changeZoom(-1);
      _pinchAccum = details.scale;
    } else if (ratio < 0.82) {
      s.changeZoom(1);
      _pinchAccum = details.scale;
    }
  }

  Future<void> _pickAlbumAndAdd(List<String> assetIds) async {
    if (assetIds.isEmpty) return;
    if (s.albums.isEmpty) {
      s.showToast('暂无相簿');
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => _PickerDialog(
        title: '相簿',
        items: s.albums.map((a) => (a.id, a.name)).toList(),
      ),
    );
    if (chosen != null) await s.addToAlbum(chosen, assetIds);
  }

  Future<void> _editDateDialog(List<String> ids) async {
    final ctrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final val = await showDialog<String>(
      context: context,
      builder: (ctx) => _TextInputDialog(title: '日期', controller: ctrl, hint: '2026-01-01'),
    );
    if (val != null && val.trim().isNotEmpty) {
      final raw = val.trim();
      final iso = raw.contains('T') ? raw : '${raw}T12:00:00Z';
      await s.updateAssetDate(ids, iso);
    }
  }

  Future<void> _editLocationDialog(List<String> ids) async {
    final ctrl = TextEditingController();
    final val = await showDialog<String>(
      context: context,
      builder: (ctx) => _TextInputDialog(title: '地点', controller: ctrl, hint: '城市或地址'),
    );
    if (val != null && val.trim().isNotEmpty) {
      await s.updateAssetLocation(ids, name: val.trim());
    }
  }

  Future<void> _editDeviceDialog(List<String> ids) async {
    final items = s.devices.map((d) => (d.name, d.name)).toList();
    if (items.isEmpty) {
      final ctrl = TextEditingController();
      final val = await showDialog<String>(
        context: context,
        builder: (ctx) => _TextInputDialog(title: '设备', controller: ctrl, hint: '设备名称'),
      );
      if (val != null) await s.updateAssetDevice(ids, val.trim().isEmpty ? null : val.trim());
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => _PickerDialog(title: '设备', items: items),
    );
    if (chosen != null) await s.updateAssetDevice(ids, chosen);
  }

  Future<void> _confirmEmptyTrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('清空', style: TextStyle(color: ctx.lc.danger)),
          ),
        ],
      ),
    );
    if (ok == true) await s.emptyTrash();
  }

  Future<void> _showDeleteScopeDialog(List<String> ids) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = ctx.lc;
        return SimpleDialog(
          title: const Text('删除'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'trash'),
              child: const Text('移至回收站'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'local_only'),
              child: const Text('仅本地'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'cloud_only'),
              child: const Text('仅云端'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'both'),
              child: Text('双端删除', style: TextStyle(color: c.danger)),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx),
              child: Text('取消', style: TextStyle(color: c.textSecondary)),
            ),
          ],
        );
      },
    );
    if (choice == null) return;
    if (choice == 'trash') {
      await s.trashAssets(ids, true);
    } else {
      await s.deleteWithScope(ids, choice);
    }
  }

  Future<void> _exportSelected() async {
    final dir = await NativeBridge.pickFolder();
    if (dir == null || dir.isEmpty) return;
    final count = await s.exportAssetsToFolder(_selectedAssets, dir);
    s.showToast('已导出 $count 项');
  }

  Future<void> _showTileMenu(TapDownDetails details, Asset asset) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final pos = RelativeRect.fromRect(
      details.globalPosition & const Size(1, 1),
      Offset.zero & overlay.size,
    );
    final selected = await showMenu<String>(
      context: context,
      position: pos,
      items: [
        const PopupMenuItem(value: 'view', child: Text('查看')),
        const PopupMenuItem(value: 'edit', child: Text('修图')),
        PopupMenuItem(value: 'fav', child: Text(asset.isFavorite ? '取消收藏' : '收藏')),
        const PopupMenuItem(value: 'album', child: Text('加入相簿')),
        const PopupMenuItem(value: 'rotate', child: Text('旋转')),
        const PopupMenuItem(value: 'share', child: Text('分享')),
        PopupMenuItem(value: 'archive', child: Text(asset.isArchived ? '取消归档' : '归档')),
        PopupMenuItem(value: 'hide', child: Text(asset.isHidden ? '取消隐藏' : '隐藏')),
        const PopupMenuItem(value: 'reveal', child: Text('访达显示')),
        PopupMenuItem(
          value: asset.isTrashed ? 'restore' : 'trash',
          child: Text(
            asset.isTrashed ? '恢复' : '删除',
            style: TextStyle(color: asset.isTrashed ? null : context.lc.danger),
          ),
        ),
      ],
    );
    if (selected == null) return;
    switch (selected) {
      case 'view':
        s.openLightbox(asset.id);
      case 'edit':
        s.openEditor(asset.id);
      case 'fav':
        await s.toggleFavorite([asset.id], !asset.isFavorite);
      case 'album':
        await _pickAlbumAndAdd([asset.id]);
      case 'rotate':
        await s.rotateAssets90([asset.id]);
      case 'share':
        s.openShare(asset.id);
      case 'archive':
        await s.setArchived([asset.id], !asset.isArchived);
      case 'hide':
        await s.setHidden([asset.id], !asset.isHidden);
      case 'reveal':
        await NativeBridge.revealInFinder(asset.filePath);
      case 'restore':
        await s.trashAssets([asset.id], false);
      case 'trash':
        await s.trashAssets([asset.id], true);
    }
  }

  Widget? _buildContextStrip() {
    final c = context.lc;
    final buttons = <Widget>[];
    if (s.currentNav == LuminNav.toolTrash && s.assets.isNotEmpty) {
      buttons.add(_StripButton(
        label: '恢复全部',
        icon: Icons.restore_rounded,
        onTap: () => s.trashAssets(s.assets.map((a) => a.id).toList(), false),
      ));
      buttons.add(_StripButton(
        label: '清空',
        icon: Icons.delete_forever_rounded,
        color: c.danger,
        onTap: _confirmEmptyTrash,
      ));
    } else if (s.currentNav == LuminNav.toolHidden) {
      buttons.add(_StripButton(
        label: '重新锁定',
        icon: Icons.lock_rounded,
        onTap: s.lockHidden,
      ));
    } else if (s.currentNav == LuminNav.toolArchive && s.assets.isNotEmpty) {
      buttons.add(_StripButton(
        label: '取消归档',
        icon: Icons.unarchive_rounded,
        onTap: () => s.setArchived(s.assets.map((a) => a.id).toList(), false),
      ));
    } else if (s.currentNav == LuminNav.album && s.activeAlbumId != null) {
      buttons.add(_StripButton(
        label: '返回相簿',
        icon: Icons.arrow_back_rounded,
        onTap: s.openAlbumOverview,
      ));
    }
    if (buttons.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: buttons),
    );
  }

  Widget _buildOverviewCards(
    Map<String, List<Asset>> groups,
    void Function() onTapGroup,
    double width,
  ) {
    final keys = groups.keys.toList();
    final cols = math.max(2, math.min(6, (width / 230).floor()));
    final c = context.lc;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 1.08,
        ),
        delegate: SliverChildBuilderDelegate((ctx, i) {
          final k = keys[i];
          final list = groups[k]!;
          final cover = list.first;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onTapGroup,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: c.tileBg),
                    EditedAssetImage(
                      url: s.api.thumbUrl(cover.id),
                      edit: cover.editParams,
                      cacheWidth: 600,
                      errorBuilder: (_, _, _) => Center(
                        child: Icon(Icons.photo_rounded, color: c.textTertiary),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x99000000)],
                          stops: [0.45, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            k,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${list.length}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }, childCount: keys.length),
      ),
    );
  }

  Widget _buildBatchBar() {
    final ids = s.selectedIds.toList();
    final c = context.lc;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 18,
      child: Center(
        child: GlassSurface(
          height: 46,
          borderRadius: 23,
          blur: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '已选 ${ids.length} 项',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textPrimary),
                  ),
                ),
                _BarBtn(label: '全选', onTap: s.selectAllInCurrentView),
                _BarBtn(label: '取消', onTap: s.clearSelection),
                const _BarDivider(),
                _BarBtn(label: '收藏', onTap: () => s.toggleFavorite(ids, true)),
                _BarBtn(label: '相簿', onTap: () => _pickAlbumAndAdd(ids)),
                if (s.currentNav == LuminNav.album && s.activeAlbumId != null)
                  _BarBtn(
                    label: '移出',
                    onTap: () => s.removeFromAlbum(s.activeAlbumId!, ids),
                  ),
                _BarBtn(
                  label: '对比',
                  onTap: ids.length >= 2 ? s.openCompare : null,
                ),
                _BarBtn(label: '日期', onTap: () => _editDateDialog(ids)),
                _BarBtn(label: '地点', onTap: () => _editLocationDialog(ids)),
                _BarBtn(label: '设备', onTap: () => _editDeviceDialog(ids)),
                _BarBtn(label: '旋转', onTap: () => s.rotateAssets90(ids)),
                _BarBtn(
                  label: s.currentNav == LuminNav.toolArchive ? '取消归档' : '归档',
                  onTap: () => s.setArchived(ids, s.currentNav != LuminNav.toolArchive),
                ),
                _BarBtn(
                  label: s.currentNav == LuminNav.toolHidden ? '取消隐藏' : '隐藏',
                  onTap: () => s.setHidden(ids, s.currentNav != LuminNav.toolHidden),
                ),
                PopupMenuButton<String>(
                  tooltip: '',
                  onSelected: (v) {
                    if (v == 'backup') s.cloudBackup(ids);
                    if (v == 'free') s.cloudUploadFree(ids);
                    if (v == 'recall') s.cloudRecall(ids);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'backup', child: Text('备份')),
                    PopupMenuItem(value: 'free', child: Text('释空')),
                    PopupMenuItem(value: 'recall', child: Text('召回')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      '云端',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: c.textPrimary),
                    ),
                  ),
                ),
                _BarBtn(label: '导出', onTap: _exportSelected),
                _BarBtn(
                  label: '删除',
                  color: c.danger,
                  onTap: () => _showDeleteScopeDialog(ids),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    if (s.loading && s.assets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (s.assets.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_library_outlined, size: 42, color: c.textTertiary),
            const SizedBox(height: 10),
            Text('暂无项目', style: TextStyle(fontSize: 14, color: c.textSecondary)),
          ],
        ),
      );
    }

    final hasSelection = s.selectedIds.isNotEmpty;
    final topPad = LuminSpace.pageTop(context);
    final bottomPad = hasSelection ? 96.0 : 28.0;
    final strip = _buildContextStrip();

    return Stack(
      children: [
        LayoutBuilder(
          builder: (ctx, constraints) {
            final width = constraints.maxWidth;
            final px = LuminSpace.pageX(ctx);
            final gap = LuminSpace.gridGap(ctx);
            final isCompact = width < 600;
            final cols = isCompact
                ? math.max(2, math.min(6, s.zoomLevel))
                : math.max(
                    2,
                    math.min(
                      12,
                      ((width - px * 2) / (340 - s.zoomLevel * 38)).floor(),
                    ),
                  );
            final aspect = s.squareAspect ? 1.0 : 1.15;

            final slivers = <Widget>[
              SliverToBoxAdapter(child: SizedBox(height: topPad)),
              if (strip != null) SliverToBoxAdapter(child: strip),
            ];

            if (s.viewScale == ViewScale.years) {
              slivers.add(_buildOverviewCards(
                _groupAssets(_yearKey),
                () => s.setViewScale(ViewScale.months),
                width,
              ));
            } else if (s.viewScale == ViewScale.months) {
              slivers.add(_buildOverviewCards(
                _groupAssets(_monthKey),
                () => s.setViewScale(ViewScale.all),
                width,
              ));
            } else {
              final groups = _groupAssets(_dayKey);
              for (final entry in groups.entries) {
                final groupAssets = entry.value;
                final groupIds = groupAssets.map((a) => a.id).toList();
                final allChecked = groupIds.every(s.selectedIds.contains);
                slivers.add(
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(px, 16, px, 8),
                      child: Row(
                        children: [
                          MonochromeCheckCircle(
                            checked: allChecked,
                            size: 18,
                            onTap: () => s.toggleSelectGroup(groupIds),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatDateLabel(entry.key),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${groupAssets.length}',
                            style: TextStyle(fontSize: 12, color: c.textTertiary),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                slivers.add(
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: px),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: gap,
                        crossAxisSpacing: gap,
                        childAspectRatio: aspect,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, i) {
                          final asset = groupAssets[i];
                          return _AssetTile(
                            asset: asset,
                            thumbUrl: s.api.thumbUrl(asset.id),
                            selected: s.selectedIds.contains(asset.id),
                            selectionMode: hasSelection,
                            onTap: () {
                              if (hasSelection) {
                                s.toggleSelect(asset.id);
                              } else {
                                s.openLightbox(asset.id);
                              }
                            },
                            onDoubleTap: () => s.openLightbox(asset.id),
                            onToggleSelect: () => s.toggleSelect(asset.id),
                            onExpand: () => s.openLightbox(asset.id),
                            onSecondaryTapDown: (d) => _showTileMenu(d, asset),
                          );
                        },
                        childCount: groupAssets.length,
                      ),
                    ),
                  ),
                );
              }
            }

            slivers.add(SliverToBoxAdapter(child: SizedBox(height: bottomPad)));

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              child: CustomScrollView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(1400),
                slivers: slivers,
              ),
            );
          },
        ),
        if (hasSelection) _buildBatchBar(),
      ],
    );
  }
}

class _AssetTile extends StatefulWidget {
  final Asset asset;
  final String thumbUrl;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final VoidCallback onToggleSelect;
  final VoidCallback onExpand;
  final GestureTapDownCallback onSecondaryTapDown;

  const _AssetTile({
    required this.asset,
    required this.thumbUrl,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onDoubleTap,
    required this.onToggleSelect,
    required this.onExpand,
    required this.onSecondaryTapDown,
  });

  @override
  State<_AssetTile> createState() => _AssetTileState();
}

class _AssetTileState extends State<_AssetTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final a = widget.asset;
    final showCheck = _hovered || widget.selectionMode || widget.selected;
    final showExpand = _hovered || widget.selected;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onDoubleTap: widget.onDoubleTap,
        onSecondaryTapDown: widget.onSecondaryTapDown,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(LuminColors.tileRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: c.tileBg),
              EditedAssetImage(
                url: widget.thumbUrl,
                edit: a.editParams,
                fit: BoxFit.cover,
                cacheWidth: 420,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(Icons.broken_image_outlined, size: 20, color: c.textTertiary),
                ),
              ),
              if (widget.selected)
                IgnorePointer(
                  child: ColoredBox(color: Colors.white.withValues(alpha: 0.22)),
                ),
              if (showCheck)
                Positioned(
                  top: 6,
                  left: 6,
                  child: MonochromeCheckCircle(
                    checked: widget.selected,
                    size: 20,
                    onTap: widget.onToggleSelect,
                  ),
                ),
              if (a.isFavorite || a.isLivePhoto)
                Positioned(
                  bottom: 6,
                  left: 6,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (a.isFavorite)
                        const Icon(Icons.favorite_rounded, size: 14, color: Colors.white),
                      if (a.isFavorite && a.isLivePhoto) const SizedBox(width: 4),
                      if (a.isLivePhoto)
                        const Icon(Icons.motion_photos_on_rounded, size: 14, color: Colors.white),
                    ],
                  ),
                ),
              Positioned(
                bottom: 6,
                right: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (a.isVideo)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: LuminColors.smokedGlassBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: LuminColors.smokedGlassBorder, width: 0.5),
                        ),
                        child: Text(
                          formatDuration(a.durationMs),
                          style: const TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w500),
                        ),
                      ),
                    if (a.isVideo && showExpand) const SizedBox(width: 4),
                    if (showExpand)
                      GestureDetector(
                        onTap: widget.onExpand,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: LuminColors.smokedGlassBg,
                            border: Border.all(color: LuminColors.smokedGlassBorder, width: 0.5),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(Icons.open_in_full_rounded, size: 12, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CompareModal extends StatefulWidget {
  final AppState state;

  const CompareModal({super.key, required this.state});

  @override
  State<CompareModal> createState() => _CompareModalState();
}

class _CompareModalState extends State<CompareModal> {
  AppState get s => widget.state;

  @override
  Widget build(BuildContext context) {
    final items = s.assets.where((a) => s.selectedIds.contains(a.id)).take(4).toList();
    return ColoredBox(
      color: LuminColors.lightboxBg,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '对比',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  GlassCircleButton(
                    icon: Icons.close_rounded,
                    smoked: true,
                    onTap: s.closeCompare,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Row(
                  children: items.map((a) {
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF17171A),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: LuminColors.smokedGlassBorder, width: 0.6),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                                  child: EditedAssetImage(
                                    url: s.api.originalUrl(a.id),
                                    edit: a.editParams,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: Icon(Icons.broken_image_outlined, color: Colors.white38),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      a.fileName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${a.width}×${a.height} · ${formatBytes(a.fileSize)}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${formatDateLabel(a.takenAt)} · ${a.deviceTag ?? a.cameraModel ?? '未知'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        _CompareBtn(
                                          label: a.isFavorite ? '已藏' : '收藏',
                                          onTap: () => s.toggleFavorite([a.id], !a.isFavorite),
                                        ),
                                        const SizedBox(width: 6),
                                        _CompareBtn(
                                          label: '查看',
                                          onTap: () {
                                            s.closeCompare();
                                            s.openLightbox(a.id);
                                          },
                                        ),
                                        const SizedBox(width: 6),
                                        _CompareBtn(
                                          label: '删除',
                                          danger: true,
                                          onTap: () => s.trashAssets([a.id], true),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _CompareBtn({required this.label, required this.onTap, this.danger = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: LuminColors.smokedGlassBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: LuminColors.smokedGlassBorder, width: 0.6),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11.5, color: danger ? const Color(0xFFFF6961) : Colors.white),
        ),
      ),
    );
  }
}

class _StripButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  const _StripButton({required this.label, required this.icon, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final fg = color ?? c.textPrimary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: GlassSurface(
          height: 32,
          borderRadius: 16,
          blur: 20,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  const _BarBtn({required this.label, this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final fg = color ?? (onTap == null ? c.textTertiary : c.textPrimary);
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: fg)),
        ),
      ),
    );
  }
}

class _BarDivider extends StatelessWidget {
  const _BarDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 0.7,
      height: 16,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: context.lc.hairline,
    );
  }
}

class _PickerDialog extends StatelessWidget {
  final String title;
  final List<(String, String)> items;

  const _PickerDialog({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      title: Text(title),
      children: items
          .map((e) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, e.$1),
                child: Text(e.$2),
              ))
          .toList(),
    );
  }
}

class _TextInputDialog extends StatelessWidget {
  final String title;
  final TextEditingController controller;
  final String hint;

  const _TextInputDialog({required this.title, required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('确定')),
      ],
    );
  }
}
