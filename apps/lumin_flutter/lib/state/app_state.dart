import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../services/lumin_api.dart';
import '../services/native_bridge.dart';

class ShareGroup {
  final String id;
  final String name;
  final List<String> memberIds;
  final String createdAt;

  const ShareGroup({
    required this.id,
    required this.name,
    required this.memberIds,
    required this.createdAt,
  });

  factory ShareGroup.fromJson(Map<String, dynamic> j) => ShareGroup(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        memberIds:
            ((j['member_ids'] as List?) ?? []).map((e) => e.toString()).toList(),
        createdAt: j['created_at'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'member_ids': memberIds,
        'created_at': createdAt,
      };
}

enum LuminNav {
  library,
  memories,
  favorites,
  people,
  places,
  sharing,
  cloud,
  typeVideo,
  typeLive,
  typeBurst,
  typeScreenshot,
  typeRaw,
  typePortrait,
  toolSync,
  toolDuplicates,
  toolLarge,
  toolInfo,
  toolArchive,
  toolHidden,
  toolTrash,
  album,
  folder,
}

enum ViewScale { years, months, all }

class AppState extends ChangeNotifier {
  final LuminApi api = LuminApi();

  LuminNav currentNav = LuminNav.library;
  String? activeAlbumId;
  String? activeFolderPath;
  String? activeMemoryId;

  ViewScale viewScale = ViewScale.all;
  int zoomLevel = 3; // 1 (largest) .. 6 (smallest)
  bool squareAspect = true;
  bool sidebarCollapsed = Platform.isAndroid || Platform.isIOS;
  String? customServerUrl;

  String searchQuery = '';
  String? filterDevice;
  String? filterMediaType;
  String? filterCloudStatus;
  String sortBy = 'taken_at';

  List<Asset> assets = [];
  int totalAssets = 0;
  bool loading = false;
  bool backendReady = false;
  bool _usingClientSideFilter = false;

  final Set<String> selectedIds = <String>{};
  bool selectAllMode = false;

  // Live Photo global preferences (short-press executes, long-press sets prefs)
  bool liveAutoPlay = true;
  bool liveLoop = false;
  bool liveSound = false;

  // Local share groups persisted in ui_prefs.json
  List<ShareGroup> shareGroups = [];

  // Cached metadata
  List<Album> albums = [];
  List<FolderSummary> folders = [];
  List<DevicePreset> devices = [];
  List<DuplicateGroup> duplicates = [];
  List<MemoryCollection> memories = [];
  List<Friend> friends = [];
  StorageStats stats = const StorageStats();
  AppSettings settings = AppSettings();
  CloudStatus cloudStatus = const CloudStatus();
  ScanStatus scanStatus = const ScanStatus();

  bool hiddenUnlocked = false;
  Timer? _scanTimer;

  // Modal / overlay state
  String? lightboxAssetId;
  String? editorAssetId;
  bool showInspector = false;
  bool showSettings = false;
  bool showCompare = false;
  String? shareAssetId;
  String? toastMessage;
  Timer? _toastTimer;

