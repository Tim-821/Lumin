import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/native_bridge.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

enum _SettingsTab { appearance, folders, devices, cloud, live, about }

class SettingsModal extends StatefulWidget {
  final AppState state;

  const SettingsModal({super.key, required this.state});

  @override
  State<SettingsModal> createState() => _SettingsModalState();
}

class _SettingsModalState extends State<SettingsModal> {
  _SettingsTab _tab = _SettingsTab.appearance;

  late final TextEditingController _deviceNameCtrl;
  String _deviceType = 'phone';

  late final TextEditingController _cloudRemoteCtrl;
  late final TextEditingController _cloudFolderCtrl;
  late final TextEditingController _serverUrlCtrl;

  bool _saving = false;
  bool _cloudBusy = false;

  static const _tabs = [
    (_SettingsTab.appearance, '外观', Icons.palette_outlined),
    (_SettingsTab.folders, '目录', Icons.folder_outlined),
    (_SettingsTab.devices, '设备', Icons.devices_outlined),
    (_SettingsTab.cloud, '云端', Icons.cloud_outlined),
    (_SettingsTab.live, '动态', Icons.motion_photos_on_outlined),
    (_SettingsTab.about, '关于', Icons.info_outline_rounded),
  ];

  static const _deviceTypes = [
    ('phone', '手机', Icons.smartphone_rounded),
    ('camera', '相机', Icons.photo_camera_outlined),
    ('computer', '电脑', Icons.laptop_mac_rounded),
    ('tablet', '平板', Icons.tablet_mac_rounded),
    ('drone', '航拍', Icons.flight_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _deviceNameCtrl = TextEditingController();
    _cloudRemoteCtrl = TextEditingController(
      text: widget.state.settings.cloudRemote,
    );
    _cloudFolderCtrl = TextEditingController(
      text: widget.state.settings.cloudFolder,
    );
    _serverUrlCtrl = TextEditingController(
      text: widget.state.customServerUrl ?? widget.state.api.baseUrl,
    );
  }

  @override
  void dispose() {
    _deviceNameCtrl.dispose();
    _cloudRemoteCtrl.dispose();
    _cloudFolderCtrl.dispose();
    _serverUrlCtrl.dispose();
    super.dispose();
  }

  AppSettings _cloneSettings() {
    final s = widget.state.settings;
    return AppSettings(
      language: s.language,
      theme: s.theme,
      scanFolders: List<String>.from(s.scanFolders),
      mapProvider: s.mapProvider,
      defaultDeleteScope: s.defaultDeleteScope,
      autoBackup: s.autoBackup,
      cloudRemote: s.cloudRemote,
      cloudFolder: s.cloudFolder,
      deviceName: s.deviceName,
      accountName: s.accountName,
      hiddenPin: s.hiddenPin,
    );
  }

  Future<void> _updateSettings(void Function(AppSettings s) mutate) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final next = _cloneSettings();
      mutate(next);
      await widget.state.saveAppSettings(next);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAndAddFolder() async {
    final picked = await NativeBridge.pickFolder();
    if (picked == null || picked.trim().isEmpty) return;
    final clean = picked.trim();
    if (widget.state.settings.scanFolders.contains(clean)) {
      widget.state.showToast('目录已存在');
      return;
    }
    await _updateSettings((s) => s.scanFolders.add(clean));
  }

  Future<void> _removeFolder(String path) async {
    await _updateSettings((s) => s.scanFolders.remove(path));
  }

  Future<void> _addDevicePreset() async {
    final name = _deviceNameCtrl.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.state.createDevicePreset(name, _deviceType);
      if (mounted) _deviceNameCtrl.clear();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveCloudConfig() async {
    final remote = _cloudRemoteCtrl.text.trim();
    final folder = _cloudFolderCtrl.text.trim();
    if (remote.isEmpty || folder.isEmpty) return;
    await _updateSettings((s) {
      s.cloudRemote = remote;
      s.cloudFolder = folder;
    });
  }

  Future<void> _toggleCloudConnection() async {
    if (_cloudBusy) return;
    setState(() => _cloudBusy = true);
    try {
      if (widget.state.cloudStatus.connected) {
        await widget.state.cloudDisconnect();
      } else {
        await _saveCloudConfig();
        await widget.state.cloudConnect();
      }
    } finally {
      if (mounted) setState(() => _cloudBusy = false);
    }
  }

  void _close() => widget.state.toggleSettings(false);

  String _tabTitle(_SettingsTab tab) {
    for (final item in _tabs) {
      if (item.$1 == tab) return item.$2;
    }
    return '设置';
  }

  String _deviceTypeLabel(String type) {
    for (final item in _deviceTypes) {
      if (item.$1 == type) return item.$2;
    }
    return '设备';
  }

  IconData _deviceTypeIcon(String type) {
    for (final item in _deviceTypes) {
      if (item.$1 == type) return item.$3;
    }
    return Icons.devices_other_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        final c = context.lc;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): _close,
          },
          child: Focus(
            autofocus: true,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _close,
                    child: Container(
                      color: Colors.black.withValues(
                        alpha: context.isDark ? 0.56 : 0.24,
                      ),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final modalWidth =
                        (constraints.maxWidth - 48).clamp(380.0, 800.0);
                    final modalHeight =
                        (constraints.maxHeight - 48).clamp(360.0, 540.0);
                    final navWidth = modalWidth < 560 ? 132.0 : 184.0;

                    return Center(
                      child: GestureDetector(
                        onTap: () {},
                        child: GlassSurface(
                          width: modalWidth,
                          height: modalHeight,
                          borderRadius: 20,
                          blur: 34,
                          child: Row(
                            children: [
                              _buildLeftNav(c, navWidth),
                              Container(width: 0.7, color: c.hairline),
                              Expanded(child: _buildRightPane(c)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLeftNav(LuminColors c, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
            child: Text(
              '设置',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: _tabs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 3),
              itemBuilder: (context, index) {
                final item = _tabs[index];
                final active = item.$1 == _tab;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = item.$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: active ? c.activeBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            item.$3,
                            size: 16,
                            color: active ? c.textPrimary : c.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            item.$2,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w500,
                              color: active ? c.textPrimary : c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightPane(LuminColors c) {
    return Column(
      children: [
        Container(
          height: 54,
          padding: const EdgeInsets.fromLTRB(22, 0, 14, 0),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.hairline, width: 0.7)),
          ),
          child: Row(
            children: [
              Text(
                _tabTitle(_tab),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              GlassIconButton(
                icon: Icons.close_rounded,
                onTap: _close,
                size: 30,
                iconSize: 16,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: switch (_tab) {
              _SettingsTab.appearance => _buildAppearanceTab(c),
              _SettingsTab.folders => _buildFoldersTab(c),
              _SettingsTab.devices => _buildDevicesTab(c),
              _SettingsTab.cloud => _buildCloudTab(c),
              _SettingsTab.live => _buildLiveTab(c),
              _SettingsTab.about => _buildAboutTab(c),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAppearanceTab(LuminColors c) {
    final s = widget.state.settings;
    final scopeValue =
        s.defaultDeleteScope == 'both' ? 'all' : s.defaultDeleteScope;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsCard(
          c: c,
          children: [
            _SettingsRow(
              c: c,
              label: '主题',
              trailing: GlassSegmentedControl<String>(
                height: 32,
                items: const [
                  ('auto', '自动'),
                  ('light', '浅色'),
                  ('dark', '深色'),
                ],
                value: s.theme,
                onChanged: (v) => widget.state.setTheme(v),
              ),
            ),
            _Divider(c: c),
            _SettingsRow(
              c: c,
              label: '默认删除',
              trailing: GlassSegmentedControl<String>(
                height: 32,
                items: const [
                  ('local_only', '仅删本地'),
                  ('cloud_only', '仅删云端'),
                  ('all', '彻底删除'),
                ],
                value: const {'local_only', 'cloud_only', 'all'}
                        .contains(scopeValue)
                    ? scopeValue
                    : 'local_only',
                onChanged: (v) =>
                    _updateSettings((next) => next.defaultDeleteScope = v),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFoldersTab(LuminColors c) {
    final folders = widget.state.settings.scanFolders;
    final scan = widget.state.scanStatus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '共 ${folders.length} 个目录',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: c.textSecondary,
              ),
            ),
            const Spacer(),
            _ActionPill(
              c: c,
              icon: Icons.add_rounded,
              label: '添加目录',
              onTap: _saving ? null : _pickAndAddFolder,
            ),
            const SizedBox(width: 8),
            _ActionPill(
              c: c,
              icon: scan.running
                  ? Icons.sync_rounded
                  : Icons.manage_search_rounded,
              label: scan.running ? '扫描中' : '立即扫描',
              primary: true,
              onTap: scan.running ? null : () => widget.state.triggerScan(),
            ),
          ],
        ),
        if (scan.running || scan.scanned > 0) ...[
          const SizedBox(height: 12),
          _SettingsCard(
            c: c,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _MetricInline(c: c, label: '已扫描', value: '${scan.scanned}'),
                  _MetricInline(c: c, label: '新增', value: '${scan.added}'),
                  _MetricInline(c: c, label: '跳过', value: '${scan.skipped}'),
                  if (scan.errors > 0)
                    _MetricInline(c: c, label: '异常', value: '${scan.errors}'),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (folders.isEmpty)
          _EmptyPanel(c: c, icon: Icons.folder_open_rounded, label: '暂无目录')
        else
          _SettingsCard(
            c: c,
            children: [
              for (var i = 0; i < folders.length; i++) ...[
                if (i > 0) _Divider(c: c),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.folder_outlined,
                        size: 17,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          folders[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassIconButton(
                        icon: Icons.close_rounded,
                        size: 26,
                        iconSize: 14,
                        onTap: _saving
                            ? null
                            : () => _removeFolder(folders[i]),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildDevicesTab(LuminColors c) {
    final devices = widget.state.devices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsCard(
          c: c,
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: _CompactInput(
                    c: c,
                    controller: _deviceNameCtrl,
                    hint: '设备名称',
                    onSubmitted: (_) => _addDevicePreset(),
                  ),
                ),
                const SizedBox(width: 10),
                _ActionPill(
                  c: c,
                  icon: Icons.add_rounded,
                  label: '添加',
                  primary: true,
                  onTap: _saving ? null : _addDevicePreset,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _deviceTypes.map((entry) {
                final selected = _deviceType == entry.$1;
                return MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => setState(() => _deviceType = entry.$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: selected ? c.textPrimary : c.tileBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected ? c.textPrimary : c.hairline,
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            entry.$3,
                            size: 14,
                            color: selected ? c.canvas : c.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            entry.$2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected ? c.canvas : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (devices.isEmpty)
          _EmptyPanel(c: c, icon: Icons.devices_outlined, label: '暂无设备')
        else
          _SettingsCard(
            c: c,
            children: [
              for (var i = 0; i < devices.length; i++) ...[
                if (i > 0) _Divider(c: c),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _deviceTypeIcon(devices[i].deviceType),
                        size: 17,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          devices[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: c.tileBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _deviceTypeLabel(devices[i].deviceType),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassIconButton(
                        icon: Icons.delete_outline_rounded,
                        size: 26,
                        iconSize: 15,
                        onTap: () =>
                            widget.state.deleteDevicePreset(devices[i].id),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildCloudTab(LuminColors c) {
    final s = widget.state.settings;
    final cloud = widget.state.cloudStatus;
    final connected = cloud.connected;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsCard(
          c: c,
          children: [
            _SettingsRow(
              c: c,
              label: '状态',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: connected
                          ? const Color(0xFF34C759)
                          : c.textTertiary,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    connected ? '已连接' : '未连接',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ActionPill(
                    c: c,
                    icon: connected
                        ? Icons.link_off_rounded
                        : Icons.link_rounded,
                    label: connected ? '断开' : '连接',
                    primary: !connected,
                    onTap: _cloudBusy ? null : _toggleCloudConnection,
                  ),
                ],
              ),
            ),
            _Divider(c: c),
            _SettingsRow(
              c: c,
              label: '自动备份',
              trailing: _MinimalSwitch(
                c: c,
                value: s.autoBackup,
                onChanged: (v) =>
                    _updateSettings((next) => next.autoBackup = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          c: c,
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 76,
                  child: Text(
                    '远程名称',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: _CompactInput(
                    c: c,
                    controller: _cloudRemoteCtrl,
                    hint: 'gdrive',
                    onSubmitted: (_) => _saveCloudConfig(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 76,
                  child: Text(
                    '云端目录',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: _CompactInput(
                    c: c,
                    controller: _cloudFolderCtrl,
                    hint: 'Lumin',
                    onSubmitted: (_) => _saveCloudConfig(),
                  ),
                ),
                const SizedBox(width: 10),
                _ActionPill(
                  c: c,
                  icon: Icons.check_rounded,
                  label: '保存',
                  onTap: _saving ? null : _saveCloudConfig,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          c: c,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          children: [
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                _MetricInline(
                  c: c,
                  label: '已用',
                  value: formatBytes(cloud.usedBytes),
                ),
                _MetricInline(
                  c: c,
                  label: '已同步',
                  value: '${cloud.syncedCount}',
                ),
                _MetricInline(
                  c: c,
                  label: '仅本地',
                  value: '${cloud.localOnlyCount}',
                ),
                _MetricInline(
                  c: c,
                  label: '仅云端',
                  value: '${cloud.cloudOnlyCount}',
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLiveTab(LuminColors c) {
    final s = widget.state;
    return _SettingsCard(
      c: c,
      children: [
        _SettingsRow(
          c: c,
          label: '翻页自动播放',
          trailing: _MinimalSwitch(
            c: c,
            value: s.liveAutoPlay,
            onChanged: (v) => s.setLivePrefs(autoPlay: v),
          ),
        ),
        _Divider(c: c),
        _SettingsRow(
          c: c,
          label: '循环播放',
          trailing: _MinimalSwitch(
            c: c,
            value: s.liveLoop,
            onChanged: (v) => s.setLivePrefs(loop: v),
          ),
        ),
        _Divider(c: c),
        _SettingsRow(
          c: c,
          label: '播放声音',
          trailing: _MinimalSwitch(
            c: c,
            value: s.liveSound,
            onChanged: (v) => s.setLivePrefs(sound: v),
          ),
        ),
      ],
    );
  }

  Widget _buildAboutTab(LuminColors c) {
    final ready = widget.state.backendReady;
    final stats = widget.state.stats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsCard(
          c: c,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: c.textPrimary,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 20,
                    color: c.canvas,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '流明 LUMIN v0.3.0',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: ready ? const Color(0xFF34C759) : c.danger,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            ready ? '服务正常' : '服务离线',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _ActionPill(
                  c: c,
                  icon: Icons.refresh_rounded,
                  label: '刷新',
                  onTap: () => widget.state.refreshMeta(),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsCard(
          c: c,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Text(
                    '服务地址',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _CompactInput(
                      c: c,
                      controller: _serverUrlCtrl,
                      hint: 'http://192.168.0.110:2290',
                      onSubmitted: (v) => widget.state.setCustomServerUrl(v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ActionPill(
                    c: c,
                    icon: Icons.link_rounded,
                    label: '连接',
                    primary: true,
                    onTap: () => widget.state.setCustomServerUrl(_serverUrlCtrl.text),
                  ),
                ],
              ),
            ),
            _Divider(c: c),
            _SettingsRow(
              c: c,
              label: '索引总数',
              trailing: Text(
                '${stats.localAssetCount}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ),
            _Divider(c: c),
            _SettingsRow(
              c: c,
              label: '本地占用',
              trailing: Text(
                formatBytes(stats.localTotalBytes),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ),
            _Divider(c: c),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _MetricInline(
                    c: c,
                    label: '收藏',
                    value: '${stats.favoriteCount}',
                  ),
                  _MetricInline(
                    c: c,
                    label: '视频',
                    value: '${stats.videoCount}',
                  ),
                  _MetricInline(
                    c: c,
                    label: '归档',
                    value: '${stats.archivedCount}',
                  ),
                  _MetricInline(
                    c: c,
                    label: '隐藏',
                    value: '${stats.hiddenCount}',
                  ),
                  _MetricInline(
                    c: c,
                    label: '删除',
                    value: '${stats.trashedCount}',
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final LuminColors c;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  const _SettingsCard({
    required this.c,
    required this.children,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.cardBg.withValues(alpha: context.isDark ? 0.68 : 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final LuminColors c;
  final String label;
  final Widget trailing;

  const _SettingsRow({
    required this.c,
    required this.label,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final LuminColors c;

  const _Divider({required this.c});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 0.7,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: c.hairline,
    );
  }
}

class _ActionPill extends StatelessWidget {
  final LuminColors c;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;

  const _ActionPill({
    required this.c,
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final bg = primary ? c.textPrimary : c.tileBg;
    final fg = primary ? c.canvas : c.textPrimary;

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: disabled ? 0.45 : 1.0,
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: primary ? c.textPrimary : c.hairline,
                width: 0.7,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
}

class _CompactInput extends StatelessWidget {
  final LuminColors c;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;

  const _CompactInput({
    required this.c,
    required this.controller,
    required this.hint,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: c.tileBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        onSubmitted: onSubmitted,
        style: TextStyle(fontSize: 13, color: c.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

class _MinimalSwitch extends StatelessWidget {
  final LuminColors c;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _MinimalSwitch({
    required this.c,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 40,
          height: 24,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: value ? c.textPrimary : c.tileBg,
            border: Border.all(
              color: value ? c.textPrimary : c.hairline,
              width: 0.7,
            ),
          ),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 19,
            height: 19,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value ? c.canvas : c.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricInline extends StatelessWidget {
  final LuminColors c;
  final String label;
  final String value;

  const _MetricInline({
    required this.c,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: c.textSecondary),
        ),
        const SizedBox(width: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  final LuminColors c;
  final IconData icon;
  final String label;

  const _EmptyPanel({
    required this.c,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: c.cardBg.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.hairline, width: 0.7),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: c.textTertiary),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(fontSize: 13, color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}
