import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

class ToolsView extends StatefulWidget {
  final AppState state;

  const ToolsView({super.key, required this.state});

  @override
  State<ToolsView> createState() => _ToolsViewState();
}

class _ToolsViewState extends State<ToolsView> {
  final TextEditingController _deviceNameCtrl = TextEditingController();
  String _deviceType = 'phone';

  @override
  void dispose() {
    _deviceNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    switch (s.currentNav) {
      case LuminNav.toolSync:
        return _buildSyncView(context, s);
      case LuminNav.toolDuplicates:
        return _buildDuplicatesView(context, s);
      case LuminNav.toolInfo:
        return _buildInfoView(context, s);
      case LuminNav.people:
        return _buildPeopleView(context, s);
      default:
        return _buildInfoView(context, s);
    }
  }

  Widget _pageWrap(BuildContext context, List<Widget> children) {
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
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _sectionCard(BuildContext context, {required Widget child}) {
    final c = context.lc;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      child: child,
    );
  }

  Widget _pillButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    bool primary = false,
    bool danger = false,
  }) {
    final c = context.lc;
    final bg = primary
        ? c.textPrimary
        : (danger ? c.danger.withValues(alpha: 0.14) : c.hoverBg);
    final fg = primary ? c.canvas : (danger ? c.danger : c.textPrimary);
    return MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.45 : 1.0,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metricTile(BuildContext context, String label, String value) {
    final c = context.lc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.tileBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.hairline, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: c.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncView(BuildContext context, AppState s) {
    final c = context.lc;
    final scan = s.scanStatus;
    final folders = s.settings.scanFolders;

    return _pageWrap(context, [
      Row(
        children: [
          Text(
            '同步',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const Spacer(),
          _pillButton(
            context,
            label: '导入文件',
            icon: Icons.upload_file_rounded,
            onTap: s.uploadFromPicker,
          ),
          const SizedBox(width: 10),
          _pillButton(
            context,
            label: scan.running ? '扫描中' : '立即扫描',
            icon: Icons.sync_rounded,
            primary: true,
            onTap: scan.running ? null : s.triggerScan,
          ),
        ],
      ),
      const SizedBox(height: 18),
      _sectionCard(
        context,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (scan.running)
                  const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: c.textSecondary,
                  ),
                const SizedBox(width: 6),
                Text(
                  scan.running ? '扫描中' : '就绪',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const Spacer(),
                if (scan.lastFinishedAt != null &&
                    scan.lastFinishedAt!.isNotEmpty)
                  Text(
                    formatDateLabel(scan.lastFinishedAt!),
                    style: TextStyle(fontSize: 12, color: c.textTertiary),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.0,
              children: [
                _metricTile(context, '已扫描', '${scan.scanned}'),
                _metricTile(context, '新增', '${scan.added}'),
                _metricTile(context, '跳过', '${scan.skipped}'),
                _metricTile(context, '错误', '${scan.errors}'),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      _sectionCard(
        context,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '扫描目录',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const Spacer(),
                _pillButton(
                  context,
                  label: '添加目录',
                  icon: Icons.create_new_folder_outlined,
                  onTap: () async {
                    final picked = await NativeBridge.pickFolder();
                    if (picked == null || picked.isEmpty) return;
                    if (s.settings.scanFolders.contains(picked)) return;
                    final updated = AppSettings.fromJson(s.settings.toJson())
                      ..scanFolders = [...s.settings.scanFolders, picked];
                    await s.saveAppSettings(updated);
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (folders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    '暂无目录',
                    style: TextStyle(fontSize: 13, color: c.textTertiary),
                  ),
                ),
              )
            else
              ...folders.map((dir) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: c.tileBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.hairline, width: 0.6),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.folder_outlined,
                          size: 18,
                          color: c.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            dir,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        GlassIconButton(
                          icon: Icons.close_rounded,
                          size: 28,
                          iconSize: 15,
                          tooltip: '移除',
                          onTap: () async {
                            final updated =
                                AppSettings.fromJson(s.settings.toJson())
                                  ..scanFolders = s.settings.scanFolders
                                      .where((e) => e != dir)
                                      .toList();
                            await s.saveAppSettings(updated);
                          },
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    ]);
  }

  Widget _buildDuplicatesView(BuildContext context, AppState s) {
    final c = context.lc;
    final groups = s.duplicates;
    var reclaimBytes = 0;
    final dupIds = <String>[];
    for (final g in groups) {
      if (g.assets.length > 1) {
        final sorted = [...g.assets]
          ..sort((a, b) => b.fileSize.compareTo(a.fileSize));
        for (final extra in sorted.skip(1)) {
          reclaimBytes += extra.fileSize;
          dupIds.add(extra.id);
        }
      }
    }

    return _pageWrap(context, [
      Row(
        children: [
          Text(
            '重复',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${groups.length} 组 · ${formatBytes(reclaimBytes)}',
            style: TextStyle(fontSize: 13, color: c.textSecondary),
          ),
          const Spacer(),
          _pillButton(
            context,
            label: '刷新',
            icon: Icons.refresh_rounded,
            onTap: s.loadDuplicates,
          ),
          const SizedBox(width: 10),
          _pillButton(
            context,
            label: '一键去重',
            icon: Icons.cleaning_services_outlined,
            primary: true,
            onTap: dupIds.isEmpty
                ? null
                : () async {
                    final ok = await _confirm(
                      context,
                      title: '一键去重',
                      action: '移除 ${dupIds.length} 项',
                    );
                    if (!ok) return;
                    await s.trashAssets(dupIds, true);
                    await s.loadDuplicates();
                  },
          ),
        ],
      ),
      const SizedBox(height: 18),
      if (s.loading && groups.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 80),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (groups.isEmpty)
        _sectionCard(
          context,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 56),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.done_all_rounded,
                    size: 36,
                    color: c.textTertiary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '暂无重复',
                    style: TextStyle(fontSize: 14, color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        )
      else
        ...groups.map((g) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _sectionCard(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${g.count} 项',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          formatBytes(g.sizeBytes),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 190,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: g.assets.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, idx) {
                          final a = g.assets[idx];
                          return Container(
                            width: 170,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: c.tileBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: c.hairline, width: 0.6),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: GestureDetector(
                                      onTap: () => s.openLightbox(a.id),
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: EditedAssetImage(
                                          url: s.api.thumbUrl(a.id),
                                          edit: a.editParams,
                                          fit: BoxFit.cover,
                                          cacheWidth: 320,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  a.fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${a.width}×${a.height}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: c.textTertiary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatBytes(a.fileSize),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: c.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => s.openLightbox(a.id),
                                      child: Text(
                                        '查看',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () async {
                                        await s.trashAssets([a.id], true);
                                        await s.loadDuplicates();
                                      },
                                      child: Text(
                                        '删除',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: c.danger,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            )),
    ]);
  }

  Widget _buildInfoView(BuildContext context, AppState s) {
    final c = context.lc;
    final st = s.stats;
    final items = <(String, String)>[
      ('总项目', '${st.localAssetCount}'),
      ('本地占用', formatBytes(st.localTotalBytes)),
      ('收藏', '${st.favoriteCount}'),
      ('视频', '${st.videoCount}'),
      ('仅本地', '${st.localOnlyCount}'),
      ('已同步', '${st.syncedCount}'),
      ('仅云端', '${st.cloudOnlyCount}'),
      ('归档', '${st.archivedCount}'),
      ('隐藏', '${st.hiddenCount}'),
      ('回收站', '${st.trashedCount}'),
      ('重复', '${st.duplicateCount}'),
    ];

    return _pageWrap(context, [
      Row(
        children: [
          Text(
            '信息',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const Spacer(),
          _pillButton(
            context,
            label: '刷新',
            icon: Icons.refresh_rounded,
            onTap: s.refreshMeta,
          ),
        ],
      ),
      const SizedBox(height: 18),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.9,
        ),
        itemBuilder: (context, i) =>
            _metricTile(context, items[i].$1, items[i].$2),
      ),
      const SizedBox(height: 22),
      _sectionCard(
        context,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '设备预设',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 36,
                    child: TextField(
                      controller: _deviceNameCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: '设备名称',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: c.textTertiary,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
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
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: c.tileBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.hairline, width: 0.7),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _deviceType,
                      dropdownColor: c.cardBg,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      items: const [
                        DropdownMenuItem(value: 'phone', child: Text('手机')),
                        DropdownMenuItem(value: 'camera', child: Text('相机')),
                        DropdownMenuItem(value: 'tablet', child: Text('平板')),
                        DropdownMenuItem(value: 'desktop', child: Text('电脑')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _deviceType = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _pillButton(
                  context,
                  label: '添加',
                  icon: Icons.add_rounded,
                  primary: true,
                  onTap: () async {
                    final name = _deviceNameCtrl.text.trim();
                    if (name.isEmpty) return;
                    await s.createDevicePreset(name, _deviceType);
                    _deviceNameCtrl.clear();
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (s.devices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  '暂无预设',
                  style: TextStyle(fontSize: 13, color: c.textTertiary),
                ),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: s.devices
                    .map((d) => Container(
                          padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
                          decoration: BoxDecoration(
                            color: c.tileBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.hairline, width: 0.6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _deviceIcon(d.deviceType),
                                size: 14,
                                color: c.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                d.name,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () => s.deleteDevicePreset(d.id),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _buildPeopleView(BuildContext context, AppState s) {
    final c = context.lc;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.people_outline_rounded,
            size: 46,
            color: c.textTertiary,
          ),
          const SizedBox(height: 12),
          Text(
            '人物',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _pillButton(
                context,
                label: '人像',
                icon: Icons.portrait_rounded,
                primary: true,
                onTap: () => s.navigate(LuminNav.typePortrait),
              ),
              const SizedBox(width: 10),
              _pillButton(
                context,
                label: '图库',
                icon: Icons.photo_library_outlined,
                onTap: () => s.navigate(LuminNav.library),
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _deviceIcon(String t) {
    switch (t) {
      case 'camera':
        return Icons.photo_camera_outlined;
      case 'tablet':
        return Icons.tablet_mac_rounded;
      case 'desktop':
        return Icons.laptop_mac_rounded;
      default:
        return Icons.phone_iphone_rounded;
    }
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String action,
  }) async {
    final c = context.lc;
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.cardBg,
        title: Text(title, style: TextStyle(color: c.textPrimary, fontSize: 16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action, style: TextStyle(color: c.danger)),
          ),
        ],
      ),
    );
    return res == true;
  }
}