  ThemeMode get themeMode {
    switch (settings.theme) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String get currentTitle {
    switch (currentNav) {
      case LuminNav.library:
        return activeMemoryId != null ? '回忆' : '图库';
      case LuminNav.memories:
        return '精选';
      case LuminNav.favorites:
        return '收藏';
      case LuminNav.people:
        return '人物';
      case LuminNav.places:
        return '地点';
      case LuminNav.sharing:
        return '共享';
      case LuminNav.cloud:
        return '云端';
      case LuminNav.typeVideo:
        return '视频';
      case LuminNav.typeLive:
        return '动态';
      case LuminNav.typeBurst:
        return '连拍';
      case LuminNav.typeScreenshot:
        return '截屏';
      case LuminNav.typeRaw:
        return 'RAW';
      case LuminNav.typePortrait:
        return '人像';
      case LuminNav.toolSync:
        return '同步';
      case LuminNav.toolDuplicates:
        return '重复';
      case LuminNav.toolLarge:
        return '大件';
      case LuminNav.toolInfo:
        return '信息';
      case LuminNav.toolArchive:
        return '归档';
      case LuminNav.toolHidden:
        return '隐藏';
      case LuminNav.toolTrash:
        return '删除';
      case LuminNav.album:
        final a = albums.where((e) => e.id == activeAlbumId).firstOrNull;
        return a?.name ?? '相簿';
      case LuminNav.folder:
        final f = folders.where((e) => e.path == activeFolderPath).firstOrNull;
        return f?.name ?? '文件夹';
    }
  }

  bool get isGridNav {
    if (currentNav == LuminNav.album) return activeAlbumId != null;
    return const {
      LuminNav.library,
      LuminNav.favorites,
      LuminNav.typeVideo,
      LuminNav.typeLive,
      LuminNav.typeBurst,
      LuminNav.typeScreenshot,
      LuminNav.typeRaw,
      LuminNav.typePortrait,
      LuminNav.toolLarge,
      LuminNav.toolArchive,
      LuminNav.toolHidden,
      LuminNav.toolTrash,
      LuminNav.folder,
    }.contains(currentNav);
  }

  void showToast(String msg) {
    toastMessage = msg;
    _toastTimer?.cancel();
    notifyListeners();
    _toastTimer = Timer(const Duration(seconds: 2), () {
      toastMessage = null;
      notifyListeners();
    });
  }

  Future<void> init() async {
    _loadUiPrefs();
    if (customServerUrl != null && customServerUrl!.isNotEmpty) {
      api.baseUrl = customServerUrl!;
    } else if (Platform.isIOS) {
      api.baseUrl = 'http://127.0.0.1:2290';
    } else {
      final port = await NativeBridge.ensureBackend();
      api.baseUrl = 'http://127.0.0.1:$port';
    }
    backendReady = await api.health();
    notifyListeners();
    await Future.wait([
      refreshMeta(),
      loadAssets(),
    ]);
  }

  Future<void> setCustomServerUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    customServerUrl = clean.isEmpty ? null : clean;
    if (customServerUrl != null) {
      api.baseUrl = customServerUrl!;
    } else {
      final port = await NativeBridge.ensureBackend();
      api.baseUrl = 'http://127.0.0.1:$port';
    }
    _saveUiPrefs();
    backendReady = await api.health();
    notifyListeners();
    if (backendReady) {
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已连接');
    } else {
      showToast('连接失败');
    }
  }

  File? _uiPrefsFile() {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return null;
    if (Platform.isMacOS) {
      return File('$home/Library/Application Support/lumin/ui_prefs.json');
    }
    return File('$home/.local/share/lumin/ui_prefs.json');
  }

