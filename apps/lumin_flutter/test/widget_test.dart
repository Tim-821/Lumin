import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:lumin_flutter/models/lumin_models.dart';
import 'package:lumin_flutter/state/app_state.dart';
import 'package:lumin_flutter/theme/lumin_theme.dart';
import 'package:lumin_flutter/widgets/glass_widgets.dart';

Widget _wrapWithTheme(
  Widget child, {
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
    theme: buildLuminTheme(Brightness.light),
    darkTheme: buildLuminTheme(Brightness.dark),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    themeAnimationDuration: Duration.zero,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('EditParams serialization & clone', () {
    test('defaults and empty JSON fallback', () {
      final def = EditParams();
      final fromEmpty = EditParams.fromJson(const {});
      for (final p in [def, fromEmpty]) {
        expect(p.brightness, 0);
        expect(p.exposure, 0);
        expect(p.contrast, 0);
        expect(p.highlights, 0);
        expect(p.shadows, 0);
        expect(p.saturation, 0);
        expect(p.warmth, 0);
        expect(p.sharpness, 0);
        expect(p.filter, 'original');
        expect(p.rotateDeg, 0);
        expect(p.flipH, isFalse);
        expect(p.flipV, isFalse);
        expect(p.cropAspect, 'free');
        expect(p.tiltDeg, 0);
        expect(p.vignette, 0);
        expect(p.grain, 0);
        expect(p.fade, 0);
        expect(p.markup, isNull);
      }
    });

    test('round-trips all v0.3.0 fields and clones independently', () {
      final json = <String, dynamic>{
        'brightness': 12.5,
        'exposure': -0.5,
        'contrast': 18,
        'highlights': -22,
        'shadows': 15,
        'saturation': 8,
        'warmth': -10,
        'sharpness': 25,
        'filter': 'film',
        'rotate_deg': 90,
        'flip_h': true,
        'flip_v': false,
        'crop_aspect': '3:2',
        'tilt_deg': -2.75,
        'vignette': 34.5,
        'grain': 19.0,
        'fade': 24.0,
        'markup': '[{"tool":"pen","points":[[0.1,0.2],[0.3,0.4]]}]',
      };

      final parsed = EditParams.fromJson(json);
      expect(parsed.tiltDeg, -2.75);
      expect(parsed.vignette, 34.5);
      expect(parsed.grain, 19.0);
      expect(parsed.fade, 24.0);
      expect(parsed.markup, json['markup']);
      expect(parsed.rotateDeg, 90);
      expect(parsed.filter, 'film');
      expect(parsed.flipH, isTrue);
      expect(parsed.cropAspect, '3:2');

      final serialized = parsed.toJson();
      expect(serialized['tilt_deg'], -2.75);
      expect(serialized['vignette'], 34.5);
      expect(serialized['grain'], 19.0);
      expect(serialized['fade'], 24.0);
      expect(serialized['markup'], json['markup']);
      expect(serialized['rotate_deg'], 90);
      expect(serialized['filter'], 'film');

      final copy = parsed.clone();
      copy.tiltDeg = 4.5;
      copy.vignette = 80;
      copy.grain = 55;
      copy.fade = 60;
      copy.markup = null;
      copy.rotateDeg = 270;
      copy.filter = 'bw';

      expect(parsed.tiltDeg, -2.75);
      expect(parsed.vignette, 34.5);
      expect(parsed.grain, 19.0);
      expect(parsed.fade, 24.0);
      expect(parsed.markup, json['markup']);
      expect(parsed.rotateDeg, 90);
      expect(parsed.filter, 'film');
    });
  });

  group('Models JSON parsing & formatting helpers', () {
    test('Asset parses fields, edit_params, media getters and copyWith', () {
      final asset = Asset.fromJson({
        'id': 'a-1',
        'file_path': '/photos/IMG_0001.MOV',
        'file_name': 'IMG_0001.MOV',
        'sha256': 'deadbeef',
        'media_type': 'live_photo',
        'mime_type': 'image/heic',
        'file_size': 4096000,
        'width': 3000,
        'height': 4000,
        'duration_ms': 2500,
        'taken_at': '2026-03-09T10:20:30Z',
        'created_at': '2026-03-09T10:20:31Z',
        'camera_make': 'Apple',
        'camera_model': 'iPhone 16 Pro',
        'device_tag': '主力手机',
        'latitude': 31.2304,
        'longitude': 121.4737,
        'location_name': '上海',
        'is_favorite': true,
        'smart_category': 'portrait',
        'cloud_status': 'synced',
        'edit_params': {
          'filter': 'vivid',
          'tilt_deg': 1.5,
          'vignette': 10,
        },
      });

      expect(asset.id, 'a-1');
      expect(asset.isLivePhoto, isTrue);
      expect(asset.isVideo, isFalse);
      expect(asset.aspectRatio, closeTo(0.75, 1e-6));
      expect(asset.isFavorite, isTrue);
      expect(asset.cloudStatus, 'synced');
      expect(asset.editParams?.filter, 'vivid');
      expect(asset.editParams?.tiltDeg, 1.5);
      expect(asset.editParams?.vignette, 10);

      final zeroDim = Asset.fromJson({'id': 'a-2', 'media_type': 'video'});
      expect(zeroDim.isVideo, isTrue);
      expect(zeroDim.aspectRatio, 1.0);
      expect(zeroDim.cloudStatus, 'local_only');

      final updated = asset.copyWith(isFavorite: false, deviceTag: '备用机');
      expect(updated.isFavorite, isFalse);
      expect(updated.deviceTag, '备用机');
      expect(updated.id, asset.id);
    });

    test('Album, MemoryCollection, Friend, DuplicateGroup, CloudStatus, StorageStats parse JSON', () {
      final album = Album.fromJson({
        'id': 'alb-1',
        'name': '旅行',
        'description': '春季出游',
        'cover_asset_id': 'a-1',
        'asset_count': 42,
        'created_at': '2026-01-01',
        'updated_at': '2026-01-02',
      });
      expect(album.id, 'alb-1');
      expect(album.name, '旅行');
      expect(album.coverAssetId, 'a-1');
      expect(album.assetCount, 42);

      final memory = MemoryCollection.fromJson({
        'id': 'mem-1',
        'title': '去年今日',
        'subtitle': '2025年3月',
        'cover_id': 'a-9',
        'asset_ids': ['a-9', 'a-10'],
        'count': 2,
      });
      expect(memory.id, 'mem-1');
      expect(memory.assetIds, ['a-9', 'a-10']);
      expect(memory.count, 2);

      final friend = Friend.fromJson({
        'id': 'f-1',
        'name': '张三',
        'remark': '老张',
        'handle': '@zhangsan',
        'avatar_color': '#FF9500',
      });
      expect(friend.name, '张三');
      expect(friend.remark, '老张');
      expect(friend.handle, '@zhangsan');
      expect(friend.avatarColor, '#FF9500');

      final dup = DuplicateGroup.fromJson({
        'key': 'sha-xyz',
        'size_bytes': 2048000,
        'count': 2,
        'assets': [
          {'id': 'd-1', 'file_name': 'IMG_1.JPG'},
          {'id': 'd-2', 'file_name': 'IMG_1 (1).JPG'},
        ],
      });
      expect(dup.key, 'sha-xyz');
      expect(dup.sizeBytes, 2048000);
      expect(dup.count, 2);
      expect(dup.assets.map((e) => e.id).toList(), ['d-1', 'd-2']);

      final cloud = CloudStatus.fromJson({
        'installed': true,
        'connected': true,
        'provider': 'gdrive',
        'remote': 'my_drive',
        'used_bytes': 500,
        'total_bytes': 1000,
        'free_bytes': 500,
        'synced_count': 120,
        'cloud_only_count': 30,
        'local_only_count': 50,
        'local_total_bytes': 8000,
        'local_asset_count': 170,
        'message': 'ok',
      });
      expect(cloud.installed, isTrue);
      expect(cloud.connected, isTrue);
      expect(cloud.remote, 'my_drive');
      expect(cloud.syncedCount, 120);
      expect(cloud.cloudOnlyCount, 30);

      final stats = StorageStats.fromJson({
        'local_total_bytes': 987654321,
        'local_asset_count': 6496,
        'local_only_count': 6000,
        'synced_count': 496,
        'cloud_only_count': 12,
        'trashed_count': 4,
        'favorite_count': 88,
        'archived_count': 15,
        'hidden_count': 3,
        'video_count': 210,
        'duplicate_count': 9,
      });
      expect(stats.localTotalBytes, 987654321);
      expect(stats.localAssetCount, 6496);
      expect(stats.favoriteCount, 88);
      expect(stats.duplicateCount, 9);
    });

    test('formatBytes, formatDuration, formatDateLabel', () {
      const byteCases = <(int, String)>[
        (-10, '0 B'),
        (0, '0 B'),
        (512, '512 B'),
        (1024, '1.0 KB'),
        (1536, '1.5 KB'),
        (5 * 1024 * 1024, '5.0 MB'),
        (2 * 1024 * 1024 * 1024, '2.0 GB'),
        (1024 * 1024 * 1024 * 1024, '1.0 TB'),
      ];
      for (final (bytes, expected) in byteCases) {
        expect(formatBytes(bytes), expected, reason: 'formatBytes($bytes)');
      }

      const durationCases = <(int?, String)>[
        (null, '0:00'),
        (0, '0:00'),
        (5000, '0:05'),
        (65000, '1:05'),
        (600000, '10:00'),
      ];
      for (final (ms, expected) in durationCases) {
        expect(formatDuration(ms), expected, reason: 'formatDuration($ms)');
      }

      const dateCases = <(String, String)>[
        ('2026-03-09T12:00:00Z', '2026年3月9日'),
        ('2025-12-25', '2025年12月25日'),
        ('2026', '2026'),
      ];
      for (final (iso, expected) in dateCases) {
        expect(formatDateLabel(iso), expected, reason: 'formatDateLabel($iso)');
      }
    });
  });

  group('AppState query mapping, filters, grid nav & live prefs', () {
    late HttpServer mockServer;
    late AppState state;

    setUp(() async {
      mockServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      mockServer.listen((req) async {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({'items': const [], 'total': 0}));
        await req.response.close();
      });
      state = AppState();
      state.api.baseUrl = 'http://127.0.0.1:${mockServer.port}';
    });

    tearDown(() async {
      state.dispose();
      await mockServer.close(force: true);
    });

    test('currentQueryMap maps nav views accurately', () {
      state.currentNav = LuminNav.typeScreenshot;
      expect(state.currentQueryMap()['smart_category'], 'screenshots');

      state.currentNav = LuminNav.toolLarge;
      final largeQuery = state.currentQueryMap();
      expect(largeQuery['sort_by'], 'size_desc');
      expect(largeQuery['min_size_bytes'], '${5 * 1024 * 1024}');

      final navChecks = <(LuminNav, String, String)>[
        (LuminNav.favorites, 'favorite_only', 'true'),
        (LuminNav.toolTrash, 'trashed', 'true'),
        (LuminNav.toolArchive, 'archived', 'true'),
        (LuminNav.toolHidden, 'hidden', 'true'),
        (LuminNav.typeVideo, 'media_type', 'video'),
        (LuminNav.typeLive, 'media_type', 'live_photo'),
        (LuminNav.typeBurst, 'smart_category', 'burst'),
        (LuminNav.typeRaw, 'smart_category', 'raw'),
        (LuminNav.typePortrait, 'smart_category', 'portrait'),
        (LuminNav.places, 'has_gps', 'true'),
      ];
      for (final (nav, key, expected) in navChecks) {
        state.currentNav = nav;
        expect(state.currentQueryMap()[key], expected, reason: '$nav -> $key');
      }

      state.currentNav = LuminNav.album;
      state.activeAlbumId = 'alb-99';
      expect(state.currentQueryMap()['album_id'], 'alb-99');

      state.currentNav = LuminNav.folder;
      state.activeFolderPath = '/photos/trip';
      expect(state.currentQueryMap()['folder_path'], '/photos/trip');
    });

    test('isGridNav differentiates album overview vs album detail and non-grid views', () {
      state.currentNav = LuminNav.album;
      state.activeAlbumId = null;
      expect(state.isGridNav, isFalse);

      state.activeAlbumId = 'alb-1';
      expect(state.isGridNav, isTrue);

      for (final nonGrid in [
        LuminNav.memories,
        LuminNav.people,
        LuminNav.places,
        LuminNav.sharing,
        LuminNav.cloud,
        LuminNav.toolSync,
        LuminNav.toolDuplicates,
        LuminNav.toolInfo,
      ]) {
        state.currentNav = nonGrid;
        expect(state.isGridNav, isFalse, reason: '$nonGrid should not be grid');
      }

      for (final grid in [
        LuminNav.library,
        LuminNav.favorites,
        LuminNav.typeScreenshot,
        LuminNav.toolLarge,
        LuminNav.toolTrash,
        LuminNav.folder,
      ]) {
        state.currentNav = grid;
        expect(state.isGridNav, isTrue, reason: '$grid should be grid');
      }
    });

    test('setFilters preserves untouched dimensions and clears targeted ones', () async {
      state.setFilters(device: 'iPhone', mediaType: 'video', cloud: 'synced', sort: 'size_desc');
      expect(state.filterDevice, 'iPhone');
      expect(state.filterMediaType, 'video');
      expect(state.filterCloudStatus, 'synced');
      expect(state.sortBy, 'size_desc');

      // Updating one dimension preserves the other dimensions
      state.setFilters(mediaType: 'photo');
      expect(state.filterDevice, 'iPhone');
      expect(state.filterMediaType, 'photo');
      expect(state.filterCloudStatus, 'synced');

      // Explicit clear flags only clear the specified dimension
      state.setFilters(clearDevice: true);
      expect(state.filterDevice, isNull);
      expect(state.filterMediaType, 'photo');
      expect(state.filterCloudStatus, 'synced');

      state.setFilters(clearMediaType: true);
      expect(state.filterMediaType, isNull);
      expect(state.filterCloudStatus, 'synced');

      state.setFilters(clearCloud: true);
      expect(state.filterCloudStatus, isNull);
      await pumpEventQueue();
    });

    test('setLivePrefs updates only specified flags and preserves defaults', () {
      expect(state.liveAutoPlay, isTrue);
      expect(state.liveLoop, isFalse);
      expect(state.liveSound, isFalse);

      state.setLivePrefs(loop: true);
      expect(state.liveAutoPlay, isTrue);
      expect(state.liveLoop, isTrue);
      expect(state.liveSound, isFalse);

      state.setLivePrefs(autoPlay: false, sound: true);
      expect(state.liveAutoPlay, isFalse);
      expect(state.liveLoop, isTrue);
      expect(state.liveSound, isTrue);
    });
  });

  group('buildEditColorFilter', () {
    test('returns null for null or default or geometry-only EditParams', () {
      expect(buildEditColorFilter(null), isNull);
      expect(buildEditColorFilter(EditParams()), isNull);
      expect(
        buildEditColorFilter(
          EditParams(
            rotateDeg: 90,
            flipH: true,
            flipV: true,
            cropAspect: '1:1',
            tiltDeg: 3.5,
            vignette: 25,
            grain: 15,
            sharpness: 40,
            markup: '[]',
          ),
        ),
        isNull,
      );
    });

    test('returns non-null ColorFilter when color adjustments or filter presets apply', () {
      final editedCases = <EditParams>[
        EditParams(brightness: 10),
        EditParams(exposure: 15),
        EditParams(contrast: -20),
        EditParams(highlights: 12),
        EditParams(shadows: 25),
        EditParams(saturation: -30),
        EditParams(warmth: 20),
        EditParams(fade: 18),
        for (final preset in ['vivid', 'warm', 'cool', 'dramatic', 'film', 'mono', 'silver', 'bw'])
          EditParams(filter: preset),
      ];
      for (final params in editedCases) {
        expect(
          buildEditColorFilter(params),
          isNotNull,
          reason: 'Expected ColorFilter for filter=${params.filter}',
        );
      }
    });
  });

  group('Glass widgets & theme smoke tests', () {
    testWidgets('MonochromeCheckCircle renders unchecked/checked states and handles tap', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        _wrapWithTheme(
          MonochromeCheckCircle(
            checked: false,
            onTap: () => tapped++,
          ),
        ),
      );
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      await tester.tap(find.byType(MonochromeCheckCircle));
      expect(tapped, 1);

      await tester.pumpWidget(
        _wrapWithTheme(
          MonochromeCheckCircle(
            checked: true,
            onTap: () => tapped++,
          ),
          brightness: Brightness.dark,
        ),
      );
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.byType(MonochromeCheckCircle));
      expect(tapped, 2);
    });

    testWidgets('GlassSegmentedControl renders options and fires onChanged on tap', (tester) async {
      var current = ViewScale.all;
      await tester.pumpWidget(
        _wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) {
              return GlassSegmentedControl<ViewScale>(
                value: current,
                items: const [
                  (ViewScale.years, '年'),
                  (ViewScale.months, '月'),
                  (ViewScale.all, '所有照片'),
                ],
                onChanged: (next) => setState(() => current = next),
              );
            },
          ),
        ),
      );

      expect(find.text('年'), findsOneWidget);
      expect(find.text('月'), findsOneWidget);
      expect(find.text('所有照片'), findsOneWidget);

      await tester.tap(find.text('年'));
      await tester.pumpAndSettle();
      expect(current, ViewScale.years);

      await tester.tap(find.text('月'));
      await tester.pumpAndSettle();
      expect(current, ViewScale.months);
    });

    testWidgets('LuminTheme provides light/dark LuminColors and GlassSurface smoked tokens', (tester) async {
      late LuminColors lightColors;
      late LuminColors darkColors;

      await tester.pumpWidget(
        _wrapWithTheme(
          Builder(
            builder: (context) {
              lightColors = context.lc;
              return GlassSurface(
                smoked: true,
                child: GlassCircleButton(
                  icon: Icons.close_rounded,
                  smoked: true,
                  onTap: () {},
                ),
              );
            },
          ),
          brightness: Brightness.light,
        ),
      );
      expect(lightColors.canvas, LuminColors.light.canvas);
      expect(LuminColors.lightboxBg, const Color(0xFF0D0D0F));

      await tester.pumpWidget(
        _wrapWithTheme(
          Builder(
            builder: (context) {
              darkColors = context.lc;
              return const GlassSurface(child: Text('图库'));
            },
          ),
          brightness: Brightness.dark,
        ),
      );
      expect(darkColors.canvas, LuminColors.dark.canvas);
      expect(find.text('图库'), findsOneWidget);
    });
  });

  group('Design principles static UI compliance', () {
    test('UI source files contain no forbidden parenthetical explanations', () {
      final libDir = Directory('lib');
      if (!libDir.existsSync()) return;

      final interpolation = RegExp(r'\$\{[^}]*\}');
      final stringLiteral = RegExp(r'''(['"])((?:\\.|(?!\1).)*)\1''');
      final forbidden = RegExp(
        r'[\u4e00-\u9fff]\s*(?:（[^）]+）|\([A-Za-z\u4e00-\u9fff][^)]*\))',
      );

      final violations = <String>[];
      for (final subDirName in ['views', 'widgets']) {
        final subDir = Directory('lib/$subDirName');
        if (!subDir.existsSync()) continue;
        for (final entity in subDir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final lines = entity.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//')) continue;
            for (final match in stringLiteral.allMatches(lines[i])) {
              final raw = match.group(2) ?? '';
              final cleaned = raw.replaceAll(interpolation, '');
              if (forbidden.hasMatch(cleaned)) {
                violations.add('${entity.path}:${i + 1}: $raw');
              }
            }
          }
        }
      }

      expect(violations, isEmpty, reason: 'Found forbidden UI parentheticals:\n${violations.join('\n')}');
    });
  });
}
