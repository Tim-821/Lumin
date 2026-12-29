import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class CloudView extends StatefulWidget {
  final AppState state;

  const CloudView({super.key, required this.state});

  @override
  State<CloudView> createState() => _CloudViewState();
}

class _CloudViewState extends State<CloudView> {
  String _statusFilter = 'all';
  bool _busy = false;
  OverlayEntry? _contextMenuEntry;

  @override
  void dispose() {
    _removeContextMenu();
    super.dispose();
  }

  void _removeContextMenu() {
    _contextMenuEntry?.remove();
    _contextMenuEntry = null;
  }

  Future<void> _runAction(Future<void> Function() fn) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await fn();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Asset> _filteredAssets() {
    final all = widget.state.assets;
    if (_statusFilter == 'all') return all;
    return all.where((a) => a.cloudStatus == _statusFilter).toList();
  }

  List<String> _resolveTargetIds({
    required List<Asset> visible,
    required bool Function(Asset) match,
  }) {
    final selected = widget.state.selectedIds;
    if (selected.isNotEmpty) {
      final matchedSelected = widget.state.assets
          .where((a) => selected.contains(a.id) && match(a))
          .map((a) => a.id)
          .toList();
      if (matchedSelected.isNotEmpty) return matchedSelected;
      return selected.toList();
    }
    return visible.where(match).map((a) => a.id).toList();
  }

