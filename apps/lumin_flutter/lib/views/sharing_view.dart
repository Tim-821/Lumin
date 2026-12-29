import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

Color _parseHexColor(String hex) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  }
  return const Color(0xFF0A84FF);
}

class SharingView extends StatefulWidget {
  final AppState state;

  const SharingView({super.key, required this.state});

  @override
  State<SharingView> createState() => _SharingViewState();
}

class _SharingViewState extends State<SharingView> {
  bool _showAddFriend = false;
  bool _showAddGroup = false;

  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  final _remarkCtrl = TextEditingController();

  final _groupNameCtrl = TextEditingController();
  final Set<String> _pickedMembers = <String>{};

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _remarkCtrl.dispose();
    _groupNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final c = context.lc;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        28,
        LuminColors.topbarHeight + 16,
        28,
        40,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '好友',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${s.friends.length}',
                    style: TextStyle(fontSize: 13, color: c.textTertiary),
                  ),
                  const Spacer(),
                  GlassCircleButton(
                    icon: _showAddFriend ? Icons.close_rounded : Icons.add_rounded,
                    tooltip: '添加好友',
                    onTap: () => setState(() => _showAddFriend = !_showAddFriend),
                  ),
                ],
              ),
              if (_showAddFriend) ...[
                const SizedBox(height: 12),
                _buildAddFriendCard(context, s),
              ],
              const SizedBox(height: 14),
              if (s.loading && s.friends.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (s.friends.isEmpty)
                _emptyCard(context, Icons.person_add_outlined, '暂无好友')
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: s.friends.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 260,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 2.6,
                  ),
                  itemBuilder: (context, idx) =>
                      _buildFriendCard(context, s, s.friends[idx]),
                ),
              const SizedBox(height: 30),
              Row(
                children: [
                  Text(
                    '共享群组',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${s.shareGroups.length}',
                    style: TextStyle(fontSize: 13, color: c.textTertiary),
                  ),
                  const Spacer(),
                  GlassCircleButton(
                    icon: _showAddGroup ? Icons.close_rounded : Icons.add_rounded,
                    tooltip: '新建群组',
                    onTap: () => setState(() => _showAddGroup = !_showAddGroup),
                  ),
                ],
              ),
              if (_showAddGroup) ...[
                const SizedBox(height: 12),
                _buildAddGroupCard(context, s),
              ],
              const SizedBox(height: 14),
              if (s.shareGroups.isEmpty)
                _emptyCard(context, Icons.groups_outlined, '暂无群组')
              else
                ...s.shareGroups.map((g) => _buildGroupRow(context, s, g)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyCard(BuildContext context, IconData icon, String label) {
    final c = context.lc;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: c.textTertiary),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 13, color: c.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildAddFriendCard(BuildContext context, AppState s) {
    final c = context.lc;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      child: Row(
        children: [
          Expanded(child: _field(context, _nameCtrl, '名称')),
          const SizedBox(width: 10),
          Expanded(child: _field(context, _handleCtrl, '账号')),
          const SizedBox(width: 10),
          Expanded(child: _field(context, _remarkCtrl, '备注')),
          const SizedBox(width: 10),
          _primaryBtn(context, '添加', () async {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            await s.createFriend(
              name,
              _handleCtrl.text.trim(),
              remark: _remarkCtrl.text.trim(),
            );
            _nameCtrl.clear();
            _handleCtrl.clear();
            _remarkCtrl.clear();
            if (mounted) setState(() => _showAddFriend = false);
          }),
        ],
      ),
    );
  }

  Widget _buildAddGroupCard(BuildContext context, AppState s) {
    final c = context.lc;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _field(context, _groupNameCtrl, '群组名称')),
              const SizedBox(width: 10),
              _primaryBtn(context, '创建', () {
                final name = _groupNameCtrl.text.trim();
                if (name.isEmpty) return;
                s.createShareGroup(name, _pickedMembers.toList());
                _groupNameCtrl.clear();
                _pickedMembers.clear();
                setState(() => _showAddGroup = false);
              }),
            ],
          ),
          if (s.friends.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: s.friends.map((f) {
                final selected = _pickedMembers.contains(f.id);
                final label = (f.remark != null && f.remark!.isNotEmpty)
                    ? f.remark!
                    : f.name;
                return GestureDetector(
                  onTap: () => setState(() {
                    if (selected) {
                      _pickedMembers.remove(f.id);
                    } else {
                      _pickedMembers.add(f.id);
                    }
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? c.textPrimary : c.tileBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.hairline, width: 0.6),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: selected ? c.canvas : c.textPrimary,
                      ),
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

  Widget _buildFriendCard(BuildContext context, AppState s, Friend f) {
    final c = context.lc;
    final hasRemark = f.remark != null && f.remark!.trim().isNotEmpty;
    final primaryName = hasRemark ? f.remark!.trim() : f.name;
    final initial = primaryName.isNotEmpty ? primaryName.substring(0, 1) : '?';

    Future<void> showFriendMenu(Offset pos) async {
      final choice = await showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
        items: const [
          PopupMenuItem(value: 'remark', child: Text('设置备注')),
          PopupMenuItem(value: 'remove', child: Text('移除')),
        ],
      );
      if (choice == 'remark' && context.mounted) {
        final ctrl = TextEditingController(text: f.remark ?? '');
        final val = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: c.cardBg,
            title: Text('设置备注', style: TextStyle(color: c.textPrimary, fontSize: 16)),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              style: TextStyle(color: c.textPrimary),
              decoration: InputDecoration(
                hintText: f.name,
                hintStyle: TextStyle(color: c.textTertiary),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('取消', style: TextStyle(color: c.textSecondary)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text),
                child: Text('保存', style: TextStyle(color: c.textPrimary)),
              ),
            ],
          ),
        );
        if (val != null) await s.updateFriendRemark(f.id, val);
      } else if (choice == 'remove') {
        await s.deleteFriend(f.id);
      }
    }

    return GestureDetector(
      onSecondaryTapDown: (d) => showFriendMenu(d.globalPosition),
      onLongPressStart: (d) => showFriendMenu(d.globalPosition),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.hairline, width: 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _parseHexColor(f.avatarColor),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    primaryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  if (hasRemark)
                    Text(
                      f.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                  if (f.handle.isNotEmpty)
                    Text(
                      f.handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                    ),
                ],
              ),
            ),
            Builder(
              builder: (btnCtx) => GlassIconButton(
                icon: Icons.more_horiz_rounded,
                size: 28,
                iconSize: 16,
                onTap: () {
                  final box = btnCtx.findRenderObject() as RenderBox?;
                  final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
                  showFriendMenu(pos + const Offset(0, 28));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupRow(BuildContext context, AppState s, ShareGroup g) {
    final c = context.lc;
    final members = s.friends.where((f) => g.memberIds.contains(f.id)).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.tileBg,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.groups_rounded, size: 20, color: c.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  g.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      '${g.memberIds.length} 人',
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                    ),
                    ...members.map((m) {
                      final label = (m.remark != null && m.remark!.isNotEmpty)
                          ? m.remark!
                          : m.name;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: c.tileBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 11,
                            color: c.textSecondary,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
          GlassIconButton(
            icon: Icons.delete_outline_rounded,
            size: 30,
            iconSize: 16,
            color: c.danger,
            tooltip: '移除',
            onTap: () => s.deleteShareGroup(g.id),
          ),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, TextEditingController ctrl, String hint) {
    final c = context.lc;
    return SizedBox(
      height: 36,
      child: TextField(
        controller: ctrl,
        style: TextStyle(fontSize: 13, color: c.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          filled: true,
          fillColor: c.tileBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: c.hairline, width: 0.7),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: c.hairline, width: 0.7),
          ),
        ),
      ),
    );
  }

  Widget _primaryBtn(BuildContext context, String label, VoidCallback onTap) {
    final c = context.lc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: c.textPrimary,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: c.canvas,
          ),
        ),
      ),
    );
  }
}

