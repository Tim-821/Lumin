import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class AlbumsView extends StatefulWidget {
  final AppState state;

  const AlbumsView({super.key, required this.state});

  @override
  State<AlbumsView> createState() => _AlbumsViewState();
}

class _AlbumsViewState extends State<AlbumsView> {
  final LayerLink _createBtnLink = LayerLink();
  final TextEditingController _nameController = TextEditingController();
  bool _showCreatePopover = false;
  bool _creating = false;

  OverlayEntry? _contextMenuEntry;

  @override
  void dispose() {
    _removeContextMenu();
    _nameController.dispose();
    super.dispose();
  }

  void _removeContextMenu() {
    _contextMenuEntry?.remove();
    _contextMenuEntry = null;
  }

  void _toggleCreatePopover([bool? open]) {
    _removeContextMenu();
    setState(() {
      _showCreatePopover = open ?? !_showCreatePopover;
      if (!_showCreatePopover) {
        _nameController.clear();
      }
    });
  }

  Future<void> _submitCreateAlbum() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _creating) return;
    setState(() => _creating = true);
    try {
      await widget.state.createAlbum(name);
      if (mounted) {
        _toggleCreatePopover(false);
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _showAlbumMenu(Album album, Offset globalPos) {
    _removeContextMenu();
    if (_showCreatePopover) {
      setState(() => _showCreatePopover = false);
    }

    final overlay = Overlay.of(context);
    final screen = MediaQuery.sizeOf(context);
    const menuWidth = 152.0;
    const menuHeight = 96.0;
    final left = globalPos.dx.clamp(12.0, (screen.width - menuWidth - 12.0).clamp(12.0, double.infinity));
    final top = globalPos.dy.clamp(12.0, (screen.height - menuHeight - 12.0).clamp(12.0, double.infinity));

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
                    _MenuActionRow(
                      icon: Icons.photo_album_outlined,
                      label: '打开',
                      color: c.textPrimary,
                      onTap: () {
                        _removeContextMenu();
                        widget.state.navigate(LuminNav.album, albumId: album.id);
                      },
                    ),
                    const SizedBox(height: 2),
                    _MenuActionRow(
                      icon: Icons.delete_outline_rounded,
                      label: '删除',
                      color: c.danger,
                      onTap: () {
                        _removeContextMenu();
                        widget.state.deleteAlbum(album.id);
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
        final albums = widget.state.albums;
        final folders = widget.state.folders;

        return Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                if (_showCreatePopover) _toggleCreatePopover(false);
              },
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      24,
                      LuminColors.topbarHeight + 20,
                      24,
                      16,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Text(
                            '相簿',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${albums.length}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: c.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          CompositedTransformTarget(
                            link: _createBtnLink,
                            child: GlassCircleButton(
                              icon: Icons.add_rounded,
                              iconSize: 18,
                              size: 34,
                              active: _showCreatePopover,
                              tooltip: '新建',
                              onTap: () => _toggleCreatePopover(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (albums.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                      sliver: SliverToBoxAdapter(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 42),
                          decoration: BoxDecoration(
                            color: c.cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: c.hairline, width: 0.8),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 36,
                                color: c.textTertiary,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '暂无相簿',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              GestureDetector(
                                onTap: () => _toggleCreatePopover(true),
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GlassSurface(
                                    borderRadius: 999,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    child: Text(
                                      '新建',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 215,
                          mainAxisSpacing: 18,
                          crossAxisSpacing: 18,
                          childAspectRatio: 0.80,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, idx) {
                            final album = albums[idx];
                            return _AlbumCard(
                              album: album,
                              thumbUrl: album.coverAssetId != null
                                  ? widget.state.api.thumbUrl(album.coverAssetId!)
                                  : null,
                              onTap: () => widget.state.navigate(
                                LuminNav.album,
                                albumId: album.id,
                              ),
                              onContextMenu: (pos) => _showAlbumMenu(album, pos),
                            );
                          },
                          childCount: albums.length,
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 30, 24, 12),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Text(
                            '文件夹',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${folders.length}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (folders.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 36),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          '暂无文件夹',
                          style: TextStyle(fontSize: 13, color: c.textTertiary),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 36),
                      sliver: SliverToBoxAdapter(
                        child: SizedBox(
                          height: 92,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: folders.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 12),
                            itemBuilder: (context, idx) {
                              final f = folders[idx];
                              return _FolderChipCard(
                                folder: f,
                                thumbUrl: f.coverAssetId != null
                                    ? widget.state.api.thumbUrl(f.coverAssetId!)
                                    : null,
                                onTap: () => widget.state.navigate(
                                  LuminNav.folder,
                                  folderPath: f.path,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_showCreatePopover)
              CompositedTransformFollower(
                link: _createBtnLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomRight,
                followerAnchor: Alignment.topRight,
                offset: const Offset(0, 8),
                child: GlassSurface(
                  width: 248,
                  borderRadius: 16,
                  blur: 32,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '新建相簿',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: c.tileBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.hairline, width: 0.8),
                        ),
                        alignment: Alignment.center,
                        child: TextField(
                          controller: _nameController,
                          autofocus: true,
                          style: TextStyle(fontSize: 13, color: c.textPrimary),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: '相簿名称',
                            hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
                          ),
                          onSubmitted: (_) => _submitCreateAlbum(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _SmallPillButton(
                            label: '取消',
                            onTap: () => _toggleCreatePopover(false),
                          ),
                          const SizedBox(width: 8),
                          _SmallPillButton(
                            label: '新建',
                            primary: true,
                            onTap: _creating ? null : _submitCreateAlbum,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AlbumCard extends StatefulWidget {
  final Album album;
  final String? thumbUrl;
  final VoidCallback onTap;
  final ValueChanged<Offset> onContextMenu;

  const _AlbumCard({
    required this.album,
    required this.thumbUrl,
    required this.onTap,
    required this.onContextMenu,
  });

  @override
  State<_AlbumCard> createState() => _AlbumCardState();
}

class _AlbumCardState extends State<_AlbumCard> {
  bool _hovered = false;
  Offset _lastTapPos = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPressStart: (details) => widget.onContextMenu(details.globalPosition),
        onSecondaryTapDown: (details) => _lastTapPos = details.globalPosition,
        onSecondaryTap: () => widget.onContextMenu(_lastTapPos),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: c.tileBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _hovered ? c.textTertiary.withValues(alpha: 0.35) : c.hairline,
                    width: 0.8,
                  ),
                  boxShadow: _hovered
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: context.isDark ? 0.32 : 0.10),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (widget.thumbUrl != null)
                      Image.network(
                        widget.thumbUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(Icons.photo_album_outlined, size: 32, color: c.textTertiary),
                        ),
                      )
                    else
                      Center(
                        child: Icon(Icons.photo_album_outlined, size: 32, color: c.textTertiary),
                      ),
                    if (_hovered)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTapDown: (d) => _lastTapPos = d.globalPosition,
                          onTap: () => widget.onContextMenu(_lastTapPos),
                          child: GlassCircleButton(
                            icon: Icons.more_horiz_rounded,
                            size: 28,
                            iconSize: 16,
                            smoked: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.album.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${widget.album.assetCount} 项',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderChipCard extends StatefulWidget {
  final FolderSummary folder;
  final String? thumbUrl;
  final VoidCallback onTap;

  const _FolderChipCard({
    required this.folder,
    required this.thumbUrl,
    required this.onTap,
  });

  @override
  State<_FolderChipCard> createState() => _FolderChipCardState();
}

class _FolderChipCardState extends State<_FolderChipCard> {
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
          duration: const Duration(milliseconds: 140),
          width: 196,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _hovered ? c.hoverBg : c.cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.hairline, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  color: c.tileBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: widget.thumbUrl != null
                    ? Image.network(
                        widget.thumbUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(Icons.folder_outlined, size: 24, color: c.textTertiary),
                        ),
                      )
                    : Center(
                        child: Icon(Icons.folder_outlined, size: 24, color: c.textTertiary),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.folder.count} 项',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textSecondary,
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

class _MenuActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MenuActionRow({
    required this.icon,
    required this.label,
    required this.color,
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
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            color: Colors.transparent,
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: color == c.danger ? c.danger : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;

  const _SmallPillButton({
    required this.label,
    this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: primary ? c.textPrimary : c.tileBg,
            borderRadius: BorderRadius.circular(999),
            border: primary ? null : Border.all(color: c.hairline, width: 0.7),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: primary ? c.canvas : c.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