  void _loadUiPrefs() {
    try {
      final f = _uiPrefsFile();
      if (f == null || !f.existsSync()) return;
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      liveAutoPlay = j['live_auto_play'] as bool? ?? liveAutoPlay;
      liveLoop = j['live_loop'] as bool? ?? liveLoop;
      liveSound = j['live_sound'] as bool? ?? liveSound;
      customServerUrl = j['custom_server_url'] as String?;
      final rawGroups = (j['share_groups'] as List?) ?? const [];
      shareGroups = rawGroups
          .whereType<Map>()
          .map((e) => ShareGroup.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {}
  }

  void _saveUiPrefs() {
    try {
      final f = _uiPrefsFile();
      if (f == null) return;
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(jsonEncode({
        'live_auto_play': liveAutoPlay,
        'live_loop': liveLoop,
        'live_sound': liveSound,
        'custom_server_url': customServerUrl,
        'share_groups': shareGroups.map((g) => g.toJson()).toList(),
      }));
    } catch (_) {}
  }

  Future<void> refreshMeta() async {
    try {
      final results = await Future.wait([
        api.getSettings(),
        api.getStats(),
        api.listAlbums(),
        api.listFolders(),
        api.listDevices(),
        api.getCloudStatus(),
        api.getScanStatus(),
      ]);
      settings = results[0] as AppSettings;
      stats = results[1] as StorageStats;
      albums = results[2] as List<Album>;
      folders = results[3] as List<FolderSummary>;
      devices = results[4] as List<DevicePreset>;
      cloudStatus = results[5] as CloudStatus;
      scanStatus = results[6] as ScanStatus;
      backendReady = true;
      notifyListeners();
      if (scanStatus.running) _startScanPolling();
    } catch (_) {
      backendReady = false;
      notifyListeners();
    }
  }

  Future<void> navigate(
    LuminNav nav, {
    String? albumId,
    String? folderPath,
    String? memoryId,
  }) async {
    if (nav == LuminNav.toolHidden && !hiddenUnlocked) {
      final ok = await NativeBridge.authenticateBiometrics(reason: '解锁隐藏');
      if (!ok) {
        showToast('未通过验证');
        return;
      }
      hiddenUnlocked = true;
    }
    currentNav = nav;
    activeAlbumId = albumId;
    activeFolderPath = folderPath;
    activeMemoryId = memoryId;
    selectedIds.clear();
    selectAllMode = false;
    if (Platform.isAndroid || Platform.isIOS) {
      sidebarCollapsed = true;
    }
    notifyListeners();

    if (nav == LuminNav.memories) {
      await loadMemories();
    } else if (nav == LuminNav.toolDuplicates) {
      await loadDuplicates();
    } else if (nav == LuminNav.sharing) {
      await loadFriends();
    } else if (nav == LuminNav.cloud) {
      await refreshMeta();
      await loadAssets();
    } else if (nav == LuminNav.places) {
      await loadGpsAssets();
    } else if (nav == LuminNav.toolInfo) {
      await refreshMeta();
    } else if (nav == LuminNav.toolSync) {
      await refreshMeta();
    } else if (isGridNav) {
      await loadAssets();
    }
  }

  Map<String, String> currentQueryMap() {
    final qp = <String, String>{};
    if (searchQuery.trim().isNotEmpty) qp['search'] = searchQuery.trim();
    if (filterDevice != null && filterDevice!.isNotEmpty) {
      qp['device_tag'] = filterDevice!;
    }
    if (filterMediaType != null && filterMediaType!.isNotEmpty) {
      qp['media_type'] = filterMediaType!;
    }
    if (filterCloudStatus != null && filterCloudStatus!.isNotEmpty) {
      qp['cloud_status'] = filterCloudStatus!;
    }
    if (currentNav == LuminNav.favorites) qp['favorite_only'] = 'true';
    if (currentNav == LuminNav.toolTrash) qp['trashed'] = 'true';
    if (currentNav == LuminNav.toolArchive) qp['archived'] = 'true';
    if (currentNav == LuminNav.toolHidden) qp['hidden'] = 'true';
    if (currentNav == LuminNav.typeVideo) qp['media_type'] = 'video';
    if (currentNav == LuminNav.typeLive) qp['media_type'] = 'live_photo';
    if (currentNav == LuminNav.typeBurst) qp['smart_category'] = 'burst';
    if (currentNav == LuminNav.typeScreenshot) {
      qp['smart_category'] = 'screenshots';
    }
    if (currentNav == LuminNav.typeRaw) qp['smart_category'] = 'raw';
    if (currentNav == LuminNav.typePortrait) qp['smart_category'] = 'portrait';
    if (currentNav == LuminNav.album && activeAlbumId != null) {
      qp['album_id'] = activeAlbumId!;
    }
    if (currentNav == LuminNav.folder && activeFolderPath != null) {
      qp['folder_path'] = activeFolderPath!;
    }
    if (currentNav == LuminNav.places) qp['has_gps'] = 'true';
    if (currentNav == LuminNav.toolLarge) {
      qp['min_size_bytes'] = '${5 * 1024 * 1024}';
      qp['sort_by'] = 'size_desc';
    } else if (sortBy != 'taken_at') {
      qp['sort_by'] = sortBy;
    }
    return qp;
  }

  static const int _pageSize = 2500;
  static const int _maxLoadedAssets = 12000;

  Future<(List<Asset>, int)> _fetchPagedAssets({
    String? search,
    String? mediaType,
    String? smartCategory,
    String? deviceTag,
    String? cloudStatus,
    bool? favoriteOnly,
    bool? trashed,
    bool? archived,
    bool? hidden,
    bool? hasGps,
    String? albumId,
    String? folderPath,
    int? minSizeBytes,
    String? sortBy,
  }) async {
    final collected = <Asset>[];
    var total = 0;
    var offset = 0;

    while (collected.length < _maxLoadedAssets) {
      final (items, pageTotal) = await api.listAssets(
        search: search,
        mediaType: mediaType,
        smartCategory: smartCategory,
        deviceTag: deviceTag,
        cloudStatus: cloudStatus,
        favoriteOnly: favoriteOnly,
        trashed: trashed,
        archived: archived,
        hidden: hidden,
        hasGps: hasGps,
        albumId: albumId,
        folderPath: folderPath,
        minSizeBytes: minSizeBytes,
        sortBy: sortBy,
        limit: _pageSize,
        offset: offset,
      );
      total = pageTotal;
      if (items.isEmpty) break;
      collected.addAll(items);
      offset += items.length;
      if (collected.length >= total || items.length < _pageSize) break;
    }

    if (collected.length > _maxLoadedAssets) {
      return (collected.sublist(0, _maxLoadedAssets), total);
    }
    return (collected, total);
  }

  bool get _supportsSmartCategoryFallback => const {
        LuminNav.typeScreenshot,
        LuminNav.typeRaw,
        LuminNav.typeLive,
        LuminNav.typeBurst,
        LuminNav.typePortrait,
      }.contains(currentNav);

  List<Asset> _filterSmartCategoryClientSide(List<Asset> source) {
    Set<String> pairedLiveKeys = const <String>{};
    if (currentNav == LuminNav.typeLive) {
      final movKeys = <String>{};
      for (final a in source) {
        final lowerPath = a.filePath.toLowerCase();
        if (lowerPath.endsWith('.mov') && (a.durationMs == null || a.durationMs! <= 6000)) {
          final dot = lowerPath.lastIndexOf('.');
          if (dot > 0) movKeys.add(lowerPath.substring(0, dot));
        }
      }
      pairedLiveKeys = movKeys;
    }

    return source.where((a) {
      final name = a.fileName.toLowerCase();
      final path = a.filePath.toLowerCase();
      final mime = a.mimeType.toLowerCase();
      final dot = name.lastIndexOf('.');
      final ext = dot >= 0 ? name.substring(dot) : '';

      switch (currentNav) {
        case LuminNav.typeScreenshot:
          return a.smartCategory == 'screenshots' ||
              name.contains('screenshot') ||
              name.contains('screen_shot') ||
              name.contains('screen-shot') ||
              name.contains('screen shot') ||
              name.contains('screencap') ||
              name.contains('截屏') ||
              name.contains('截图') ||
              path.contains('/screenshots/');
        case LuminNav.typeRaw:
          const rawExts = {
            '.dng',
            '.cr2',
            '.cr3',
            '.nef',
            '.nrw',
            '.arw',
            '.srf',
            '.sr2',
            '.raf',
            '.orf',
            '.rw2',
            '.pef',
            '.raw',
            '.3fr',
            '.fff',
            '.iiq',
          };
          return a.smartCategory == 'raw' ||
              rawExts.contains(ext) ||
              mime.contains('raw') ||
              mime.contains('dng');
        case LuminNav.typeLive:
          if (a.mediaType == 'live_photo' || a.smartCategory == 'live') {
            return true;
          }
          if (ext == '.gif' || ext == '.webp') return true;
          if (name.contains('mvimg_') || name.contains('live_photo') || name.contains('motion')) {
            return true;
          }
          if (!a.isVideo) {
            final pathDot = path.lastIndexOf('.');
            if (pathDot > 0 && pairedLiveKeys.contains(path.substring(0, pathDot))) {
              return true;
            }
          }
          return false;
        case LuminNav.typeBurst:
          return a.smartCategory == 'burst' ||
              name.contains('burst') ||
              name.contains('连拍') ||
              RegExp(r'(_burst|burst_|_b\d{2,}\.)').hasMatch(name);
        case LuminNav.typePortrait:
          if (a.smartCategory == 'portrait') return true;
          if (a.isVideo) return false;
          if (name.contains('portrait') || name.contains('人像') || name.contains('bokeh')) {
            return true;
          }
          return a.height > a.width && a.width > 0;
        default:
          return true;
      }
    }).toList();
  }

  Future<void> loadAssets() async {
    loading = true;
    _usingClientSideFilter = false;
    notifyListeners();
    try {
      final qp = currentQueryMap();
      final (items, total) = await _fetchPagedAssets(
        search: qp['search'],
        mediaType: qp['media_type'],
        smartCategory: qp['smart_category'],
        deviceTag: qp['device_tag'],
        cloudStatus: qp['cloud_status'],
        favoriteOnly: qp['favorite_only'] == 'true',
        trashed: qp['trashed'] == 'true',
        archived: qp['archived'] == 'true',
        hidden: qp['hidden'] == 'true',
        hasGps: qp['has_gps'] == 'true',
        albumId: qp['album_id'],
        folderPath: qp['folder_path'],
        minSizeBytes: int.tryParse(qp['min_size_bytes'] ?? ''),
        sortBy: qp['sort_by'],
      );

      if (activeMemoryId != null) {
        if (memories.isEmpty) {
          memories = await api.listMemories();
        }
        final mem = memories.where((m) => m.id == activeMemoryId).firstOrNull;
        if (mem != null) {
          final byId = <String, Asset>{for (final a in items) a.id: a};
          final matched = <Asset>[];
          for (final id in mem.assetIds) {
            final found = byId[id] ?? await api.getAsset(id);
            if (found != null) matched.add(found);
          }
          assets = matched;
          totalAssets = matched.length;
          _usingClientSideFilter = true;
        } else {
          assets = items;
          totalAssets = total;
        }
      } else if (items.isEmpty && _supportsSmartCategoryFallback) {
        final (allItems, _) = await _fetchPagedAssets(
          search: qp['search'],
          mediaType: filterMediaType,
          deviceTag: qp['device_tag'],
          cloudStatus: qp['cloud_status'],
          sortBy: qp['sort_by'],
        );
        final filtered = _filterSmartCategoryClientSide(allItems);
        assets = filtered;
        totalAssets = filtered.length;
        _usingClientSideFilter = true;
      } else {
        assets = items;
        totalAssets = total;
      }
      backendReady = true;
    } catch (_) {
      backendReady = false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadGpsAssets() async {
    loading = true;
    _usingClientSideFilter = false;
    notifyListeners();
    try {
      final (items, total) = await _fetchPagedAssets(hasGps: true);
      assets = items;
      totalAssets = total;
    } catch (_) {} finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadDuplicates() async {
    loading = true;
    notifyListeners();
    try {
      duplicates = await api.listDuplicates();
    } catch (_) {} finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadMemories() async {
    loading = true;
    notifyListeners();
    try {
      memories = await api.listMemories();
    } catch (_) {} finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadFriends() async {
    loading = true;
    notifyListeners();
    try {
      friends = await api.listFriends();
    } catch (_) {} finally {
      loading = false;
      notifyListeners();
    }
  }

  void setViewScale(ViewScale scale) {
    viewScale = scale;
    notifyListeners();
  }

  void changeZoom(int delta) {
    final next = (zoomLevel + delta).clamp(1, 6);
    if (next != zoomLevel) {
      zoomLevel = next;
      notifyListeners();
    }
  }

  void toggleSquareAspect() {
    squareAspect = !squareAspect;
    notifyListeners();
  }

  void toggleSidebar() {
    sidebarCollapsed = !sidebarCollapsed;
    notifyListeners();
  }

  void setSearch(String q) {
    searchQuery = q;
    loadAssets();
  }

  void setFilters({
    String? device,
    String? mediaType,
    String? cloud,
    String? sort,
    bool clearDevice = false,
    bool clearMediaType = false,
    bool clearCloud = false,
  }) {
    if (clearDevice) {
      filterDevice = null;
    } else if (device != null) {
      filterDevice = device.isEmpty ? null : device;
    }

    if (clearMediaType) {
      filterMediaType = null;
    } else if (mediaType != null) {
      filterMediaType = mediaType.isEmpty ? null : mediaType;
    }

    if (clearCloud) {
      filterCloudStatus = null;
    } else if (cloud != null) {
      filterCloudStatus = cloud.isEmpty ? null : cloud;
    }

    if (sort != null) sortBy = sort;
    loadAssets();
  }

  void toggleSelect(String id) {
    if (selectedIds.contains(id)) {
      selectedIds.remove(id);
      selectAllMode = false;
    } else {
      selectedIds.add(id);
    }
    notifyListeners();
  }

  void toggleSelectGroup(List<String> ids) {
    final allSelected = ids.every(selectedIds.contains);
    if (allSelected) {
      selectedIds.removeAll(ids);
      selectAllMode = false;
    } else {
      selectedIds.addAll(ids);
    }
    notifyListeners();
  }

  Future<void> selectAllInCurrentView() async {
    if (_usingClientSideFilter || assets.length == totalAssets) {
      selectedIds
        ..clear()
        ..addAll(assets.map((a) => a.id));
      selectAllMode = true;
      notifyListeners();
      showToast('已选 ${selectedIds.length} 项');
      return;
    }
    try {
      final allIds = await api.listAllAssetIds(currentQueryMap());
      selectedIds
        ..clear()
        ..addAll(allIds);
      selectAllMode = true;
      notifyListeners();
      showToast('已选 ${allIds.length} 项');
    } catch (_) {
      selectedIds
        ..clear()
        ..addAll(assets.map((a) => a.id));
      selectAllMode = true;
      notifyListeners();
    }
  }

  void clearSelection() {
    selectedIds.clear();
    selectAllMode = false;
    if (Platform.isAndroid || Platform.isIOS) {
      sidebarCollapsed = true;
    }
    notifyListeners();
  }

  void setLivePrefs({bool? autoPlay, bool? loop, bool? sound}) {
    if (autoPlay != null) liveAutoPlay = autoPlay;
    if (loop != null) liveLoop = loop;
    if (sound != null) liveSound = sound;
    _saveUiPrefs();
    notifyListeners();
  }

  void createShareGroup(String name, List<String> memberIds) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final id = 'grp_${DateTime.now().microsecondsSinceEpoch}';
    shareGroups = [
      ShareGroup(
        id: id,
        name: clean,
        memberIds: List<String>.from(memberIds),
        createdAt: DateTime.now().toIso8601String(),
      ),
      ...shareGroups,
    ];
    _saveUiPrefs();
    notifyListeners();
    showToast('已建群');
  }

  void deleteShareGroup(String id) {
    shareGroups = shareGroups.where((g) => g.id != id).toList();
    _saveUiPrefs();
    notifyListeners();
    showToast('已移除');
  }

  Future<int> exportAssetsToFolder(List<Asset> targets, String destDir) async {
    if (targets.isEmpty) return 0;
    final dir = Directory(destDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    var copied = 0;
    for (final asset in targets) {
      final src = File(asset.filePath);
      if (!src.existsSync()) continue;
      final baseName = asset.fileName.isNotEmpty
          ? asset.fileName
          : src.uri.pathSegments.last;
      var dest = File('${dir.path}/$baseName');
      if (dest.existsSync()) {
        final dot = baseName.lastIndexOf('.');
        final stem = dot > 0 ? baseName.substring(0, dot) : baseName;
        final ext = dot > 0 ? baseName.substring(dot) : '';
        var n = 1;
        while (dest.existsSync()) {
          dest = File('${dir.path}/${stem}_$n$ext');
          n++;
        }
      }
      await src.copy(dest.path);
      copied++;
    }
    return copied;
  }

  void openLightbox(String id) {
    lightboxAssetId = id;
    notifyListeners();
  }

  void closeLightbox() {
    lightboxAssetId = null;
    showInspector = false;
    notifyListeners();
  }

  void toggleInspector([bool? open]) {
    showInspector = open ?? !showInspector;
    notifyListeners();
  }

  void openAlbumOverview() {
    navigate(LuminNav.album);
  }

  void openEditor(String id) {
    editorAssetId = id;
    notifyListeners();
  }

  void closeEditor() {
    editorAssetId = null;
    notifyListeners();
  }

  void toggleSettings(bool open) {
    showSettings = open;
    notifyListeners();
  }

  void openCompare() {
    if (selectedIds.length >= 2) {
      showCompare = true;
      notifyListeners();
    }
  }

  void closeCompare() {
    showCompare = false;
    notifyListeners();
  }

  void openShare(String? assetId) {
    shareAssetId = assetId;
    notifyListeners();
  }

  void lockHidden() {
    hiddenUnlocked = false;
    if (currentNav == LuminNav.toolHidden) {
      navigate(LuminNav.library);
    } else {
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(List<String> ids, bool fav) async {
    if (ids.isEmpty) return;
    await api.batchFavorite(ids, fav);
    final set = ids.toSet();
    assets = assets
        .map((a) => set.contains(a.id) ? a.copyWith(isFavorite: fav) : a)
        .toList();
    notifyListeners();
    showToast(fav ? '已收藏' : '已取消收藏');
    await refreshMeta();
  }

  Future<void> setArchived(List<String> ids, bool value) async {
    if (ids.isEmpty) return;
    await api.batchArchive(ids, value);
    selectedIds.clear();
    await Future.wait([loadAssets(), refreshMeta()]);
    showToast(value ? '已归档' : '已取消归档');
  }

  Future<void> setHidden(List<String> ids, bool value) async {
    if (ids.isEmpty) return;
    await api.batchHidden(ids, value);
    selectedIds.clear();
    await Future.wait([loadAssets(), refreshMeta()]);
    showToast(value ? '已隐藏' : '已取消隐藏');
  }

  Future<void> trashAssets(List<String> ids, bool trashed) async {
    if (ids.isEmpty) return;
    await api.batchTrash(ids, trashed);
    selectedIds.clear();
    if (lightboxAssetId != null && ids.contains(lightboxAssetId)) {
      lightboxAssetId = null;
    }
    await Future.wait([loadAssets(), refreshMeta()]);
    showToast(trashed ? '已移至删除' : '已恢复');
  }

  Future<void> deleteWithScope(List<String> ids, String scope) async {
    if (ids.isEmpty) return;
    await api.deleteAssets(ids, scope);
    selectedIds.clear();
    if (lightboxAssetId != null && ids.contains(lightboxAssetId)) {
      lightboxAssetId = null;
    }
    await Future.wait([loadAssets(), refreshMeta()]);
    showToast('已完成');
  }

  Future<void> emptyTrash() async {
    await api.emptyTrash();
    selectedIds.clear();
    await Future.wait([loadAssets(), refreshMeta()]);
    showToast('已清空');
  }

  Future<void> saveAssetEdit(String id, EditParams params) async {
    final ok = await api.updateEditParams(id, params);
    if (ok) {
      assets = assets
          .map((a) => a.id == id ? a.copyWith(editParams: params) : a)
          .toList();
      showToast('已保存');
      notifyListeners();
    }
  }

  Future<void> updateAssetDate(List<String> ids, String isoDate) async {
    await api.batchDate(ids, isoDate);
    final set = ids.toSet();
    assets = assets
        .map((a) => set.contains(a.id) ? a.copyWith(takenAt: isoDate) : a)
        .toList();
    notifyListeners();
    showToast('已更新日期');
  }

  Future<void> updateAssetLocation(
    List<String> ids, {
    double? lat,
    double? lng,
    String? name,
  }) async {
    await api.batchLocation(ids, latitude: lat, longitude: lng, locationName: name);
    final set = ids.toSet();
    assets = assets
        .map((a) => set.contains(a.id) ? a.copyWith(locationName: name) : a)
        .toList();
    notifyListeners();
    showToast('已更新地点');
  }

  Future<void> updateAssetDevice(List<String> ids, String? deviceTag) async {
    await api.batchDevice(ids, deviceTag);
    final set = ids.toSet();
    assets = assets
        .map((a) => set.contains(a.id) ? a.copyWith(deviceTag: deviceTag) : a)
        .toList();
    notifyListeners();
    showToast('已更新设备');
  }

  Future<void> createAlbum(String name) async {
    if (name.trim().isEmpty) return;
    await api.createAlbum(name.trim());
    await refreshMeta();
    showToast('已新建');
  }

  Future<void> deleteAlbum(String id) async {
    await api.deleteAlbum(id);
    if (activeAlbumId == id) {
      await navigate(LuminNav.library);
    }
    await refreshMeta();
    showToast('已删除');
  }

  Future<void> addToAlbum(String albumId, List<String> assetIds) async {
    await api.updateAlbumAssets(albumId, assetIds);
    await refreshMeta();
    showToast('已加入相簿');
  }

  Future<void> removeFromAlbum(String albumId, List<String> assetIds) async {
    if (assetIds.isEmpty) return;
    try {
      await api.updateAlbumAssets(albumId, assetIds, remove: true);
      selectedIds.clear();
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已移出相簿');
    } catch (_) {
      showToast('操作失败');
    }
  }

  Future<void> rotateAssets90(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final updatedMap = <String, EditParams>{};
      for (final id in ids) {
        var asset = assets.where((a) => a.id == id).firstOrNull;
        asset ??= await api.getAsset(id);
        if (asset == null) continue;
        final params = (asset.editParams ?? EditParams()).clone();
        params.rotateDeg = (params.rotateDeg + 90) % 360;
        final ok = await api.updateEditParams(id, params);
        if (ok) {
          updatedMap[id] = params;
        }
      }
      if (updatedMap.isNotEmpty) {
        assets = assets
            .map((a) => updatedMap.containsKey(a.id)
                ? a.copyWith(editParams: updatedMap[a.id])
                : a)
            .toList();
        notifyListeners();
        showToast('已旋转');
      } else {
        showToast('操作失败');
      }
    } catch (_) {
      showToast('操作失败');
    }
  }

  Future<void> createFriend(
    String name,
    String handle, {
    String? remark,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;
    try {
      await api.createFriend(
        trimmedName,
        handle.trim(),
        remark: remark?.trim().isEmpty == true ? null : remark?.trim(),
      );
      await loadFriends();
      showToast('已添加');
    } catch (_) {
      showToast('添加失败');
    }
  }

  Future<void> updateFriendRemark(String id, String? remark) async {
    try {
      final normalized =
          remark?.trim().isEmpty == true ? null : remark?.trim();
      await api.updateFriendRemark(id, normalized);
      await loadFriends();
      showToast('已更新备注');
    } catch (_) {
      showToast('更新失败');
    }
  }

  Future<void> deleteFriend(String id) async {
    try {
      await api.deleteFriend(id);
      await loadFriends();
      showToast('已移除');
    } catch (_) {
      showToast('移除失败');
    }
  }

  Future<void> createDevicePreset(String name, String deviceType) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    try {
      await api.createDevice(trimmed, deviceType);
      await refreshMeta();
      showToast('已添加');
    } catch (_) {
      showToast('添加失败');
    }
  }

  Future<void> deleteDevicePreset(String id) async {
    try {
      await api.deleteDevice(id);
      await refreshMeta();
      showToast('已移除');
    } catch (_) {
      showToast('移除失败');
    }
  }

  Future<void> cloudConnect() async {
    try {
      await api.cloudConnect();
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已连接');
    } catch (_) {
      await refreshMeta();
      showToast('连接失败');
    }
  }

  Future<void> cloudDisconnect() async {
    try {
      await api.cloudDisconnect();
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已断开');
    } catch (_) {
      await refreshMeta();
      showToast('断开失败');
    }
  }

  Future<void> cloudBackup(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await api.cloudBackup(ids);
      selectedIds.clear();
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已备份');
    } catch (_) {
      showToast('备份失败');
    }
  }

  Future<void> cloudUploadFree(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await api.cloudUploadFree(ids);
      selectedIds.clear();
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已释空');
    } catch (_) {
      showToast('操作失败');
    }
  }

  Future<void> cloudRecall(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      await api.cloudRecall(ids);
      selectedIds.clear();
      await Future.wait([refreshMeta(), loadAssets()]);
      showToast('已召回');
    } catch (_) {
      showToast('召回失败');
    }
  }

  Future<void> uploadFromPicker() async {
    final files = await NativeBridge.pickFiles();
    if (files.isEmpty) return;
    showToast('导入中');
    await api.uploadFiles(files);
    await Future.wait([loadAssets(), refreshMeta()]);
    showToast('已导入 ${files.length} 项');
  }

  Future<void> triggerScan() async {
    scanStatus = await api.triggerScan();
    notifyListeners();
    _startScanPolling();
  }

  void _startScanPolling() {
    _scanTimer?.cancel();
    _scanTimer = Timer.periodic(const Duration(seconds: 2), (t) async {
      try {
        scanStatus = await api.getScanStatus();
        notifyListeners();
        if (!scanStatus.running) {
          t.cancel();
          await Future.wait([refreshMeta(), if (isGridNav) loadAssets()]);
          showToast('同步完成');
        }
      } catch (_) {
        t.cancel();
      }
    });
  }

  Future<void> saveAppSettings(AppSettings updated) async {
    settings = await api.saveSettings(updated);
    notifyListeners();
    showToast('已保存');
  }

  Future<void> setTheme(String theme) async {
    settings.theme = theme;
    notifyListeners();
    await api.saveSettings(settings);
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _toastTimer?.cancel();
    api.dispose();
    super.dispose();
  }
}
