import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'state/app_state.dart';
import 'theme/lumin_theme.dart';
import 'views/albums_view.dart';
import 'views/cloud_view.dart';
import 'views/lightbox_view.dart';
import 'views/memories_view.dart';
import 'views/photo_grid_view.dart';
import 'views/places_view.dart';
import 'views/settings_modal.dart';
import 'views/sharing_view.dart';
import 'views/studio_editor_view.dart';
import 'views/tools_views.dart';
import 'widgets/glass_widgets.dart';
import 'widgets/sidebar.dart';
import 'widgets/topbar.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSize = 2000;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 384 << 20;
  runApp(const LuminApp());
}

class LuminApp extends StatefulWidget {
  const LuminApp({super.key});

  @override
  State<LuminApp> createState() => _LuminAppState();
}

class _LuminAppState extends State<LuminApp> {
  late final AppState _state;

  @override
  void initState() {
    super.initState();
    _state = AppState()..init();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        return MaterialApp(
          title: '流明',
          debugShowCheckedModeBanner: false,
          theme: buildLuminTheme(Brightness.light),
          darkTheme: buildLuminTheme(Brightness.dark),
          themeMode: _state.themeMode,
          home: LuminShell(state: _state),
        );
      },
    );
  }
}

class LuminShell extends StatefulWidget {
  final AppState state;

  const LuminShell({super.key, required this.state});

  @override
  State<LuminShell> createState() => _LuminShellState();
}

class _LuminShellState extends State<LuminShell> {
  final FocusNode _shellFocusNode = FocusNode();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void dispose() {
    _shellFocusNode.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  bool get _hasModalOverlay {
    final s = widget.state;
    return s.editorAssetId != null ||
        s.lightboxAssetId != null ||
        s.shareAssetId != null ||
        s.showCompare ||
        s.showSettings;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final s = widget.state;
    final key = event.logicalKey;
    final isMeta = HardwareKeyboard.instance.isMetaPressed;

    if (key == LogicalKeyboardKey.escape) {
      if (s.editorAssetId != null) {
        s.closeEditor();
        return KeyEventResult.handled;
      }
      if (s.shareAssetId != null) {
        s.openShare(null);
        return KeyEventResult.handled;
      }
      if (s.showSettings) {
        s.toggleSettings(false);
        return KeyEventResult.handled;
      }
      if (s.showCompare) {
        s.closeCompare();
        return KeyEventResult.handled;
      }
      if (s.lightboxAssetId != null) {
        s.closeLightbox();
        return KeyEventResult.handled;
      }
      if (s.selectedIds.isNotEmpty) {
        s.clearSelection();
        return KeyEventResult.handled;
      }
      if (_searchFocusNode.hasFocus) {
        _searchFocusNode.unfocus();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (isMeta && !_hasModalOverlay) {
      if (key == LogicalKeyboardKey.keyF) {
        _searchFocusNode.requestFocus();
        return KeyEventResult.handled;
      }
      if (s.isGridNav) {
        if (key == LogicalKeyboardKey.equal ||
            key == LogicalKeyboardKey.add ||
            key == LogicalKeyboardKey.numpadAdd) {
          s.changeZoom(-1);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.minus ||
            key == LogicalKeyboardKey.numpadSubtract) {
          s.changeZoom(1);
          return KeyEventResult.handled;
        }
      }
    }

    return KeyEventResult.ignored;
  }

  Widget _buildActiveView() {
    final s = widget.state;
    if (s.currentNav == LuminNav.memories) {
      return MemoriesView(state: s);
    }
    if (s.currentNav == LuminNav.places) {
      return PlacesView(state: s);
    }
    if (s.currentNav == LuminNav.sharing) {
      return SharingView(state: s);
    }
    if (s.currentNav == LuminNav.cloud) {
      return CloudView(state: s);
    }
    if (s.currentNav == LuminNav.album && s.activeAlbumId == null) {
      return AlbumsView(state: s);
    }
    if (s.currentNav == LuminNav.people ||
        s.currentNav == LuminNav.toolSync ||
        s.currentNav == LuminNav.toolDuplicates ||
        s.currentNav == LuminNav.toolInfo) {
      return ToolsView(state: s);
    }
    return PhotoGridView(state: s);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final c = context.lc;
    final toast = s.toastMessage;

    return Focus(
      focusNode: _shellFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: s.sidebarCollapsed ? 0 : LuminColors.sidebarWidth + 12,
                  clipBehavior: Clip.hardEdge,
                  decoration: const BoxDecoration(),
                  child: s.sidebarCollapsed
                      ? const SizedBox.shrink()
                      : OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: LuminColors.sidebarWidth + 12,
                          maxWidth: LuminColors.sidebarWidth + 12,
                          child: LuminSidebar(state: s),
                        ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: _buildActiveView()),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LuminTopbar(
                          state: s,
                          searchFocusNode: _searchFocusNode,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (s.showCompare) Positioned.fill(child: CompareModal(state: s)),
            if (s.lightboxAssetId != null)
              Positioned.fill(child: LightboxView(state: s)),
            if (s.editorAssetId != null)
              Positioned.fill(child: StudioEditorView(state: s)),
            if (s.shareAssetId != null)
              Positioned.fill(child: ShareSheetOverlay(state: s)),
            if (s.showSettings) Positioned.fill(child: SettingsModal(state: s)),
            if (toast != null && toast.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 28,
                child: IgnorePointer(
                  child: Center(
                    child: GlassSurface(
                      smoked: true,
                      borderRadius: 999,
                      blur: 24,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      child: Text(
                        toast,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                          letterSpacing: -0.1,
                        ),
                      ),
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
