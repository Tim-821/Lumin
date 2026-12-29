import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class LuminSidebar extends StatefulWidget {
  final AppState state;

  const LuminSidebar({super.key, required this.state});

  @override
  State<LuminSidebar> createState() => _LuminSidebarState();
}

class _LuminSidebarState extends State<LuminSidebar> {
  bool _typesOpen = false;
  bool _toolsOpen = true;
  bool _albumsOpen = true;

  final LayerLink _newAlbumLink = LayerLink();
  OverlayEntry? _newAlbumOverlay;
  final TextEditingController _newAlbumCtrl = TextEditingController();

  @override
  void dispose() {
    _removeNewAlbumOverlay();
    _newAlbumCtrl.dispose();
    super.dispose();
  }

  void _removeNewAlbumOverlay() {
    _newAlbumOverlay?.remove();
    _newAlbumOverlay = null;
  }

  void _toggleNewAlbumPopover() {
    if (_newAlbumOverlay != null) {
      _removeNewAlbumOverlay();
      return;
    }
    _newAlbumCtrl.clear();
    final overlay = Overlay.of(context);
    _newAlbumOverlay = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _removeNewAlbumOverlay,
              child: const SizedBox.expand(),
            ),
          ),
          CompositedTransformFollower(
            link: _newAlbumLink,
            showWhenUnlinked: false,
            offset: const Offset(28, -8),
            child: Material(
              color: Colors.transparent,
              child: GlassSurface(
                width: 224,
                borderRadius: 14,
                blur: 32,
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
                          hintStyle: TextStyle(
                            fontSize: 12.5,
                            color: ctx.lc.textTertiary,
                          ),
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
                        onSubmitted: (_) => _submitNewAlbum(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _MiniActionBtn(
                          label: '取消',
                          onTap: _removeNewAlbumOverlay,
                        ),
                        const SizedBox(width: 6),
                        _MiniActionBtn(
                          label: '新建',
                          primary: true,
                          onTap: _submitNewAlbum,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    overlay.insert(_newAlbumOverlay!);
  }

  Future<void> _submitNewAlbum() async {
    final name = _newAlbumCtrl.text.trim();
    _removeNewAlbumOverlay();
    if (name.isEmpty) return;
    await widget.state.createAlbum(name);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final c = context.lc;
    final stats = state.stats;

    return GlassSurface(
      width: LuminColors.sidebarWidth,
      borderRadius: LuminColors.sidebarRadius,
      blur: 36,
      sidebarStyle: true,
      margin: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: Column(
        children: [
          // Top bar reserving space for macOS traffic lights + collapse button
          Container(
            height: 40,
            padding: const EdgeInsets.only(left: 12, right: 8, top: 4),
            child: Row(
              children: [
                const Spacer(),
                GlassIconButton(
                  icon: Icons.view_sidebar_outlined,
                  size: 28,
                  iconSize: 16,
                  tooltip: '边栏',
                  onTap: state.toggleSidebar,
                ),
              ],
            ),
          ),

          // Scrollable navigation tree
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 12),
              children: [
                _NavTile(
                  icon: Icons.photo_library_outlined,
                  label: '图库',
                  badge: stats.localAssetCount > 0 ? '${stats.localAssetCount}' : null,
                  active: state.currentNav == LuminNav.library &&
                      state.activeMemoryId == null,
                  onTap: () => state.navigate(LuminNav.library),
                ),
                _NavTile(
                  icon: Icons.auto_awesome_outlined,
                  label: '精选',
                  active: state.currentNav == LuminNav.memories ||
                      (state.currentNav == LuminNav.library &&
                          state.activeMemoryId != null),
                  onTap: () => state.navigate(LuminNav.memories),
                ),
                _NavTile(
                  icon: Icons.favorite_border_rounded,
                  label: '收藏',
                  badge: stats.favoriteCount > 0 ? '${stats.favoriteCount}' : null,
                  active: state.currentNav == LuminNav.favorites,
                  onTap: () => state.navigate(LuminNav.favorites),
                ),
                _NavTile(
                  icon: Icons.people_outline_rounded,
                  label: '人物',
                  active: state.currentNav == LuminNav.people,
                  onTap: () => state.navigate(LuminNav.people),
                ),
                _NavTile(
                  icon: Icons.location_on_outlined,
                  label: '地点',
                  active: state.currentNav == LuminNav.places,
                  onTap: () => state.navigate(LuminNav.places),
                ),
                _NavTile(
                  icon: Icons.ios_share_rounded,
                  label: '共享',
                  badge: state.friends.isNotEmpty ? '${state.friends.length}' : null,
                  active: state.currentNav == LuminNav.sharing,
                  onTap: () => state.navigate(LuminNav.sharing),
                ),
                _NavTile(
                  icon: Icons.cloud_outlined,
                  label: '云端',
                  badge: state.cloudStatus.connected && stats.syncedCount > 0
                      ? '${stats.syncedCount}'
                      : null,
                  active: state.currentNav == LuminNav.cloud,
                  onTap: () => state.navigate(LuminNav.cloud),
                ),

                const SizedBox(height: 6),

                // Collapsible 类型
                _FolderHeader(
                  icon: Icons.perm_media_outlined,
                  label: '类型',
                  expanded: _typesOpen,
                  onTap: () => setState(() => _typesOpen = !_typesOpen),
                  onToggle: () => setState(() => _typesOpen = !_typesOpen),
                ),
                if (_typesOpen) ...[
                  _NavTile(
                    icon: Icons.videocam_outlined,
                    label: '视频',
                    indent: 14,
                    badge: stats.videoCount > 0 ? '${stats.videoCount}' : null,
                    active: state.currentNav == LuminNav.typeVideo,
                    onTap: () => state.navigate(LuminNav.typeVideo),
                  ),
                  _NavTile(
                    icon: Icons.motion_photos_on_outlined,
                    label: '动态',
                    indent: 14,
                    active: state.currentNav == LuminNav.typeLive,
                    onTap: () => state.navigate(LuminNav.typeLive),
                  ),
                  _NavTile(
                    icon: Icons.burst_mode_outlined,
                    label: '连拍',
                    indent: 14,
                    active: state.currentNav == LuminNav.typeBurst,
                    onTap: () => state.navigate(LuminNav.typeBurst),
                  ),
                  _NavTile(
                    icon: Icons.screenshot_monitor_outlined,
                    label: '截屏',
                    indent: 14,
                    active: state.currentNav == LuminNav.typeScreenshot,
                    onTap: () => state.navigate(LuminNav.typeScreenshot),
                  ),
                  _NavTile(
                    icon: Icons.raw_on_outlined,
                    label: 'RAW',
                    indent: 14,
                    active: state.currentNav == LuminNav.typeRaw,
                    onTap: () => state.navigate(LuminNav.typeRaw),
                  ),
                  _NavTile(
                    icon: Icons.portrait_outlined,
                    label: '人像',
                    indent: 14,
                    active: state.currentNav == LuminNav.typePortrait,
                    onTap: () => state.navigate(LuminNav.typePortrait),
                  ),
                ],

                const SizedBox(height: 2),

                // Collapsible 工具
                _FolderHeader(
                  icon: Icons.tune_rounded,
                  label: '工具',
                  expanded: _toolsOpen,
                  onTap: () => setState(() => _toolsOpen = !_toolsOpen),
                  onToggle: () => setState(() => _toolsOpen = !_toolsOpen),
                ),
                if (_toolsOpen) ...[
                  _NavTile(
                    icon: Icons.sync_rounded,
                    label: '同步',
                    indent: 14,
                    badge: state.scanStatus.running ? '扫描中' : null,
                    active: state.currentNav == LuminNav.toolSync,
                    onTap: () => state.navigate(LuminNav.toolSync),
                  ),
                  _NavTile(
                    icon: Icons.filter_none_rounded,
                    label: '重复',
                    indent: 14,
                    badge: stats.duplicateCount > 0
                        ? '${stats.duplicateCount}'
                        : null,
                    active: state.currentNav == LuminNav.toolDuplicates,
                    onTap: () => state.navigate(LuminNav.toolDuplicates),
                  ),
                  _NavTile(
                    icon: Icons.sd_storage_outlined,
                    label: '大件',
                    indent: 14,
                    active: state.currentNav == LuminNav.toolLarge,
                    onTap: () => state.navigate(LuminNav.toolLarge),
                  ),
                  _NavTile(
                    icon: Icons.info_outline_rounded,
                    label: '信息',
                    indent: 14,
                    active: state.currentNav == LuminNav.toolInfo,
                    onTap: () => state.navigate(LuminNav.toolInfo),
                  ),
                  _NavTile(
                    icon: Icons.inventory_2_outlined,
                    label: '归档',
                    indent: 14,
                    badge: stats.archivedCount > 0
                        ? '${stats.archivedCount}'
                        : null,
                    active: state.currentNav == LuminNav.toolArchive,
                    onTap: () => state.navigate(LuminNav.toolArchive),
                  ),
                  _NavTile(
                    icon: Icons.lock_outline_rounded,
                    label: '隐藏',
                    indent: 14,
                    badge: stats.hiddenCount > 0 ? '${stats.hiddenCount}' : null,
                    active: state.currentNav == LuminNav.toolHidden,
                    onTap: () => state.navigate(LuminNav.toolHidden),
                  ),
                  _NavTile(
                    icon: Icons.delete_outline_rounded,
                    label: '删除',
                    indent: 14,
                    badge: stats.trashedCount > 0
                        ? '${stats.trashedCount}'
                        : null,
                    active: state.currentNav == LuminNav.toolTrash,
                    onTap: () => state.navigate(LuminNav.toolTrash),
                  ),
                ],

                const SizedBox(height: 2),

                // Collapsible 相簿
                _FolderHeader(
                  icon: Icons.photo_album_outlined,
                  label: '相簿',
                  expanded: _albumsOpen,
                  active: state.currentNav == LuminNav.album &&
                      state.activeAlbumId == null,
                  onTap: () => state.openAlbumOverview(),
                  onToggle: () => setState(() => _albumsOpen = !_albumsOpen),
                  trailing: CompositedTransformTarget(
                    link: _newAlbumLink,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: _toggleNewAlbumPopover,
                        child: Container(
                          width: 22,
                          height: 24,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_albumsOpen)
                  ...state.albums.map(
                    (a) => _AlbumNavTile(
                      album: a,
                      thumbUrl: a.coverAssetId != null
                          ? state.api.thumbUrl(a.coverAssetId!)
                          : null,
                      active: state.currentNav == LuminNav.album &&
                          state.activeAlbumId == a.id,
                      onTap: () => state.navigate(
                        LuminNav.album,
                        albumId: a.id,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Footer: storage progress + account/device pill + settings gear
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.hairline, width: 0.7)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StorageWidget(state: state),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.hoverBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [c.accent, const Color(0xFF5856D6)],
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initialFor(state.settings.accountName),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.settings.accountName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    state.settings.deviceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GlassIconButton(
                      icon: Icons.settings_outlined,
                      size: 34,
                      iconSize: 17,
                      tooltip: '设置',
                      onTap: () => state.toggleSettings(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initialFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'L';
    return trimmed.substring(0, 1).toUpperCase();
  }
}

class _NavTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final String? badge;
  final bool active;
  final double indent;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.label,
    this.badge,
    this.active = false,
    this.indent = 0,
    required this.onTap,
  });

  @override
  State<_NavTile> createState() => _NavTileState();
}

class _NavTileState extends State<_NavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: widget.indent > 0 ? 30 : 32,
          margin: const EdgeInsets.only(bottom: 1),
          padding: EdgeInsets.only(left: 10 + widget.indent, right: 10),
          decoration: BoxDecoration(
            color: widget.active
                ? c.activeBg
                : (_hovered ? c.hoverBg : Colors.transparent),
            borderRadius: BorderRadius.circular(widget.active ? 10 : 8),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 16.5,
                color: widget.active
                    ? c.accent
                    : c.textPrimary.withValues(alpha: 0.84),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: widget.indent > 0 ? 12.8 : 13.3,
                    fontWeight:
                        widget.active ? FontWeight.w600 : FontWeight.w500,
                    color: widget.active ? c.accent : c.textPrimary,
                  ),
                ),
              ),
              if (widget.badge != null)
                Text(
                  widget.badge!,
                  style: TextStyle(
                    fontSize: 11,
                    color: widget.active ? c.accent : c.textTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FolderHeader extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool expanded;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final Widget? trailing;

  const _FolderHeader({
    required this.icon,
    required this.label,
    required this.expanded,
    this.active = false,
    required this.onTap,
    required this.onToggle,
    this.trailing,
  });

  @override
  State<_FolderHeader> createState() => _FolderHeaderState();
}

class _FolderHeaderState extends State<_FolderHeader> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: 32,
        margin: const EdgeInsets.only(bottom: 1),
        padding: const EdgeInsets.only(left: 10, right: 4),
        decoration: BoxDecoration(
          color: widget.active
              ? c.activeBg
              : (_hovered ? c.hoverBg : Colors.transparent),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: Row(
                  children: [
                    Icon(
                      widget.icon,
                      size: 16.5,
                      color: widget.active
                          ? c.accent
                          : c.textPrimary.withValues(alpha: 0.84),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.3,
                          fontWeight:
                              widget.active ? FontWeight.w600 : FontWeight.w500,
                          color: widget.active ? c.accent : c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.trailing != null) widget.trailing!,
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onToggle,
              child: SizedBox(
                width: 22,
                height: 28,
                child: AnimatedRotation(
                  turns: widget.expanded ? 0.25 : 0.0,
                  duration: const Duration(milliseconds: 160),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: c.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumNavTile extends StatefulWidget {
  final Album album;
  final String? thumbUrl;
  final bool active;
  final VoidCallback onTap;

  const _AlbumNavTile({
    required this.album,
    required this.thumbUrl,
    required this.active,
    required this.onTap,
  });

  @override
  State<_AlbumNavTile> createState() => _AlbumNavTileState();
}

class _AlbumNavTileState extends State<_AlbumNavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 30,
          margin: const EdgeInsets.only(bottom: 1),
          padding: const EdgeInsets.only(left: 24, right: 10),
          decoration: BoxDecoration(
            color: widget.active
                ? c.activeBg
                : (_hovered ? c.hoverBg : Colors.transparent),
            borderRadius: BorderRadius.circular(widget.active ? 9 : 8),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: widget.thumbUrl != null
                      ? Image.network(
                          widget.thumbUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 64,
                          errorBuilder: (_, _, _) => Container(
                            color: c.tileBg,
                            child: Icon(
                              Icons.photo_outlined,
                              size: 11,
                              color: c.textTertiary,
                            ),
                          ),
                        )
                      : Container(
                          color: c.tileBg,
                          child: Icon(
                            Icons.photo_outlined,
                            size: 11,
                            color: c.textTertiary,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.album.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.8,
                    fontWeight:
                        widget.active ? FontWeight.w600 : FontWeight.w500,
                    color: widget.active ? c.accent : c.textPrimary,
                  ),
                ),
              ),
              Text(
                '${widget.album.assetCount}',
                style: TextStyle(
                  fontSize: 11,
                  color: widget.active ? c.accent : c.textTertiary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StorageWidget extends StatelessWidget {
  final AppState state;

  const _StorageWidget({required this.state});

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final localBytes = state.stats.localTotalBytes;
    final cloud = state.cloudStatus;
    final ratio = cloud.connected && cloud.totalBytes > 0
        ? (cloud.usedBytes / cloud.totalBytes).clamp(0.03, 1.0)
        : (localBytes > 0
            ? (localBytes / (128 * 1024 * 1024 * 1024)).clamp(0.04, 1.0)
            : 0.0);

    final statusLabel = cloud.connected
        ? '云端 ${formatBytes(cloud.usedBytes)}'
        : '仅本地';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '图库存储',
                style: TextStyle(fontSize: 11, color: c.textSecondary),
              ),
              const Spacer(),
              Text(
                '${formatBytes(localBytes)} · $statusLabel',
                style: TextStyle(
                  fontSize: 10.5,
                  color: c.textTertiary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 4,
              color: c.hoverBg,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniActionBtn extends StatelessWidget {
  final String label;
  final bool primary;
  final VoidCallback onTap;

  const _MiniActionBtn({
    required this.label,
    this.primary = false,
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
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary ? c.accent : c.hoverBg,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: primary ? Colors.white : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
