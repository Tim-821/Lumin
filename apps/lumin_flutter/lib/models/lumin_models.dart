class EditParams {
  double brightness;
  double exposure;
  double contrast;
  double highlights;
  double shadows;
  double saturation;
  double warmth;
  double sharpness;
  String filter;
  int rotateDeg;
  bool flipH;
  bool flipV;
  String cropAspect;
  double tiltDeg;
  double vignette;
  double grain;
  double fade;
  String? markup;

  EditParams({
    this.brightness = 0,
    this.exposure = 0,
    this.contrast = 0,
    this.highlights = 0,
    this.shadows = 0,
    this.saturation = 0,
    this.warmth = 0,
    this.sharpness = 0,
    this.filter = 'original',
    this.rotateDeg = 0,
    this.flipH = false,
    this.flipV = false,
    this.cropAspect = 'free',
    this.tiltDeg = 0,
    this.vignette = 0,
    this.grain = 0,
    this.fade = 0,
    this.markup,
  });

  factory EditParams.fromJson(Map<String, dynamic> j) => EditParams(
        brightness: (j['brightness'] as num?)?.toDouble() ?? 0,
        exposure: (j['exposure'] as num?)?.toDouble() ?? 0,
        contrast: (j['contrast'] as num?)?.toDouble() ?? 0,
        highlights: (j['highlights'] as num?)?.toDouble() ?? 0,
        shadows: (j['shadows'] as num?)?.toDouble() ?? 0,
        saturation: (j['saturation'] as num?)?.toDouble() ?? 0,
        warmth: (j['warmth'] as num?)?.toDouble() ?? 0,
        sharpness: (j['sharpness'] as num?)?.toDouble() ?? 0,
        filter: j['filter'] as String? ?? 'original',
        rotateDeg: (j['rotate_deg'] as num?)?.toInt() ?? 0,
        flipH: j['flip_h'] as bool? ?? false,
        flipV: j['flip_v'] as bool? ?? false,
        cropAspect: j['crop_aspect'] as String? ?? 'free',
        tiltDeg: (j['tilt_deg'] as num?)?.toDouble() ?? 0,
        vignette: (j['vignette'] as num?)?.toDouble() ?? 0,
        grain: (j['grain'] as num?)?.toDouble() ?? 0,
        fade: (j['fade'] as num?)?.toDouble() ?? 0,
        markup: j['markup'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'brightness': brightness,
        'exposure': exposure,
        'contrast': contrast,
        'highlights': highlights,
        'shadows': shadows,
        'saturation': saturation,
        'warmth': warmth,
        'sharpness': sharpness,
        'filter': filter,
        'rotate_deg': rotateDeg,
        'flip_h': flipH,
        'flip_v': flipV,
        'crop_aspect': cropAspect,
        'tilt_deg': tiltDeg,
        'vignette': vignette,
        'grain': grain,
        'fade': fade,
        'markup': markup,
      };

  EditParams clone() => EditParams.fromJson(toJson());
}

class Asset {
  final String id;
  final String filePath;
  final String fileName;
  final String sha256;
  final String mediaType;
  final String mimeType;
  final int fileSize;
  final int width;
  final int height;
  final int? durationMs;
  final String takenAt;
  final String createdAt;
  final String? cameraMake;
  final String? cameraModel;
  final String? deviceTag;
  final String? lensModel;
  final String? iso;
  final String? aperture;
  final String? shutterSpeed;
  final String? focalLength;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final bool isFavorite;
  final bool isTrashed;
  final bool isArchived;
  final bool isHidden;
  final String? smartCategory;
  final String cloudStatus;
  final String? cloudPath;
  final EditParams? editParams;

  const Asset({
    required this.id,
    required this.filePath,
    required this.fileName,
    required this.sha256,
    required this.mediaType,
    required this.mimeType,
    required this.fileSize,
    required this.width,
    required this.height,
    this.durationMs,
    required this.takenAt,
    required this.createdAt,
    this.cameraMake,
    this.cameraModel,
    this.deviceTag,
    this.lensModel,
    this.iso,
    this.aperture,
    this.shutterSpeed,
    this.focalLength,
    this.latitude,
    this.longitude,
    this.locationName,
    this.isFavorite = false,
    this.isTrashed = false,
    this.isArchived = false,
    this.isHidden = false,
    this.smartCategory,
    this.cloudStatus = 'local_only',
    this.cloudPath,
    this.editParams,
  });

  factory Asset.fromJson(Map<String, dynamic> j) => Asset(
        id: j['id'] as String? ?? '',
        filePath: j['file_path'] as String? ?? '',
        fileName: j['file_name'] as String? ?? '',
        sha256: j['sha256'] as String? ?? '',
        mediaType: j['media_type'] as String? ?? 'photo',
        mimeType: j['mime_type'] as String? ?? 'image/jpeg',
        fileSize: (j['file_size'] as num?)?.toInt() ?? 0,
        width: (j['width'] as num?)?.toInt() ?? 0,
        height: (j['height'] as num?)?.toInt() ?? 0,
        durationMs: (j['duration_ms'] as num?)?.toInt(),
        takenAt: j['taken_at'] as String? ?? '',
        createdAt: j['created_at'] as String? ?? '',
        cameraMake: j['camera_make'] as String?,
        cameraModel: j['camera_model'] as String?,
        deviceTag: j['device_tag'] as String?,
        lensModel: j['lens_model'] as String?,
        iso: j['iso'] as String?,
        aperture: j['aperture'] as String?,
        shutterSpeed: j['shutter_speed'] as String?,
        focalLength: j['focal_length'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        locationName: j['location_name'] as String?,
        isFavorite: j['is_favorite'] as bool? ?? false,
        isTrashed: j['is_trashed'] as bool? ?? false,
        isArchived: j['is_archived'] as bool? ?? false,
        isHidden: j['is_hidden'] as bool? ?? false,
        smartCategory: j['smart_category'] as String?,
        cloudStatus: j['cloud_status'] as String? ?? 'local_only',
        cloudPath: j['cloud_path'] as String?,
        editParams: j['edit_params'] != null
            ? EditParams.fromJson(j['edit_params'] as Map<String, dynamic>)
            : null,
      );

  bool get isVideo => mediaType == 'video';
  bool get isLivePhoto => mediaType == 'live_photo';
  double get aspectRatio => (width > 0 && height > 0) ? width / height : 1.0;

  Asset copyWith({
    bool? isFavorite,
    bool? isTrashed,
    bool? isArchived,
    bool? isHidden,
    String? deviceTag,
    String? locationName,
    String? takenAt,
    EditParams? editParams,
    String? cloudStatus,
  }) =>
      Asset(
        id: id,
        filePath: filePath,
        fileName: fileName,
        sha256: sha256,
        mediaType: mediaType,
        mimeType: mimeType,
        fileSize: fileSize,
        width: width,
        height: height,
        durationMs: durationMs,
        takenAt: takenAt ?? this.takenAt,
        createdAt: createdAt,
        cameraMake: cameraMake,
        cameraModel: cameraModel,
        deviceTag: deviceTag ?? this.deviceTag,
        lensModel: lensModel,
        iso: iso,
        aperture: aperture,
        shutterSpeed: shutterSpeed,
        focalLength: focalLength,
        latitude: latitude,
        longitude: longitude,
        locationName: locationName ?? this.locationName,
        isFavorite: isFavorite ?? this.isFavorite,
        isTrashed: isTrashed ?? this.isTrashed,
        isArchived: isArchived ?? this.isArchived,
        isHidden: isHidden ?? this.isHidden,
        smartCategory: smartCategory,
        cloudStatus: cloudStatus ?? this.cloudStatus,
        cloudPath: cloudPath,
        editParams: editParams ?? this.editParams,
      );
}

class Album {
  final String id;
  final String name;
  final String description;
  final String? coverAssetId;
  final int assetCount;
  final String createdAt;
  final String updatedAt;

  const Album({
    required this.id,
    required this.name,
    required this.description,
    this.coverAssetId,
    required this.assetCount,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Album.fromJson(Map<String, dynamic> j) => Album(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        description: j['description'] as String? ?? '',
        coverAssetId: j['cover_asset_id'] as String?,
        assetCount: (j['asset_count'] as num?)?.toInt() ?? 0,
        createdAt: j['created_at'] as String? ?? '',
        updatedAt: j['updated_at'] as String? ?? '',
      );
}

class FolderSummary {
  final String path;
  final String name;
  final int count;
  final String? coverAssetId;

  const FolderSummary({
    required this.path,
    required this.name,
    required this.count,
    this.coverAssetId,
  });

  factory FolderSummary.fromJson(Map<String, dynamic> j) => FolderSummary(
        path: j['path'] as String? ?? '',
        name: j['name'] as String? ?? '',
        count: (j['count'] as num?)?.toInt() ?? 0,
        coverAssetId: j['cover_asset_id'] as String?,
      );
}

class DevicePreset {
  final String id;
  final String name;
  final String deviceType;

  const DevicePreset({
    required this.id,
    required this.name,
    required this.deviceType,
  });

  factory DevicePreset.fromJson(Map<String, dynamic> j) => DevicePreset(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        deviceType: j['device_type'] as String? ?? 'phone',
      );
}

class DuplicateGroup {
  final String key;
  final int sizeBytes;
  final int count;
  final List<Asset> assets;

  const DuplicateGroup({
    required this.key,
    required this.sizeBytes,
    required this.count,
    required this.assets,
  });

  factory DuplicateGroup.fromJson(Map<String, dynamic> j) => DuplicateGroup(
        key: j['key'] as String? ?? '',
        sizeBytes: (j['size_bytes'] as num?)?.toInt() ?? 0,
        count: (j['count'] as num?)?.toInt() ?? 0,
        assets: ((j['assets'] as List?) ?? [])
            .map((e) => Asset.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MemoryCollection {
  final String id;
  final String title;
  final String subtitle;
  final String coverId;
  final List<String> assetIds;
  final int count;

  const MemoryCollection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.coverId,
    required this.assetIds,
    required this.count,
  });

  factory MemoryCollection.fromJson(Map<String, dynamic> j) => MemoryCollection(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        subtitle: j['subtitle'] as String? ?? '',
        coverId: j['cover_id'] as String? ?? '',
        assetIds: ((j['asset_ids'] as List?) ?? []).map((e) => e.toString()).toList(),
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class Friend {
  final String id;
  final String name;
  final String? remark;
  final String handle;
  final String avatarColor;

  const Friend({
    required this.id,
    required this.name,
    this.remark,
    required this.handle,
    required this.avatarColor,
  });

  factory Friend.fromJson(Map<String, dynamic> j) => Friend(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        remark: j['remark'] as String?,
        handle: j['handle'] as String? ?? '',
        avatarColor: j['avatar_color'] as String? ?? '#0A84FF',
      );
}

class AppSettings {
  String language;
  String theme;
  List<String> scanFolders;
  String mapProvider;
  String defaultDeleteScope;
  bool autoBackup;
  String cloudRemote;
  String cloudFolder;
  String deviceName;
  String accountName;
  String? hiddenPin;

  AppSettings({
    this.language = 'zh-CN',
    this.theme = 'auto',
    this.scanFolders = const [],
    this.mapProvider = 'vector',
    this.defaultDeleteScope = 'local_only',
    this.autoBackup = false,
    this.cloudRemote = 'gdrive',
    this.cloudFolder = 'Lumin',
    this.deviceName = '本机电脑',
    this.accountName = '本地访客',
    this.hiddenPin,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        language: j['language'] as String? ?? 'zh-CN',
        theme: j['theme'] as String? ?? 'auto',
        scanFolders: ((j['scan_folders'] as List?) ?? []).map((e) => e.toString()).toList(),
        mapProvider: j['map_provider'] as String? ?? 'vector',
        defaultDeleteScope: j['default_delete_scope'] as String? ?? 'local_only',
        autoBackup: j['auto_backup'] as bool? ?? false,
        cloudRemote: j['cloud_remote'] as String? ?? 'gdrive',
        cloudFolder: j['cloud_folder'] as String? ?? 'Lumin',
        deviceName: j['device_name'] as String? ?? '本机电脑',
        accountName: j['account_name'] as String? ?? '本地访客',
        hiddenPin: j['hidden_pin'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'language': language,
        'theme': theme,
        'scan_folders': scanFolders,
        'map_provider': mapProvider,
        'default_delete_scope': defaultDeleteScope,
        'auto_backup': autoBackup,
        'cloud_remote': cloudRemote,
        'cloud_folder': cloudFolder,
        'device_name': deviceName,
        'account_name': accountName,
        'hidden_pin': hiddenPin,
      };
}

class StorageStats {
  final int localTotalBytes;
  final int localAssetCount;
  final int localOnlyCount;
  final int syncedCount;
  final int cloudOnlyCount;
  final int trashedCount;
  final int favoriteCount;
  final int archivedCount;
  final int hiddenCount;
  final int videoCount;
  final int duplicateCount;

  const StorageStats({
    this.localTotalBytes = 0,
    this.localAssetCount = 0,
    this.localOnlyCount = 0,
    this.syncedCount = 0,
    this.cloudOnlyCount = 0,
    this.trashedCount = 0,
    this.favoriteCount = 0,
    this.archivedCount = 0,
    this.hiddenCount = 0,
    this.videoCount = 0,
    this.duplicateCount = 0,
  });

  factory StorageStats.fromJson(Map<String, dynamic> j) => StorageStats(
        localTotalBytes: (j['local_total_bytes'] as num?)?.toInt() ?? 0,
        localAssetCount: (j['local_asset_count'] as num?)?.toInt() ?? 0,
        localOnlyCount: (j['local_only_count'] as num?)?.toInt() ?? 0,
        syncedCount: (j['synced_count'] as num?)?.toInt() ?? 0,
        cloudOnlyCount: (j['cloud_only_count'] as num?)?.toInt() ?? 0,
        trashedCount: (j['trashed_count'] as num?)?.toInt() ?? 0,
        favoriteCount: (j['favorite_count'] as num?)?.toInt() ?? 0,
        archivedCount: (j['archived_count'] as num?)?.toInt() ?? 0,
        hiddenCount: (j['hidden_count'] as num?)?.toInt() ?? 0,
        videoCount: (j['video_count'] as num?)?.toInt() ?? 0,
        duplicateCount: (j['duplicate_count'] as num?)?.toInt() ?? 0,
      );
}

class CloudStatus {
  final bool installed;
  final bool connected;
  final String provider;
  final String remote;
  final int usedBytes;
  final int totalBytes;
  final int freeBytes;
  final int syncedCount;
  final int cloudOnlyCount;
  final int localOnlyCount;
  final int localTotalBytes;
  final int localAssetCount;
  final String? message;

  const CloudStatus({
    this.installed = false,
    this.connected = false,
    this.provider = 'gdrive',
    this.remote = 'gdrive',
    this.usedBytes = 0,
    this.totalBytes = 0,
    this.freeBytes = 0,
    this.syncedCount = 0,
    this.cloudOnlyCount = 0,
    this.localOnlyCount = 0,
    this.localTotalBytes = 0,
    this.localAssetCount = 0,
    this.message,
  });

  factory CloudStatus.fromJson(Map<String, dynamic> j) => CloudStatus(
        installed: j['installed'] as bool? ?? false,
        connected: j['connected'] as bool? ?? false,
        provider: j['provider'] as String? ?? 'gdrive',
        remote: j['remote'] as String? ?? 'gdrive',
        usedBytes: (j['used_bytes'] as num?)?.toInt() ?? 0,
        totalBytes: (j['total_bytes'] as num?)?.toInt() ?? 0,
        freeBytes: (j['free_bytes'] as num?)?.toInt() ?? 0,
        syncedCount: (j['synced_count'] as num?)?.toInt() ?? 0,
        cloudOnlyCount: (j['cloud_only_count'] as num?)?.toInt() ?? 0,
        localOnlyCount: (j['local_only_count'] as num?)?.toInt() ?? 0,
        localTotalBytes: (j['local_total_bytes'] as num?)?.toInt() ?? 0,
        localAssetCount: (j['local_asset_count'] as num?)?.toInt() ?? 0,
        message: j['message'] as String?,
      );
}

class ScanStatus {
  final bool running;
  final int scanned;
  final int added;
  final int skipped;
  final int errors;
  final String? lastFinishedAt;
  final String? message;

  const ScanStatus({
    this.running = false,
    this.scanned = 0,
    this.added = 0,
    this.skipped = 0,
    this.errors = 0,
    this.lastFinishedAt,
    this.message,
  });

  factory ScanStatus.fromJson(Map<String, dynamic> j) => ScanStatus(
        running: j['running'] as bool? ?? false,
        scanned: (j['scanned'] as num?)?.toInt() ?? 0,
        added: (j['added'] as num?)?.toInt() ?? 0,
        skipped: (j['skipped'] as num?)?.toInt() ?? 0,
        errors: (j['errors'] as num?)?.toInt() ?? 0,
        lastFinishedAt: j['last_finished_at'] as String?,
        message: j['message'] as String?,
      );
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var idx = 0;
  while (value >= 1024 && idx < units.length - 1) {
    value /= 1024;
    idx++;
  }
  return '${value.toStringAsFixed(idx == 0 ? 0 : 1)} ${units[idx]}';
}

String formatDuration(int? ms) {
  if (ms == null || ms <= 0) return '0:00';
  final secs = ms ~/ 1000;
  final m = secs ~/ 60;
  final s = secs % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatDateLabel(String iso) {
  if (iso.length < 10) return iso;
  final y = iso.substring(0, 4);
  final m = int.tryParse(iso.substring(5, 7)) ?? 1;
  final d = int.tryParse(iso.substring(8, 10)) ?? 1;
  return '$y年$m月$d日';
}
