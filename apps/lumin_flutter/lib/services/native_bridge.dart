import 'dart:io';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class ExternalAppInfo {
  final String name;
  final String path;
  final String tag;

  const ExternalAppInfo({
    required this.name,
    required this.path,
    required this.tag,
  });
}

class NativeBridge {
  static const _ch = MethodChannel('com.tim.lumin/native');

  static bool get _hasNativeBackend => Platform.isMacOS || Platform.isAndroid || Platform.isWindows;

  static Future<int> ensureBackend() async {
    if (!_hasNativeBackend) return 2290;
    try {
      final port = await _ch.invokeMethod<int>('ensureBackend');
      return port ?? 2290;
    } catch (_) {
      return 2290;
    }
  }

  static Future<String?> pickFolder() async {
    if (!Platform.isMacOS) return null;
    try {
      return await _ch.invokeMethod<String>('pickFolder');
    } catch (_) {
      return null;
    }
  }

  static Future<List<String>> pickFiles() async {
    if (!Platform.isMacOS && !Platform.isAndroid) return [];
    try {
      final res = await _ch.invokeMethod<List>('pickFiles');
      return res?.map((e) => e.toString()).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> authenticateBiometrics({String reason = '解锁隐藏'}) async {
    if (!Platform.isMacOS) return true;
    try {
      final ok = await _ch.invokeMethod<bool>(
        'authenticateBiometrics',
        {'reason': reason},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<ExternalAppInfo>> listExternalApps() async {
    if (!Platform.isMacOS) return [];
    try {
      final res = await _ch.invokeMethod<List>('listExternalApps');
      return (res ?? []).map((item) {
        final m = Map<String, dynamic>.from(item as Map);
        return ExternalAppInfo(
          name: m['name']?.toString() ?? '',
          path: m['path']?.toString() ?? '',
          tag: m['tag']?.toString() ?? '',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> openInExternalApp(String filePath, {String? appPath}) async {
    if (!Platform.isMacOS) return false;
    try {
      final ok = await _ch.invokeMethod<bool>('openInExternalApp', {
        'filePath': filePath,
        'appPath': appPath ?? '',
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> revealInFinder(String filePath) async {
    if (!Platform.isMacOS && !Platform.isWindows) return;
    try {
      await _ch.invokeMethod('revealInFinder', {'filePath': filePath});
    } catch (_) {}
  }

  static Future<void> openUrl(String url) async {
    if (!_hasNativeBackend) return;
    try {
      await _ch.invokeMethod('openUrl', {'url': url});
    } catch (_) {}
  }
}

class NativeVideoState {
  final int positionMs;
  final int durationMs;
  final bool playing;
  final double rate;
  final bool muted;

  const NativeVideoState({
    this.positionMs = 0,
    this.durationMs = 0,
    this.playing = false,
    this.rate = 1.0,
    this.muted = false,
  });
}

class NativeVideoController {
  int? _viewId;
  MethodChannel? _channel;
  bool _disposed = false;

  String? _pendingUrl;
  bool _pendingAutoPlay = false;
  bool _pendingMuted = false;
  bool _pendingLoop = false;
  double _pendingRate = 1.0;

  bool get isAttached => _channel != null && !_disposed;

  void attach(int viewId) {
    if (_disposed) return;
    _viewId = viewId;
    _channel = MethodChannel('com.tim.lumin/video_player_$viewId');
    final pendingUrl = _pendingUrl;
    if (pendingUrl != null) {
      _pendingUrl = null;
      loadUrl(
        pendingUrl,
        autoPlay: _pendingAutoPlay,
        muted: _pendingMuted,
        loop: _pendingLoop,
        rate: _pendingRate,
      );
    }
  }

  Future<void> loadUrl(
    String url, {
    bool autoPlay = false,
    bool muted = false,
    bool loop = false,
    double rate = 1.0,
  }) async {
    if (_disposed) return;
    if (_channel == null) {
      _pendingUrl = url;
      _pendingAutoPlay = autoPlay;
      _pendingMuted = muted;
      _pendingLoop = loop;
      _pendingRate = rate;
      return;
    }
    try {
      await _channel!.invokeMethod('loadUrl', {
        'url': url,
        'autoPlay': autoPlay,
        'muted': muted,
        'loop': loop,
        'rate': rate,
      });
    } catch (_) {}
  }

  Future<void> play() async {
    if (!isAttached) return;
    try {
      await _channel!.invokeMethod('play');
    } catch (_) {}
  }

  Future<void> pause() async {
    if (!isAttached) return;
    try {
      await _channel!.invokeMethod('pause');
    } catch (_) {}
  }

  Future<void> seek(int positionMs) async {
    if (!isAttached) return;
    try {
      await _channel!.invokeMethod('seek', {'positionMs': positionMs});
    } catch (_) {}
  }

  Future<void> setRate(double rate) async {
    _pendingRate = rate;
    if (!isAttached) return;
    try {
      await _channel!.invokeMethod('setRate', {'rate': rate});
    } catch (_) {}
  }

  Future<void> setMuted(bool muted) async {
    _pendingMuted = muted;
    if (!isAttached) return;
    try {
      await _channel!.invokeMethod('setMuted', {'muted': muted});
    } catch (_) {}
  }

  Future<void> setLoop(bool loop) async {
    _pendingLoop = loop;
    if (!isAttached) return;
    try {
      await _channel!.invokeMethod('setLoop', {'loop': loop});
    } catch (_) {}
  }

  Future<NativeVideoState> getState() async {
    if (!isAttached) return const NativeVideoState();
    try {
      final res = await _channel!.invokeMethod<Map>('getState');
      if (res == null) return const NativeVideoState();
      return NativeVideoState(
        positionMs: (res['positionMs'] as num?)?.toInt() ?? 0,
        durationMs: (res['durationMs'] as num?)?.toInt() ?? 0,
        playing: res['playing'] as bool? ?? false,
        rate: (res['rate'] as num?)?.toDouble() ?? 1.0,
        muted: res['muted'] as bool? ?? false,
      );
    } catch (_) {
      return const NativeVideoState();
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final ch = _channel;
    _channel = null;
    _viewId = null;
    if (ch != null) {
      try {
        await ch.invokeMethod('dispose');
      } catch (_) {}
    }
  }

  int? get viewId => _viewId;
}

class NativeVideoView extends StatefulWidget {
  final String url;
  final NativeVideoController? controller;
  final bool autoPlay;
  final bool muted;
  final bool loop;
  final double rate;
  final ValueChanged<NativeVideoController>? onControllerCreated;
  final Widget? fallback;

  const NativeVideoView({
    super.key,
    required this.url,
    this.controller,
    this.autoPlay = false,
    this.muted = false,
    this.loop = false,
    this.rate = 1.0,
    this.onControllerCreated,
    this.fallback,
  });

  @override
  State<NativeVideoView> createState() => _NativeVideoViewState();
}

class _NativeVideoViewState extends State<NativeVideoView> {
  late final NativeVideoController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? NativeVideoController();
  }

  @override
  void didUpdateWidget(covariant NativeVideoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller.loadUrl(
        widget.url,
        autoPlay: widget.autoPlay,
        muted: widget.muted,
        loop: widget.loop,
        rate: widget.rate,
      );
    } else {
      if (oldWidget.muted != widget.muted) _controller.setMuted(widget.muted);
      if (oldWidget.loop != widget.loop) _controller.setLoop(widget.loop);
      if (oldWidget.rate != widget.rate) _controller.setRate(widget.rate);
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final params = <String, dynamic>{
      'url': widget.url,
      'autoPlay': widget.autoPlay,
      'muted': widget.muted,
      'loop': widget.loop,
      'rate': widget.rate,
    };
    if (Platform.isAndroid) {
      return AndroidView(
        viewType: 'com.tim.lumin/video_player',
        layoutDirection: TextDirection.ltr,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        onPlatformViewCreated: (int id) {
          _controller.attach(id);
          widget.onControllerCreated?.call(_controller);
        },
      );
    }
    if (!Platform.isMacOS) {
      return widget.fallback ?? const SizedBox.shrink();
    }
    return AppKitView(
      viewType: 'com.tim.lumin/video_player',
      layoutDirection: TextDirection.ltr,
      creationParams: params,
      creationParamsCodec: const StandardMessageCodec(),
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      onPlatformViewCreated: (int id) {
        _controller.attach(id);
        widget.onControllerCreated?.call(_controller);
      },
    );
  }
}
