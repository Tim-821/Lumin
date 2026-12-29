import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class MemoriesView extends StatefulWidget {
  final AppState state;

  const MemoriesView({super.key, required this.state});

  @override
  State<MemoriesView> createState() => _MemoriesViewState();
}

class _MemoriesViewState extends State<MemoriesView> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        final c = context.lc;
        final memories = widget.state.memories;

        if (widget.state.loading && memories.isEmpty) {
          return Center(
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: c.textSecondary,
            ),
          );
        }

        if (memories.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_outlined,
                  size: 40,
                  color: c.textTertiary,
                ),
                const SizedBox(height: 12),
                Text(
                  '暂无回忆',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => widget.state.loadMemories(),
                    child: GlassSurface(
                      borderRadius: 999,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      child: Text(
                        '刷新',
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
          );
        }

        return CustomScrollView(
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
                      '精选',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${memories.length}',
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
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 36),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 380,
                  mainAxisSpacing: 20,
                  crossAxisSpacing: 20,
                  childAspectRatio: 1.18,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final m = memories[index];
                    return _MemoryHeroCard(
                      memory: m,
                      coverUrl: m.coverId.isNotEmpty
                          ? widget.state.api.thumbUrl(m.coverId)
                          : null,
                      onTap: () => widget.state.navigate(
                        LuminNav.library,
                        memoryId: m.id,
                      ),
                    );
                  },
                  childCount: memories.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MemoryHeroCard extends StatefulWidget {
  final MemoryCollection memory;
  final String? coverUrl;
  final VoidCallback onTap;

  const _MemoryHeroCard({
    required this.memory,
    required this.coverUrl,
    required this.onTap,
  });

  @override
  State<_MemoryHeroCard> createState() => _MemoryHeroCardState();
}

class _MemoryHeroCardState extends State<_MemoryHeroCard> {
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
        child: AnimatedScale(
          scale: _hovered ? 1.015 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Container(
            decoration: BoxDecoration(
              color: c.tileBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.hairline, width: 0.8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: _hovered
                        ? (context.isDark ? 0.42 : 0.16)
                        : (context.isDark ? 0.28 : 0.08),
                  ),
                  blurRadius: _hovered ? 24 : 14,
                  offset: Offset(0, _hovered ? 10 : 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.coverUrl != null)
                  Image.network(
                    widget.coverUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: c.tileBg,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.photo_outlined,
                        size: 36,
                        color: c.textTertiary,
                      ),
                    ),
                  )
                else
                  Container(
                    color: c.tileBg,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.auto_awesome_outlined,
                      size: 36,
                      color: c.textTertiary,
                    ),
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.35, 1.0],
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: GlassSurface(
                    smoked: true,
                    borderRadius: 999,
                    blur: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      '${widget.memory.count} 项',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.memory.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (widget.memory.subtitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          widget.memory.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
