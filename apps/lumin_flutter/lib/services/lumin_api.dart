import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import '../models/lumin_models.dart';

class LuminApi {
  String baseUrl;
  final HttpClient _client;

  LuminApi({this.baseUrl = 'http://127.0.0.1:2290'})
      : _client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 5)
          ..maxConnectionsPerHost = 12
          ..idleTimeout = const Duration(seconds: 30);

  String thumbUrl(String id) => '$baseUrl/api/assets/$id/thumb';
  String originalUrl(String id) => '$baseUrl/api/assets/$id/original';

  void dispose() {
    _client.close(force: true);
  }

  Future<bool> health() async {
    try {
      final req = await _client
          .getUrl(Uri.parse('$baseUrl/api/health'))
          .timeout(const Duration(seconds: 2));
      final res = await req.close().timeout(const Duration(seconds: 2));
      await res.drain<void>();
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<(List<Asset>, int)> listAssets({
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
    int limit = 600,
    int offset = 0,
  }) async {
    final qp = <String, String>{
      'limit': '$limit',
      'offset': '$offset',
    };
    if (search != null && search.isNotEmpty) qp['search'] = search;
    if (mediaType != null && mediaType.isNotEmpty) qp['media_type'] = mediaType;
    if (smartCategory != null && smartCategory.isNotEmpty) {
      qp['smart_category'] = smartCategory;
    }
    if (deviceTag != null && deviceTag.isNotEmpty) qp['device_tag'] = deviceTag;
    if (cloudStatus != null && cloudStatus.isNotEmpty) {
      qp['cloud_status'] = cloudStatus;
    }
    if (favoriteOnly == true) qp['favorite_only'] = 'true';
    if (trashed == true) qp['trashed'] = 'true';
    if (archived == true) qp['archived'] = 'true';
    if (hidden == true) qp['hidden'] = 'true';
    if (hasGps == true) qp['has_gps'] = 'true';
    if (albumId != null && albumId.isNotEmpty) qp['album_id'] = albumId;
    if (folderPath != null && folderPath.isNotEmpty) {
      qp['folder_path'] = folderPath;
    }
    if (minSizeBytes != null && minSizeBytes > 0) {
      qp['min_size_bytes'] = '$minSizeBytes';
    }
    if (sortBy != null && sortBy.isNotEmpty) qp['sort_by'] = sortBy;

    final uri = Uri.parse('$baseUrl/api/assets').replace(queryParameters: qp);
    final data = await _getJsonMap(uri);
    final items = ((data['items'] as List?) ?? [])
        .map((e) => Asset.fromJson(e as Map<String, dynamic>))
        .toList();
    final total = (data['total'] as num?)?.toInt() ?? items.length;
    return (items, total);
  }

  Future<List<String>> listAllAssetIds(Map<String, String> query) async {
    final uri =
        Uri.parse('$baseUrl/api/assets/ids').replace(queryParameters: query);
    final data = await _getJsonMap(uri);
    return ((data['ids'] as List?) ?? []).map((e) => e.toString()).toList();
  }

  Future<Asset?> getAsset(String id) async {
    final uri = Uri.parse('$baseUrl/api/assets/$id');
    final req = await _client.getUrl(uri);
    final res = await req.close();
    final body = await _readBody(res);
    if (res.statusCode == HttpStatus.notFound) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $body', uri: uri);
    }
    return Asset.fromJson(jsonDecode(body) as Map<String, dynamic>);
  }

  Future<bool> updateEditParams(String id, EditParams params) async {
    final status = await _sendJson(
      'PUT',
      '$baseUrl/api/assets/$id/edit',
      params.toJson(),
    );
    return status >= 200 && status < 300;
  }

  Future<void> uploadFiles(List<String> filePaths) async {
    final existing = filePaths.where((p) => File(p).existsSync()).toList();
    if (existing.isEmpty) return;

    final rand = Random.secure();
    final boundary =
        '----LuminBoundary${List.generate(16, (_) => rand.nextInt(16).toRadixString(16)).join()}';
    final uri = Uri.parse('$baseUrl/api/assets/upload');
    final req = await _client.postUrl(uri);
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'multipart/form-data; boundary=$boundary',
    );

    final builder = BytesBuilder(copy: false);
    for (final p in existing) {
      final file = File(p);
      final name = p.split(Platform.pathSeparator).last.replaceAll('"', '_');
      final bytes = await file.readAsBytes();
      builder.add(utf8.encode('--$boundary\r\n'));
      builder.add(utf8.encode(
          'Content-Disposition: form-data; name="file"; filename="$name"\r\n'));
      builder.add(utf8.encode('Content-Type: application/octet-stream\r\n\r\n'));
      builder.add(bytes);
      builder.add(utf8.encode('\r\n'));
    }
    builder.add(utf8.encode('--$boundary--\r\n'));

    final payload = builder.takeBytes();
    req.contentLength = payload.length;
    req.add(payload);
    final res = await req.close();
    final resBody = await _readBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $resBody', uri: uri);
    }
  }

  Future<void> batchFavorite(List<String> ids, bool isFavorite) => _post(
        '/api/assets/batch/favorite',
        {'ids': ids, 'is_favorite': isFavorite},
      );

  Future<void> batchTrash(List<String> ids, bool isTrashed) => _post(
        '/api/assets/batch/trash',
        {'ids': ids, 'is_trashed': isTrashed},
      );

  Future<void> batchArchive(List<String> ids, bool value) => _post(
        '/api/assets/batch/archive',
        {'ids': ids, 'value': value},
      );

  Future<void> batchHidden(List<String> ids, bool value) => _post(
        '/api/assets/batch/hidden',
        {'ids': ids, 'value': value},
      );

  Future<void> batchDevice(List<String> ids, String? deviceTag) => _post(
        '/api/assets/batch/device',
        {'ids': ids, 'device_tag': deviceTag},
      );

  Future<void> batchDate(List<String> ids, String takenAt) => _post(
        '/api/assets/batch/date',
        {'ids': ids, 'taken_at': takenAt},
      );

  Future<void> batchLocation(
    List<String> ids, {
    double? latitude,
    double? longitude,
    String? locationName,
  }) =>
      _post('/api/assets/batch/location', {
        'ids': ids,
        'latitude': latitude,
        'longitude': longitude,
        'location_name': locationName,
      });

  Future<void> deleteAssets(List<String> ids, String scope) => _post(
        '/api/assets/delete',
        {'ids': ids, 'scope': scope},
      );

  Future<void> emptyTrash() => _post('/api/assets/empty-trash', {});

  Future<List<Album>> listAlbums() async {
    final list = await _getJsonList(Uri.parse('$baseUrl/api/albums'));
    return list.map((e) => Album.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Album> createAlbum(String name, {String description = ''}) async {
    final data = await _postJsonMap(
      '/api/albums',
      {'name': name, 'description': description},
    );
    return Album.fromJson(data);
  }

  Future<void> deleteAlbum(String id) => _delete('/api/albums/$id');

  Future<void> updateAlbumAssets(
    String albumId,
    List<String> assetIds, {
    bool remove = false,
  }) =>
      _post('/api/albums/$albumId/assets', {
        'asset_ids': assetIds,
        'remove': remove,
      });

  Future<List<FolderSummary>> listFolders() async {
    final list = await _getJsonList(Uri.parse('$baseUrl/api/folders'));
    return list
        .map((e) => FolderSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DevicePreset>> listDevices() async {
    final list = await _getJsonList(Uri.parse('$baseUrl/api/devices'));
    return list
        .map((e) => DevicePreset.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DevicePreset> createDevice(String name, String deviceType) async {
    final data = await _postJsonMap(
      '/api/devices',
      {'name': name, 'device_type': deviceType},
    );
    return DevicePreset.fromJson(data);
  }

  Future<void> deleteDevice(String id) => _delete('/api/devices/$id');

  Future<List<DuplicateGroup>> listDuplicates() async {
    final list = await _getJsonList(Uri.parse('$baseUrl/api/duplicates'));
    return list
        .map((e) => DuplicateGroup.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MemoryCollection>> listMemories() async {
    final list = await _getJsonList(Uri.parse('$baseUrl/api/memories'));
    return list
        .map((e) => MemoryCollection.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Friend>> listFriends() async {
    final list = await _getJsonList(Uri.parse('$baseUrl/api/friends'));
    return list.map((e) => Friend.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Friend> createFriend(String name, String handle,
      {String? remark}) async {
    final data = await _postJsonMap(
      '/api/friends',
      {'name': name, 'handle': handle, 'remark': remark},
    );
    return Friend.fromJson(data);
  }

  Future<void> updateFriendRemark(String id, String? remark) =>
      _sendJsonChecked('PUT', '$baseUrl/api/friends/$id', {'remark': remark});

  Future<void> deleteFriend(String id) => _delete('/api/friends/$id');

  Future<AppSettings> getSettings() async {
    final data = await _getJsonMap(Uri.parse('$baseUrl/api/settings'));
    return AppSettings.fromJson(data);
  }

  Future<AppSettings> saveSettings(AppSettings settings) async {
    final data = await _requestJsonMap(
      'PUT',
      '$baseUrl/api/settings',
      settings.toJson(),
    );
    return AppSettings.fromJson(data);
  }

  Future<StorageStats> getStats() async {
    final data = await _getJsonMap(Uri.parse('$baseUrl/api/stats'));
    return StorageStats.fromJson(data);
  }

  Future<ScanStatus> triggerScan() async {
    final data = await _postJsonMap('/api/scan', {});
    return ScanStatus.fromJson(data);
  }

  Future<ScanStatus> getScanStatus() async {
    final data = await _getJsonMap(Uri.parse('$baseUrl/api/scan/status'));
    return ScanStatus.fromJson(data);
  }

  Future<CloudStatus> getCloudStatus() async {
    final data = await _getJsonMap(Uri.parse('$baseUrl/api/cloud/status'));
    return CloudStatus.fromJson(data);
  }

  Future<void> cloudConnect() => _post('/api/cloud/connect', {});
  Future<void> cloudDisconnect() => _post('/api/cloud/disconnect', {});
  Future<void> cloudBackup(List<String> ids) =>
      _post('/api/cloud/backup', {'ids': ids});
  Future<void> cloudUploadFree(List<String> ids) =>
      _post('/api/cloud/upload-free', {'ids': ids});
  Future<void> cloudRecall(List<String> ids) =>
      _post('/api/cloud/recall', {'ids': ids});

  Future<String> _readBody(HttpClientResponse res) async {
    final bytes = await res.fold<List<int>>(
      <int>[],
      (acc, chunk) => acc..addAll(chunk),
    );
    return utf8.decode(bytes);
  }

  Future<Map<String, dynamic>> _getJsonMap(Uri uri) async {
    final req = await _client.getUrl(uri);
    final res = await req.close();
    final body = await _readBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $body', uri: uri);
    }
    return jsonDecode(body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> _getJsonList(Uri uri) async {
    final req = await _client.getUrl(uri);
    final res = await req.close();
    final body = await _readBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $body', uri: uri);
    }
    return jsonDecode(body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> _postJsonMap(
    String path,
    Map<String, dynamic> body,
  ) =>
      _requestJsonMap('POST', '$baseUrl$path', body);

  Future<Map<String, dynamic>> _requestJsonMap(
    String method,
    String url,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse(url);
    final req = await _client.openUrl(method, uri);
    final bytes = utf8.encode(jsonEncode(body));
    req.headers.contentType = ContentType.json;
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    final resBody = await _readBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $resBody', uri: uri);
    }
    return jsonDecode(resBody) as Map<String, dynamic>;
  }

  Future<int> _sendJson(
    String method,
    String url,
    Map<String, dynamic> body,
  ) async {
    final req = await _client.openUrl(method, Uri.parse(url));
    final bytes = utf8.encode(jsonEncode(body));
    req.headers.contentType = ContentType.json;
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    await res.drain<void>();
    return res.statusCode;
  }

  Future<void> _sendJsonChecked(
    String method,
    String url,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse(url);
    final req = await _client.openUrl(method, uri);
    final bytes = utf8.encode(jsonEncode(body));
    req.headers.contentType = ContentType.json;
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    final resBody = await _readBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $resBody', uri: uri);
    }
  }

  Future<void> _delete(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    final req = await _client.deleteUrl(uri);
    final res = await req.close();
    final body = await _readBody(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $body', uri: uri);
    }
  }

  Future<void> _post(String path, Map<String, dynamic> body) =>
      _sendJsonChecked('POST', '$baseUrl$path', body);
}