  void _showAssetMenu(Asset asset, Offset globalPos) {
    _removeContextMenu();
    final overlay = Overlay.of(context);
    final screen = MediaQuery.sizeOf(context);
    const menuWidth = 152.0;
    const menuHeight = 168.0;
    final left = globalPos.dx.clamp(
      12.0,
      (screen.width - menuWidth - 12.0).clamp(12.0, double.infinity),
    );
    final top = globalPos.dy.clamp(
      12.0,
      (screen.height - menuHeight - 12.0).clamp(12.0, double.infinity),
    );
    final selected = widget.state.selectedIds.contains(asset.id);

    _contextMenuEntry = OverlayEntry(
      builder: (ctx) {
        final c = ctx.lc;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeContextMenu,
                onSecondaryTap: _removeContextMenu,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              child: GlassSurface(
                width: menuWidth,
                borderRadius: 14,
                blur: 28,
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CloudMenuRow(
                      icon: Icons.open_in_full_rounded,
                      label: '打开',
                      color: c.textPrimary,
                      onTap: () {
                        _removeContextMenu();
                        widget.state.openLightbox(asset.id);
                      },
                    ),
                    _CloudMenuRow(
                      icon: selected
                          ? Icons.check_circle_outline_rounded
                          : Icons.radio_button_unchecked_rounded,
                      label: selected ? '取消' : '选择',
                      color: c.textPrimary,
                      onTap: () {
                        _removeContextMenu();
                        widget.state.toggleSelect(asset.id);
                      },
                    ),
                    if (asset.cloudStatus == 'local_only')
                      _CloudMenuRow(
                        icon: Icons.cloud_upload_outlined,
                        label: '备份',
                        color: c.textPrimary,
                        onTap: () {
                          _removeContextMenu();
                          _runAction(
                            () => widget.state.cloudBackup([asset.id]),
                          );
                        },
                      ),
                    if (asset.cloudStatus != 'cloud_only')
                      _CloudMenuRow(
                        icon: Icons.cleaning_services_outlined,
                        label: '释空',
                        color: c.textPrimary,
                        onTap: () {
                          _removeContextMenu();
                          _runAction(
                            () => widget.state.cloudUploadFree([asset.id]),
                          );
                        },
                      ),
                    if (asset.cloudStatus == 'cloud_only')
                      _CloudMenuRow(
                        icon: Icons.cloud_download_outlined,
                        label: '召回',
                        color: c.textPrimary,
                        onTap: () {
                          _removeContextMenu();
                          _runAction(
                            () => widget.state.cloudRecall([asset.id]),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_contextMenuEntry!);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        final c = context.lc;
        final cloud = widget.state.cloudStatus;
        final filtered = _filteredAssets();
        final selectedIds = widget.state.selectedIds;

        final backupIds = _resolveTargetIds(
          visible: filtered,
          match: (a) => a.cloudStatus == 'local_only',
        );
        final freeIds = _resolveTargetIds(
          visible: filtered,
          match: (a) => a.cloudStatus != 'cloud_only',
        );
        final recallIds = _resolveTargetIds(
          visible: filtered,
          match: (a) => a.cloudStatus == 'cloud_only',
        );

        final allVisibleSelected =
            filtered.isNotEmpty &&
            filtered.every((a) => selectedIds.contains(a.id));

        final px = LuminSpace.pageX(context);
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                px,
                LuminSpace.pageTop(context),
                px,
                16,
              ),
              sliver: SliverToBoxAdapter(
                child: _CloudStatusCard(
                  cloud: cloud,
                  busy: _busy,
                  selectedCount: selectedIds.length,
                  canBackup: backupIds.isNotEmpty,
                  canFree: freeIds.isNotEmpty,
                  canRecall: recallIds.isNotEmpty,
                  onToggleConnect: () => _runAction(
                    () => cloud.connected
                        ? widget.state.cloudDisconnect()
                        : widget.state.cloudConnect(),
                  ),
                  onBackup: backupIds.isEmpty
                      ? null
                      : () => _runAction(
                          () => widget.state.cloudBackup(backupIds),
                        ),
                  onFree: freeIds.isEmpty
                      ? null
                      : () => _runAction(
                          () => widget.state.cloudUploadFree(freeIds),
                        ),
                  onRecall: recallIds.isEmpty
                      ? null
                      : () => _runAction(
                          () => widget.state.cloudRecall(recallIds),
                        ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(px, 0, px, 14),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _FilterChipPill(
                      label: '全部',
                      count: widget.state.assets.length,
                      selected: _statusFilter == 'all',
                      onTap: () => setState(() => _statusFilter = 'all'),
                    ),
                    _FilterChipPill(
                      label: '仅本地',
                      count: cloud.localOnlyCount,
                      selected: _statusFilter == 'local_only',
                      onTap: () => setState(() => _statusFilter = 'local_only'),
                    ),
                    _FilterChipPill(
                      label: '已同步',
                      count: cloud.syncedCount,
                      selected: _statusFilter == 'synced',
                      onTap: () => setState(() => _statusFilter = 'synced'),
                    ),
                    _FilterChipPill(
                      label: '仅云端',
                      count: cloud.cloudOnlyCount,
                      selected: _statusFilter == 'cloud_only',
                      onTap: () => setState(() => _statusFilter = 'cloud_only'),
                    ),
                    if (filtered.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _CompactPillButton(
                        icon: allVisibleSelected
                            ? Icons.deselect_rounded
                            : Icons.select_all_rounded,
                        label: allVisibleSelected ? '取消' : '全选',
                        onTap: () {
                          if (allVisibleSelected) {
                            widget.state.clearSelection();
                          } else {
                            widget.state.toggleSelectGroup(
                              filtered.map((a) => a.id).toList(),
                            );
                          }
                        },
                      ),
                    ],
                    if (selectedIds.isNotEmpty)
                      Text(
                        '已选 ${selectedIds.length} 项',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.state.loading && widget.state.assets.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: c.textSecondary,
                  ),
                ),
              )
            else if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_outlined,
                        size: 40,
                        color: c.textTertiary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '暂无项目',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(px, 0, px, 88),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 170,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final asset = filtered[index];
                      final isSelected = selectedIds.contains(asset.id);
                      return RepaintBoundary(
                        child: _CloudAssetTile(
                          asset: asset,
                          thumbUrl: widget.state.api.thumbUrl(asset.id),
                          selected: isSelected,
                          selectionActive: selectedIds.isNotEmpty,
                          onTap: () {
                            if (selectedIds.isNotEmpty) {
                              widget.state.toggleSelect(asset.id);
                            } else {
                              widget.state.openLightbox(asset.id);
                            }
                          },
                          onToggleSelect: () =>
                              widget.state.toggleSelect(asset.id),
                          onExpand: () => widget.state.openLightbox(asset.id),
                          onSecondaryTap: (pos) => _showAssetMenu(asset, pos),
                        ),
                      );
                    },
                    childCount: filtered.length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CloudStatusCard extends StatelessWidget {
  final CloudStatus cloud;
  final bool busy;
  final int selectedCount;
  final bool canBackup;
  final bool canFree;
  final bool canRecall;
  final VoidCallback onToggleConnect;
  final VoidCallback? onBackup;
  final VoidCallback? onFree;
  final VoidCallback? onRecall;

  const _CloudStatusCard({
    required this.cloud,
    required this.busy,
    required this.selectedCount,
    required this.canBackup,
    required this.canFree,
    required this.canRecall,
    required this.onToggleConnect,
    required this.onBackup,
    required this.onFree,
    required this.onRecall,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final ratio = cloud.totalBytes > 0
        ? (cloud.usedBytes / cloud.totalBytes).clamp(0.0, 1.0)
        : 0.0;

    final providerLabel = cloud.remote.isNotEmpty
        ? (cloud.provider.isNotEmpty && cloud.provider != cloud.remote
            ? '${cloud.provider.toUpperCase()} · ${cloud.remote}'
            : cloud.remote)
        : (cloud.provider.isNotEmpty ? cloud.provider.toUpperCase() : '云端');

    final storageLabel = cloud.totalBytes > 0
        ? '${formatBytes(cloud.usedBytes)} / ${formatBytes(cloud.totalBytes)}'
        : formatBytes(cloud.usedBytes);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.hairline, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ConnectionBadge(connected: cloud.connected),
              const SizedBox(width: 10),
              Text(
                providerLabel,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              _CompactPillButton(
                icon: cloud.connected
                    ? Icons.link_off_rounded
                    : Icons.link_rounded,
                label: cloud.connected ? '断开' : '连接',
                primary: !cloud.connected,
                busy: busy,
                onTap: busy ? null : onToggleConnect,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                storageLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              if (cloud.totalBytes > 0)
                Text(
                  '${(ratio * 100).round()}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: c.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 6,
              color: c.hoverBg,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.textPrimary.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _StatBadge(label: '本地', count: cloud.localOnlyCount),
              _StatBadge(label: '已同步', count: cloud.syncedCount),
              _StatBadge(label: '仅云端', count: cloud.cloudOnlyCount),
              const SizedBox(width: 8),
              _CompactPillButton(
                icon: Icons.cloud_upload_outlined,
                label: '备份',
                busy: busy,
                onTap: busy || !canBackup ? null : onBackup,
              ),
              _CompactPillButton(
                icon: Icons.cleaning_services_outlined,
                label: '释空',
                busy: busy,
                onTap: busy || !canFree ? null : onFree,
              ),
              _CompactPillButton(
                icon: Icons.cloud_download_outlined,
                label: '召回',
                busy: busy,
                onTap: busy || !canRecall ? null : onRecall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConnectionBadge extends StatelessWidget {
  final bool connected;

  const _ConnectionBadge({required this.connected});

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final dotColor = connected ? const Color(0xFF34C759) : c.textTertiary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: connected
            ? const Color(0xFF34C759).withValues(alpha: 0.14)
            : c.hoverBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            connected ? '已连接' : '未连接',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: connected ? c.textPrimary : c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final int count;

  const _StatBadge({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c.tileBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.hairline, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? c.textPrimary : c.cardBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? c.textPrimary : c.hairline,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? c.canvas : c.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? c.canvas.withValues(alpha: 0.78)
                      : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool primary;
  final bool busy;
  final VoidCallback? onTap;

  const _CompactPillButton({
    required this.icon,
    required this.label,
    this.primary = false,
    this.busy = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final enabled = onTap != null;
    final bg = primary
        ? c.textPrimary
        : (enabled ? c.tileBg : c.tileBg.withValues(alpha: 0.5));
    final fg = primary
        ? c.canvas
        : (enabled ? c.textPrimary : c.textTertiary);

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: primary ? null : Border.all(color: c.hairline, width: 0.7),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy && primary)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: fg,
                  ),
                )
              else
                Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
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

class _CloudAssetTile extends StatefulWidget {
  final Asset asset;
  final String thumbUrl;
  final bool selected;
  final bool selectionActive;
  final VoidCallback onTap;
  final VoidCallback onToggleSelect;
  final VoidCallback onExpand;
  final ValueChanged<Offset> onSecondaryTap;

  const _CloudAssetTile({
    required this.asset,
    required this.thumbUrl,
    required this.selected,
    required this.selectionActive,
    required this.onTap,
    required this.onToggleSelect,
    required this.onExpand,
    required this.onSecondaryTap,
  });

  @override
  State<_CloudAssetTile> createState() => _CloudAssetTileState();
}

class _CloudAssetTileState extends State<_CloudAssetTile> {
  bool _hovered = false;

  IconData _statusIcon() {
    switch (widget.asset.cloudStatus) {
      case 'synced':
        return Icons.cloud_done_outlined;
      case 'cloud_only':
        return Icons.cloud_outlined;
      default:
        return Icons.laptop_mac_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final showControls = _hovered || widget.selected || widget.selectionActive;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onSecondaryTapDown: (d) => widget.onSecondaryTap(d.globalPosition),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(LuminColors.tileRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(color: c.tileBg),
              EditedAssetImage(
                url: widget.thumbUrl,
                edit: widget.asset.editParams,
                fit: BoxFit.cover,
                cacheWidth: 340,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    size: 22,
                    color: c.textTertiary,
                  ),
                ),
              ),
              if (widget.selected)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                ),
              Positioned(
                top: 6,
                right: 6,
                child: IgnorePointer(
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: LuminColors.smokedGlassBg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: LuminColors.smokedGlassBorder,
                        width: 0.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      _statusIcon(),
                      size: 12,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ),
              ),
              if (showControls)
                Positioned(
                  top: 6,
                  left: 6,
                  child: MonochromeCheckCircle(
                    checked: widget.selected,
                    size: 20,
                    onTap: widget.onToggleSelect,
                  ),
                ),
              if (showControls)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: GestureDetector(
                    onTap: widget.onExpand,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: LuminColors.smokedGlassBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: LuminColors.smokedGlassBorder,
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.open_in_full_rounded,
                        size: 12,
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CloudMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CloudMenuRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