class ShareSheetOverlay extends StatefulWidget {
  final AppState state;

  const ShareSheetOverlay({super.key, required this.state});

  @override
  State<ShareSheetOverlay> createState() => _ShareSheetOverlayState();
}

class _ShareSheetOverlayState extends State<ShareSheetOverlay> {
  int _tab = 0; // 0: 分享, 1: 朋友, 2: 打包
  bool _showOptions = false;
  bool _keepMeta = true;
  bool _exportOriginal = true;
  List<ExternalAppInfo> _apps = [];

  @override
  void initState() {
    super.initState();
    _loadApps();
    if (widget.state.friends.isEmpty) {
      widget.state.loadFriends();
    }
  }

  Future<void> _loadApps() async {
    final list = await NativeBridge.listExternalApps();
    if (mounted) setState(() => _apps = list);
  }

  List<Asset> _resolveTargets(AppState s, Asset primary) {
    if (s.selectedIds.length > 1) {
      final chosen = s.assets.where((a) => s.selectedIds.contains(a.id)).toList();
      if (chosen.isNotEmpty) return chosen;
    }
    return [primary];
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final c = context.lc;
    final id = s.shareAssetId;
    final asset = s.assets.where((a) => a.id == id).firstOrNull;
    if (asset == null) {
      return const SizedBox.shrink();
    }
    final targets = _resolveTargets(s, asset);

    return GestureDetector(
      onTap: () => s.openShare(null),
      child: Container(
        color: Colors.black.withValues(alpha: 0.42),
        alignment: Alignment.center,
        child: GestureDetector(
          onTap: () {},
          child: GlassSurface(
            width: 460,
            borderRadius: 22,
            blur: 32,
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Layer 1: Top single row + collapsible gear
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: EditedAssetImage(
                          url: s.api.thumbUrl(asset.id),
                          edit: asset.editParams,
                          fit: BoxFit.cover,
                          cacheWidth: 120,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            asset.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${targets.length} 项 · ${formatBytes(asset.fileSize)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GlassIconButton(
                      icon: Icons.settings_outlined,
                      active: _showOptions,
                      tooltip: '选项',
                      onTap: () => setState(() => _showOptions = !_showOptions),
                    ),
                    GlassIconButton(
                      icon: Icons.close_rounded,
                      tooltip: '关闭',
                      onTap: () => s.openShare(null),
                    ),
                  ],
                ),
                if (_showOptions) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.tileBg.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.hairline, width: 0.6),
                    ),
                    child: Row(
                      children: [
                        _toggleChip(context, '保留元数据', _keepMeta,
                            () => setState(() => _keepMeta = !_keepMeta)),
                        const SizedBox(width: 10),
                        _toggleChip(context, '原图导出', _exportOriginal,
                            () => setState(() => _exportOriginal = !_exportOriginal)),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                // Layer 2: 3 tabs
                Center(
                  child: GlassSegmentedControl<int>(
                    items: const [
                      (0, '分享'),
                      (1, '朋友'),
                      (2, '打包'),
                    ],
                    value: _tab,
                    onChanged: (v) => setState(() => _tab = v),
                  ),
                ),
                const SizedBox(height: 14),
                // Layer 3: Tab body
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 150, maxHeight: 240),
                  child: _buildTabContent(context, s, asset, targets),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: c.hairline),
                const SizedBox(height: 12),
                // Layer 4: Quick actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _actionChip(
                      context,
                      Icons.folder_open_rounded,
                      '访达显示',
                      () => NativeBridge.revealInFinder(asset.filePath),
                    ),
                    _actionChip(
                      context,
                      Icons.link_rounded,
                      '拷贝路径',
                      () async {
                        await Clipboard.setData(
                          ClipboardData(text: asset.filePath),
                        );
                        s.showToast('已拷贝');
                      },
                    ),
                    _actionChip(
                      context,
                      Icons.download_rounded,
                      '导出',
                      () => _exportTargets(s, targets),
                    ),
                    _actionChip(
                      context,
                      Icons.close_rounded,
                      '关闭',
                      () => s.openShare(null),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(
    BuildContext context,
    AppState s,
    Asset asset,
    List<Asset> targets,
  ) {
    final c = context.lc;
    if (_tab == 0) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.tileBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      asset.filePath,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassIconButton(
                    icon: Icons.copy_rounded,
                    size: 28,
                    iconSize: 14,
                    tooltip: '拷贝',
                    onTap: () async {
                      await Clipboard.setData(
                        ClipboardData(text: asset.filePath),
                      );
                      s.showToast('已拷贝');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_apps.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _apps
                    .take(8)
                    .map((app) => GestureDetector(
                          onTap: () => NativeBridge.openInExternalApp(
                            asset.filePath,
                            appPath: app.path,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: c.tileBg.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.hairline, width: 0.6),
                            ),
                            child: Text(
                              app.name,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ))
                    .toList(),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    '暂无外部应用',
                    style: TextStyle(fontSize: 12.5, color: c.textTertiary),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    if (_tab == 1) {
      if (s.friends.isEmpty && s.shareGroups.isEmpty) {
        return Center(
          child: Text(
            '暂无好友',
            style: TextStyle(fontSize: 13, color: c.textTertiary),
          ),
        );
      }
      return ListView(
        shrinkWrap: true,
        children: [
          ...s.friends.map((f) {
            final label = (f.remark != null && f.remark!.isNotEmpty)
                ? f.remark!
                : f.name;
            return ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: CircleAvatar(
                radius: 15,
                backgroundColor: _parseHexColor(f.avatarColor),
                child: Text(
                  label.isNotEmpty ? label.substring(0, 1) : '?',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
              title: Text(
                label,
                style: TextStyle(fontSize: 13, color: c.textPrimary),
              ),
              trailing: Text(
                '发送',
                style: TextStyle(fontSize: 12.5, color: c.accent),
              ),
              onTap: () {
                s.showToast('已发送');
                s.openShare(null);
              },
            );
          }),
          ...s.shareGroups.map((g) => ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: c.tileBg,
                  child: Icon(
                    Icons.groups_rounded,
                    size: 16,
                    color: c.textSecondary,
                  ),
                ),
                title: Text(
                  g.name,
                  style: TextStyle(fontSize: 13, color: c.textPrimary),
                ),
                trailing: Text(
                  '发送',
                  style: TextStyle(fontSize: 12.5, color: c.accent),
                ),
                onTap: () {
                  s.showToast('已发送');
                  s.openShare(null);
                },
              )),
        ],
      );
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_2_outlined, size: 32, color: c.textSecondary),
          const SizedBox(height: 10),
          Text(
            '${targets.length} 项',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => _exportTargets(s, targets),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: c.textPrimary,
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.center,
              child: Text(
                '导出到文件夹',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: c.canvas,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportTargets(AppState s, List<Asset> targets) async {
    final dir = await NativeBridge.pickFolder();
    if (dir == null || dir.isEmpty) return;
    final count = await s.exportAssetsToFolder(targets, dir);
    s.showToast('已导出 $count 项');
  }

  Widget _toggleChip(
    BuildContext context,
    String label,
    bool active,
    VoidCallback onTap,
  ) {
    final c = context.lc;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? c.textPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.hairline, width: 0.7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: active ? c.canvas : c.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _actionChip(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final c = context.lc;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: c.textPrimary),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(fontSize: 11.5, color: c.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
