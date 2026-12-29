import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../state/app_state.dart';
import '../theme/lumin_theme.dart';
import '../widgets/glass_widgets.dart';

enum _PlacesMode { map, list }

enum _TileLayer { standard, dark, grid }

class PlacesView extends StatefulWidget {
  final AppState state;

  const PlacesView({super.key, required this.state});

  @override
  State<PlacesView> createState() => _PlacesViewState();
}

class _PlacesViewState extends State<PlacesView> {
  static const double _minZoom = 2.0;
  static const double _maxZoom = 17.0;
  static const double _tileSize = 256.0;
  static const double _clusterCellPx = 68.0;

  _PlacesMode _mode = _PlacesMode.map;
  _TileLayer _tileLayer = _TileLayer.standard;

  double _centerLat = 35.8617;
  double _centerLng = 104.1954;
  double _zoom = 4.0;
  double _scaleStartZoom = 4.0;
  bool _hasUserInteracted = false;
  bool _initializedLayer = false;

  _GeoCluster? _selectedCluster;
  Size _viewportSize = const Size(1000, 700);

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitToGpsAssetsIfNeeded();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedLayer) {
      _initializedLayer = true;
      _tileLayer = context.isDark ? _TileLayer.dark : _TileLayer.standard;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (!_hasUserInteracted) {
      _fitToGpsAssetsIfNeeded();
    }
  }

  List<Asset> get _gpsAssets => widget.state.assets
      .where((a) => a.latitude != null && a.longitude != null)
      .toList();

  void _fitToGpsAssetsIfNeeded({bool force = false}) {
    final gps = _gpsAssets;
    if (gps.isEmpty) return;
    if (_hasUserInteracted && !force) return;

    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;
    var sumLat = 0.0;
    var sumLng = 0.0;

    for (final a in gps) {
      final lat = a.latitude!.clamp(-85.0, 85.0);
      final lng = _wrapLng(a.longitude!);
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
      if (lng < minLng) minLng = lng;
      if (lng > maxLng) maxLng = lng;
      sumLat += lat;
      sumLng += lng;
    }

    final spanLat = (maxLat - minLat).abs();
    final spanLng = (maxLng - minLng).abs();
    final span = math.max(spanLat, spanLng);

    double targetZoom;
    if (gps.length == 1 || span < 0.02) {
      targetZoom = 12.0;
    } else if (span < 0.2) {
      targetZoom = 10.0;
    } else if (span < 1.5) {
      targetZoom = 8.0;
    } else if (span < 8.0) {
      targetZoom = 5.5;
    } else if (span < 35.0) {
      targetZoom = 4.0;
    } else {
      targetZoom = 2.6;
    }

    setState(() {
      _centerLat = (sumLat / gps.length).clamp(-80.0, 80.0);
      _centerLng = _wrapLng(sumLng / gps.length);
      _zoom = targetZoom;
      _selectedCluster = null;
    });
  }

  static double _wrapLng(double lng) {
    var v = (lng + 180.0) % 360.0;
    if (v < 0) v += 360.0;
    return v - 180.0;
  }

  static double _lngToNormX(double lng) => (_wrapLng(lng) + 180.0) / 360.0;

  static double _latToNormY(double lat) {
    final clamped = lat.clamp(-85.05112878, 85.05112878);
    final rad = clamped * math.pi / 180.0;
    return (1.0 - math.log(math.tan(rad) + 1.0 / math.cos(rad)) / math.pi) / 2.0;
  }

  static double _normXToLng(double nx) => _wrapLng(nx * 360.0 - 180.0);

  static double _normYToLat(double ny) {
    final n = math.pi - 2.0 * math.pi * ny.clamp(0.0001, 0.9999);
    return 180.0 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
  }

  Offset _latLngToScreen(double lat, double lng, Size size) {
    final worldSize = _tileSize * math.pow(2.0, _zoom).toDouble();
    var dx = _lngToNormX(lng) - _lngToNormX(_centerLng);
    if (dx > 0.5) dx -= 1.0;
    if (dx < -0.5) dx += 1.0;
    final dy = _latToNormY(lat) - _latToNormY(_centerLat);
    return Offset(
      size.width / 2.0 + dx * worldSize,
      size.height / 2.0 + dy * worldSize,
    );
  }

  void _panBy(Offset delta) {
    final worldSize = _tileSize * math.pow(2.0, _zoom).toDouble();
    final nx = _lngToNormX(_centerLng) - delta.dx / worldSize;
    final ny = (_latToNormY(_centerLat) - delta.dy / worldSize).clamp(0.001, 0.999);
    setState(() {
      _hasUserInteracted = true;
      _centerLng = _normXToLng(nx);
      _centerLat = _normYToLat(ny);
    });
  }

  void _zoomTo(double nextZoom, {Offset? focalPoint}) {
    final target = nextZoom.clamp(_minZoom, _maxZoom);
    if ((target - _zoom).abs() < 0.001) return;

    final w = _viewportSize.width;
    final h = _viewportSize.height;
    final focal = focalPoint ?? Offset(w / 2.0, h / 2.0);

    final world0 = _tileSize * math.pow(2.0, _zoom).toDouble();
    final world1 = _tileSize * math.pow(2.0, target).toDouble();

    final focalNormX = _lngToNormX(_centerLng) + (focal.dx - w / 2.0) / world0;
    final focalNormY = _latToNormY(_centerLat) + (focal.dy - h / 2.0) / world0;

    final nextNormX = focalNormX - (focal.dx - w / 2.0) / world1;
    final nextNormY = (focalNormY - (focal.dy - h / 2.0) / world1).clamp(0.001, 0.999);

    setState(() {
      _hasUserInteracted = true;
      _centerLng = _normXToLng(nextNormX);
      _centerLat = _normYToLat(nextNormY);
      _zoom = target;
    });
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      final delta = -event.scrollDelta.dy / 260.0;
      if (delta.abs() > 0.001) {
        _zoomTo(_zoom + delta, focalPoint: event.localPosition);
      }
    }
  }

  List<_GeoCluster> _buildClusters(List<Asset> gpsAssets, Size size) {
    final buckets = <(int, int), List<({Asset asset, Offset pos})>>{};
    const margin = 90.0;

    for (final a in gpsAssets) {
      final pos = _latLngToScreen(a.latitude!, a.longitude!, size);
      if (pos.dx < -margin ||
          pos.dx > size.width + margin ||
          pos.dy < -margin ||
          pos.dy > size.height + margin) {
        continue;
      }
      final gx = (pos.dx / _clusterCellPx).floor();
      final gy = (pos.dy / _clusterCellPx).floor();
      buckets.putIfAbsent((gx, gy), () => []).add((asset: a, pos: pos));
    }

    final clusters = <_GeoCluster>[];
    for (final entry in buckets.entries) {
      final items = entry.value;
      var sumX = 0.0;
      var sumY = 0.0;
      var sumLat = 0.0;
      var sumLng = 0.0;
      String? locationLabel;
      for (final item in items) {
        sumX += item.pos.dx;
        sumY += item.pos.dy;
        sumLat += item.asset.latitude!;
        sumLng += item.asset.longitude!;
        if (locationLabel == null &&
            item.asset.locationName != null &&
            item.asset.locationName!.trim().isNotEmpty) {
          locationLabel = item.asset.locationName!.trim();
        }
      }
      final count = items.length;
      final avgLat = sumLat / count;
      final avgLng = sumLng / count;
      clusters.add(
        _GeoCluster(
          keyId: '${entry.key.$1}_${entry.key.$2}_${items.first.asset.id}',
          screenPos: Offset(sumX / count, sumY / count),
          lat: avgLat,
          lng: avgLng,
          title: locationLabel ?? _formatCoord(avgLat, avgLng),
          assets: items.map((e) => e.asset).toList(),
        ),
      );
    }
    return clusters;
  }

  static String _formatCoord(double lat, double lng) {
    final ns = lat >= 0 ? 'N' : 'S';
    final ew = lng >= 0 ? 'E' : 'W';
    return '${lat.abs().toStringAsFixed(2)}°$ns, ${lng.abs().toStringAsFixed(2)}°$ew';
  }

  String _tileUrl(int z, int x, int y) {
    switch (_tileLayer) {
      case _TileLayer.standard:
        return 'https://tile.openstreetmap.org/$z/$x/$y.png';
      case _TileLayer.dark:
        return 'https://a.basemaps.cartocdn.com/dark_all/$z/$x/$y.png';
      case _TileLayer.grid:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        final gpsAssets = _gpsAssets;
        return Stack(
          children: [
            if (_mode == _PlacesMode.map)
              _buildMapView(context, gpsAssets)
            else
              _buildListView(context, gpsAssets),

            // Top-right view toggle & layer controls (positioned below floating topbar)
            Positioned(
              top: LuminColors.topbarHeight + 12,
              right: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_mode == _PlacesMode.map) ...[
                        GlassSegmentedControl<_TileLayer>(
                          height: 34,
                          value: _tileLayer,
                          items: const [
                            (_TileLayer.standard, '标准'),
                            (_TileLayer.dark, '暗色'),
                            (_TileLayer.grid, '网格'),
                          ],
                          onChanged: (v) => setState(() => _tileLayer = v),
                        ),
                        const SizedBox(width: 8),
                      ],
                      GlassSegmentedControl<_PlacesMode>(
                        height: 34,
                        value: _mode,
                        items: const [
                          (_PlacesMode.map, '地图'),
                          (_PlacesMode.list, '列表'),
                        ],
                        onChanged: (v) => setState(() {
                          _mode = v;
                          _selectedCluster = null;
                        }),
                      ),
                    ],
                  ),
                  if (_mode == _PlacesMode.map) ...[
                    const SizedBox(height: 10),
                    GlassSurface(
                      width: 36,
                      borderRadius: 18,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlassIconButton(
                            icon: Icons.add_rounded,
                            size: 28,
                            iconSize: 17,
                            tooltip: '放大',
                            onTap: _zoom < _maxZoom
                                ? () => _zoomTo(_zoom + 1.0)
                                : null,
                          ),
                          Container(
                            width: 16,
                            height: 0.7,
                            color: context.lc.hairline,
                          ),
                          GlassIconButton(
                            icon: Icons.remove_rounded,
                            size: 28,
                            iconSize: 17,
                            tooltip: '缩小',
                            onTap: _zoom > _minZoom
                                ? () => _zoomTo(_zoom - 1.0)
                                : null,
                          ),
                          Container(
                            width: 16,
                            height: 0.7,
                            color: context.lc.hairline,
                          ),
                          GlassIconButton(
                            icon: Icons.my_location_rounded,
                            size: 28,
                            iconSize: 15,
                            tooltip: '居中',
                            onTap: gpsAssets.isNotEmpty
                                ? () => _fitToGpsAssetsIfNeeded(force: true)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMapView(BuildContext context, List<Asset> gpsAssets) {
    final c = context.lc;
    final darkMap = _tileLayer == _TileLayer.dark ||
        (_tileLayer == _TileLayer.grid && context.isDark);

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        _viewportSize = size;

        final tileZoom = _zoom.floor().clamp(2, 17);
        final tileCount = 1 << tileZoom;
        final scale = math.pow(2.0, _zoom - tileZoom).toDouble();
        final tilePx = _tileSize * scale;

        final centerTileX = _lngToNormX(_centerLng) * tileCount;
        final centerTileY = _latToNormY(_centerLat) * tileCount;

        var minTx = (centerTileX - (size.width / 2.0) / tilePx).floor() - 1;
        var maxTx = (centerTileX + (size.width / 2.0) / tilePx).ceil() + 1;
        final minTy = ((centerTileY - (size.height / 2.0) / tilePx).floor() - 1)
            .clamp(0, tileCount - 1);
        final maxTy = ((centerTileY + (size.height / 2.0) / tilePx).ceil() + 1)
            .clamp(0, tileCount - 1);

        if (maxTx - minTx > 24) {
          final mid = ((minTx + maxTx) / 2).round();
          minTx = mid - 12;
          maxTx = mid + 12;
        }

        final clusters = _buildClusters(gpsAssets, size);

        Offset? popoverPinPos;
        if (_selectedCluster != null) {
          popoverPinPos = _latLngToScreen(
            _selectedCluster!.lat,
            _selectedCluster!.lng,
            size,
          );
        }

        return Listener(
          onPointerSignal: _onPointerSignal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_selectedCluster != null) {
                setState(() => _selectedCluster = null);
              }
            },
            onScaleStart: (_) {
              _scaleStartZoom = _zoom;
            },
            onScaleUpdate: (details) {
              if (details.focalPointDelta != Offset.zero) {
                _panBy(details.focalPointDelta);
              }
              if ((details.scale - 1.0).abs() > 0.002) {
                final target = _scaleStartZoom + math.log(details.scale) / math.ln2;
                _zoomTo(target, focalPoint: details.localFocalPoint);
              }
            },
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Offline-resilient vector grid backdrop
                  CustomPaint(
                    painter: _MercatorGridPainter(
                      centerLat: _centerLat,
                      centerLng: _centerLng,
                      zoom: _zoom,
                      dark: darkMap,
                    ),
                  ),

                  // Slippy raster tiles (OSM / Carto)
                  if (_tileLayer != _TileLayer.grid)
                    for (var ty = minTy; ty <= maxTy; ty++)
                      for (var tx = minTx; tx <= maxTx; tx++)
                        Positioned(
                          key: ValueKey('tile_${_tileLayer.name}_${tileZoom}_${tx}_$ty'),
                          left: size.width / 2.0 + (tx - centerTileX) * tilePx,
                          top: size.height / 2.0 + (ty - centerTileY) * tilePx,
                          width: tilePx + 0.6,
                          height: tilePx + 0.6,
                          child: Image.network(
                            _tileUrl(
                              tileZoom,
                              ((tx % tileCount) + tileCount) % tileCount,
                              ty,
                            ),
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                            headers: const {'User-Agent': 'LUMIN-Photos/0.3.0'},
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),

                  // Clustered photo pins
                  for (final cluster in clusters)
                    Positioned(
                      key: ValueKey('pin_${cluster.keyId}'),
                      left: cluster.screenPos.dx - 25,
                      top: cluster.screenPos.dy - 25,
                      child: _ClusterPin(
                        cluster: cluster,
                        thumbUrl: widget.state.api.thumbUrl(cluster.assets.first.id),
                        selected: _selectedCluster?.keyId == cluster.keyId,
                        onTap: () {
                          if (cluster.assets.length == 1) {
                            widget.state.openLightbox(cluster.assets.first.id);
                          } else {
                            setState(() {
                              if (_selectedCluster?.keyId == cluster.keyId) {
                                _selectedCluster = null;
                              } else {
                                _selectedCluster = cluster;
                              }
                            });
                          }
                        },
                      ),
                    ),

                  // Anchored multi-photo cluster popover
                  if (_selectedCluster != null && popoverPinPos != null)
                    _buildClusterPopover(
                      context,
                      _selectedCluster!,
                      popoverPinPos,
                      size,
                    ),

                  // Empty state pill if no GPS assets
                  if (!widget.state.loading && gpsAssets.isEmpty)
                    Center(
                      child: GlassSurface(
                        borderRadius: 18,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_off_outlined,
                              size: 18,
                              color: c.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '暂无位置照片',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildClusterPopover(
    BuildContext context,
    _GeoCluster cluster,
    Offset pinPos,
    Size viewport,
  ) {
    final c = context.lc;
    const popWidth = 316.0;
    const popHeight = 128.0;

    final double left = (pinPos.dx - popWidth / 2.0)
        .clamp(16.0, math.max(16.0, viewport.width - popWidth - 16.0))
        .toDouble();
    final preferAbove = pinPos.dy - popHeight - 36.0 >= LuminColors.topbarHeight + 12.0;
    final double top = preferAbove
        ? (pinPos.dy - popHeight - 34.0)
        : (pinPos.dy + 34.0)
            .clamp(
              LuminColors.topbarHeight + 12.0,
              math.max(LuminColors.topbarHeight + 12.0, viewport.height - popHeight - 16.0),
            )
            .toDouble();

    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onTap: () {}, // consume tap so map doesn't dismiss immediately
        child: GlassSurface(
          width: popWidth,
          height: popHeight,
          borderRadius: 18,
          blur: 32,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.place_rounded, size: 14, color: c.accent),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      cluster.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${cluster.assets.length} 项',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: c.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                  GlassIconButton(
                    icon: Icons.close_rounded,
                    size: 22,
                    iconSize: 13,
                    onTap: () => setState(() => _selectedCluster = null),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: cluster.assets.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final asset = cluster.assets[idx];
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => widget.state.openLightbox(asset.id),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 72,
                            height: 72,
                            child: EditedAssetImage(
                              url: widget.state.api.thumbUrl(asset.id),
                              edit: asset.editParams,
                              cacheWidth: 160,
                              errorBuilder: (_, _, _) => Container(
                                color: c.tileBg,
                                child: Icon(
                                  Icons.photo_outlined,
                                  size: 20,
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListView(BuildContext context, List<Asset> gpsAssets) {
    final c = context.lc;

    if (gpsAssets.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_off_outlined, size: 38, color: c.textTertiary),
            const SizedBox(height: 10),
            Text(
              '暂无位置照片',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: c.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final groups = <String, List<Asset>>{};
    for (final a in gpsAssets) {
      final name = a.locationName?.trim();
      final key = (name != null && name.isNotEmpty)
          ? name
          : _formatCoord(a.latitude!, a.longitude!);
      groups.putIfAbsent(key, () => []).add(a);
    }

    final entries = groups.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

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
                  '地点',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${entries.length}',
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
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final entry = entries[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.hairline, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.place_outlined, size: 16, color: c.accent),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                entry.key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '${entry.value.length} 项',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 84,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: entry.value.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (context, idx) {
                              final asset = entry.value[idx];
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => widget.state.openLightbox(asset.id),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      width: 84,
                                      height: 84,
                                      child: EditedAssetImage(
                                        url: widget.state.api.thumbUrl(asset.id),
                                        edit: asset.editParams,
                                        cacheWidth: 180,
                                        errorBuilder: (_, _, _) => Container(
                                          color: c.tileBg,
                                          child: Icon(
                                            Icons.photo_outlined,
                                            size: 20,
                                            color: c.textTertiary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              childCount: entries.length,
            ),
          ),
        ),
      ],
    );
  }
}

class _GeoCluster {
  final String keyId;
  final Offset screenPos;
  final double lat;
  final double lng;
  final String title;
  final List<Asset> assets;

  const _GeoCluster({
    required this.keyId,
    required this.screenPos,
    required this.lat,
    required this.lng,
    required this.title,
    required this.assets,
  });
}

class _ClusterPin extends StatefulWidget {
  final _GeoCluster cluster;
  final String thumbUrl;
  final bool selected;
  final VoidCallback onTap;

  const _ClusterPin({
    required this.cluster,
    required this.thumbUrl,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_ClusterPin> createState() => _ClusterPinState();
}

class _ClusterPinState extends State<_ClusterPin> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final count = widget.cluster.assets.length;
    final scale = widget.selected ? 1.12 : (_hovered ? 1.07 : 1.0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: SizedBox(
            width: 54,
            height: 54,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.tileBg,
                      border: Border.all(
                        color: widget.selected ? c.accent : Colors.white,
                        width: widget.selected ? 2.4 : 2.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ClipOval(
                      child: EditedAssetImage(
                        url: widget.thumbUrl,
                        edit: widget.cluster.assets.first.editParams,
                        cacheWidth: 120,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.photo_outlined,
                          size: 18,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ),
                if (count > 1)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: c.textPrimary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.canvas, width: 1.2),
                      ),
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: c.canvas,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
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

class _MercatorGridPainter extends CustomPainter {
  final double centerLat;
  final double centerLng;
  final double zoom;
  final bool dark;

  const _MercatorGridPainter({
    required this.centerLat,
    required this.centerLng,
    required this.zoom,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = dark ? const Color(0xFF14161A) : const Color(0xFFEBECEE);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final gridPaint = Paint()
      ..color = dark
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.black.withValues(alpha: 0.06)
      ..strokeWidth = 0.8;

    final majorPaint = Paint()
      ..color = dark
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.black.withValues(alpha: 0.11)
      ..strokeWidth = 1.0;

    final worldSize = 256.0 * math.pow(2.0, zoom).toDouble();
    final centerNormX = ((centerLng + 180.0) / 360.0);
    final clampedLat = centerLat.clamp(-85.05112878, 85.05112878);
    final rad = clampedLat * math.pi / 180.0;
    final centerNormY =
        (1.0 - math.log(math.tan(rad) + 1.0 / math.cos(rad)) / math.pi) / 2.0;

    final stepDeg = zoom >= 10
        ? 0.25
        : (zoom >= 7 ? 2.0 : (zoom >= 4 ? 10.0 : 30.0));

    // Longitude meridians
    for (var lng = -180.0; lng <= 180.0; lng += stepDeg) {
      var dx = (lng + 180.0) / 360.0 - centerNormX;
      if (dx > 0.5) dx -= 1.0;
      if (dx < -0.5) dx += 1.0;
      final sx = size.width / 2.0 + dx * worldSize;
      if (sx >= -4 && sx <= size.width + 4) {
        final isMajor = (lng % (stepDeg * 2)).abs() < 0.001;
        canvas.drawLine(
          Offset(sx, 0),
          Offset(sx, size.height),
          isMajor ? majorPaint : gridPaint,
        );
      }
    }

    // Latitude parallels
    for (var lat = -80.0; lat <= 80.0; lat += stepDeg) {
      final r = lat * math.pi / 180.0;
      final ny = (1.0 - math.log(math.tan(r) + 1.0 / math.cos(r)) / math.pi) / 2.0;
      final sy = size.height / 2.0 + (ny - centerNormY) * worldSize;
      if (sy >= -4 && sy <= size.height + 4) {
        final isMajor = lat == 0 || (lat % (stepDeg * 2)).abs() < 0.001;
        canvas.drawLine(
          Offset(0, sy),
          Offset(size.width, sy),
          isMajor ? majorPaint : gridPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MercatorGridPainter oldDelegate) {
    return oldDelegate.centerLat != centerLat ||
        oldDelegate.centerLng != centerLng ||
        oldDelegate.zoom != zoom ||
        oldDelegate.dark != dark;
  }
}
