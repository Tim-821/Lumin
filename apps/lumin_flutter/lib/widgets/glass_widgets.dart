import 'dart:math' as math;
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import '../models/lumin_models.dart';
import '../theme/lumin_theme.dart';

class GlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool smoked;
  final double? width;
  final double? height;
  final bool sidebarStyle;

  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 999,
    this.blur = 28,
    this.padding,
    this.margin,
    this.smoked = false,
    this.width,
    this.height,
    this.sidebarStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final radius = BorderRadius.circular(borderRadius);
    final decoration = smoked
        ? BoxDecoration(
            color: LuminColors.smokedGlassBg,
            borderRadius: radius,
            border: Border.all(color: LuminColors.smokedGlassBorder, width: 0.6),
          )
        : BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sidebarStyle
                  ? [c.sidebarBgTop, c.sidebarBgBottom]
                  : [c.glassBgTop, c.glassBgBottom],
            ),
            borderRadius: radius,
            border: Border.all(
              color: sidebarStyle ? c.sidebarBorder : c.glassBorder,
              width: 0.7,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: context.isDark ? 0.36 : (sidebarStyle ? 0.08 : 0.07),
                ),
                blurRadius: sidebarStyle ? 30 : 18,
                offset: Offset(0, sidebarStyle ? 10 : 4),
              ),
            ],
          );

    return Container(
      width: width,
      height: height,
      margin: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: decoration,
            child: child,
          ),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final bool active;
  final bool smoked;
  final Color? color;
  final String? tooltip;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 34,
    this.iconSize = 16,
    this.active = false,
    this.smoked = false,
    this.color,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    final fg = color ??
        (smoked
            ? Colors.white.withValues(alpha: onTap == null ? 0.35 : 0.92)
            : (active ? c.accent : c.textPrimary.withValues(alpha: onTap == null ? 0.32 : 0.88)));

    final btn = MouseRegion(
      cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? (smoked ? Colors.white.withValues(alpha: 0.2) : c.accentSoft)
                : Colors.transparent,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: iconSize, color: fg),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, waitDuration: const Duration(milliseconds: 450), child: btn);
    }
    return btn;
  }
}

class GlassCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final bool smoked;
  final bool active;
  final String? tooltip;

  const GlassCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 34,
    this.iconSize = 16,
    this.smoked = false,
    this.active = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      width: size,
      height: size,
      borderRadius: size / 2,
      blur: smoked ? 22 : 28,
      smoked: smoked,
      child: GlassIconButton(
        icon: icon,
        onTap: onTap,
        size: size,
        iconSize: iconSize,
        smoked: smoked,
        active: active,
        tooltip: tooltip,
      ),
    );
  }
}

class GlassSegmentedControl<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;
  final bool smoked;

  const GlassSegmentedControl({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.height = 34,
    this.smoked = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return GlassSurface(
      height: height,
      borderRadius: height / 2,
      blur: smoked ? 20 : 28,
      smoked: smoked,
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: items.map((entry) {
          final selected = entry.$1 == value;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => onChanged(entry.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                height: height - 6,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? (smoked ? Colors.white.withValues(alpha: 0.22) : c.segActiveBg)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular((height - 6) / 2),
                  boxShadow: selected && !smoked
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: context.isDark ? 0.35 : 0.10),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          )
                        ]
                      : null,
                ),
                child: Text(
                  entry.$2,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: smoked
                        ? Colors.white.withValues(alpha: selected ? 1.0 : 0.72)
                        : (selected ? c.textPrimary : c.textSecondary),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class MonochromeCheckCircle extends StatelessWidget {
  final bool checked;
  final double size;
  final VoidCallback? onTap;

  const MonochromeCheckCircle({
    super.key,
    required this.checked,
    this.size = 20,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.lc;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: checked
              ? (context.isDark ? Colors.white : const Color(0xFF1D1D1F))
              : Colors.black.withValues(alpha: 0.26),
          border: Border.all(
            color: checked
                ? (context.isDark ? Colors.white : const Color(0xFF1D1D1F))
                : Colors.white.withValues(alpha: 0.85),
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: checked
            ? Icon(
                Icons.check_rounded,
                size: size * 0.65,
                color: context.isDark ? c.canvas : Colors.white,
              )
            : null,
      ),
    );
  }
}

List<double> _mulColorMatrix(List<double> a, List<double> b) {
  final out = List<double>.filled(20, 0.0);
  for (var r = 0; r < 4; r++) {
    final ro = r * 5;
    for (var c = 0; c < 4; c++) {
      out[ro + c] = a[ro] * b[c] +
          a[ro + 1] * b[5 + c] +
          a[ro + 2] * b[10 + c] +
          a[ro + 3] * b[15 + c];
    }
    out[ro + 4] = a[ro] * b[4] +
        a[ro + 1] * b[9] +
        a[ro + 2] * b[14] +
        a[ro + 3] * b[19] +
        a[ro + 4];
  }
  return out;
}

ColorFilter? buildEditColorFilter(EditParams? p) {
  if (p == null) return null;

  var pBright = 0.0;
  var pContrast = 0.0;
  var pSat = 0.0;
  var pWarmth = 0.0;
  var pHighlights = 0.0;
  var pFade = 0.0;
  var mono = false;

  switch (p.filter) {
    case 'vivid':
      pSat = 0.32;
      pContrast = 0.12;
      pBright = 0.02;
      break;
    case 'warm':
      pWarmth = 0.28;
      pSat = 0.12;
      pContrast = 0.05;
      break;
    case 'cool':
      pWarmth = -0.28;
      pSat = 0.08;
      pContrast = 0.06;
      break;
    case 'dramatic':
      pContrast = 0.32;
      pSat = -0.22;
      pBright = -0.06;
      pFade = 0.08;
      break;
    case 'film':
      pContrast = 0.10;
      pSat = -0.14;
      pWarmth = 0.14;
      pFade = 0.16;
      break;
    case 'mono':
      mono = true;
      pContrast = 0.08;
      break;
    case 'silver':
      mono = true;
      pContrast = 0.26;
      pBright = 0.04;
      pHighlights = 0.10;
      break;
    case 'bw':
      mono = true;
      pContrast = 0.42;
      pBright = -0.02;
      break;
    default:
      break;
  }

  final hasAdjustments = p.brightness != 0 ||
      p.exposure != 0 ||
      p.contrast != 0 ||
      p.highlights != 0 ||
      p.shadows != 0 ||
      p.saturation != 0 ||
      p.warmth != 0 ||
      p.fade != 0 ||
      (p.filter != 'original' && p.filter.isNotEmpty);

  if (!hasAdjustments) return null;

  var m = <double>[
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ];

  // Exposure + Highlights/Shadows gain
  final expGain = math.pow(2.0, (p.exposure / 100.0) * 1.1).toDouble();
  final hiGain = 1.0 + ((p.highlights / 100.0) + pHighlights) * 0.20;
  final totalGain = (expGain * hiGain).clamp(0.25, 3.0);
  if ((totalGain - 1.0).abs() > 0.001) {
    m = _mulColorMatrix([
      totalGain, 0, 0, 0, 0,
      0, totalGain, 0, 0, 0,
      0, 0, totalGain, 0, 0,
      0, 0, 0, 1, 0,
    ], m);
  }

  // Brightness + Shadows lift
  final shadowLift = (p.shadows / 100.0) * 0.18;
  final brightOffset = ((p.brightness / 100.0) * 0.35 + pBright + shadowLift) * 255.0;
  if (brightOffset.abs() > 0.05) {
    m = _mulColorMatrix([
      1, 0, 0, 0, brightOffset,
      0, 1, 0, 0, brightOffset,
      0, 0, 1, 0, brightOffset,
      0, 0, 0, 1, 0,
    ], m);
  }

  // Contrast around 127.5
  final c = (1.0 + (p.contrast / 100.0) * 0.8 + pContrast).clamp(0.2, 2.5);
  if ((c - 1.0).abs() > 0.001) {
    final t = (1.0 - c) * 127.5;
    m = _mulColorMatrix([
      c, 0, 0, 0, t,
      0, c, 0, 0, t,
      0, 0, c, 0, t,
      0, 0, 0, 1, 0,
    ], m);
  }

  // Saturation (or monochrome)
  final s = mono ? 0.0 : (1.0 + (p.saturation / 100.0) + pSat).clamp(0.0, 2.5);
  if ((s - 1.0).abs() > 0.001) {
    const rw = 0.2126;
    const gw = 0.7152;
    const bw = 0.0722;
    final inv = 1.0 - s;
    m = _mulColorMatrix([
      rw * inv + s, gw * inv, bw * inv, 0, 0,
      rw * inv, gw * inv + s, bw * inv, 0, 0,
      rw * inv, gw * inv, bw * inv + s, 0, 0,
      0, 0, 0, 1, 0,
    ], m);
  }

  // Warmth
  final w = (p.warmth / 100.0) + pWarmth;
  if (w.abs() > 0.001 && !mono) {
    final rScale = (1.0 + w * 0.16).clamp(0.6, 1.4);
    final gScale = (1.0 + w * 0.03).clamp(0.8, 1.2);
    final bScale = (1.0 - w * 0.16).clamp(0.6, 1.4);
    m = _mulColorMatrix([
      rScale, 0, 0, 0, w * 10.0,
      0, gScale, 0, 0, 0,
      0, 0, bScale, 0, -w * 10.0,
      0, 0, 0, 1, 0,
    ], m);
  }

  // Matte Fade
  final fade = ((p.fade / 100.0) + pFade).clamp(0.0, 1.0);
  if (fade > 0.001) {
    final fScale = 1.0 - fade * 0.22;
    final fLift = fade * 34.0;
    m = _mulColorMatrix([
      fScale, 0, 0, 0, fLift,
      0, fScale, 0, 0, fLift,
      0, 0, fScale, 0, fLift,
      0, 0, 0, 1, 0,
    ], m);
  }

  return ColorFilter.matrix(m);
}

Widget buildEditedTransform({
  required Widget child,
  EditParams? edit,
}) {
  if (edit == null) return child;
  final deg = edit.rotateDeg % 360;
  final hasTilt = edit.tiltDeg.abs() > 0.01;
  final hasFlip = edit.flipH || edit.flipV;
  if (deg == 0 && !hasTilt && !hasFlip) return child;

  Widget current = child;
  if (hasFlip) {
    current = Transform.scale(
      scaleX: edit.flipH ? -1.0 : 1.0,
      scaleY: edit.flipV ? -1.0 : 1.0,
      child: current,
    );
  }
  if (deg != 0 || hasTilt) {
    final rad = (deg + edit.tiltDeg) * math.pi / 180.0;
    current = Transform.rotate(
      angle: rad,
      child: current,
    );
  }
  return current;
}

class EditedAssetImage extends StatelessWidget {
  final String url;
  final EditParams? edit;
  final BoxFit fit;
  final int? cacheWidth;
  final int? cacheHeight;
  final FilterQuality filterQuality;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  const EditedAssetImage({
    super.key,
    required this.url,
    this.edit,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.cacheHeight,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    Widget img = Image.network(
      url,
      fit: fit,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      filterQuality: filterQuality,
      gaplessPlayback: true,
      errorBuilder: errorBuilder,
    );

    final cf = buildEditColorFilter(edit);
    if (cf != null) {
      img = ColorFiltered(colorFilter: cf, child: img);
    }

    img = buildEditedTransform(child: img, edit: edit);

    final vig = edit?.vignette ?? 0;
    if (vig > 0.5) {
      final alpha = (vig / 100.0 * 0.72).clamp(0.0, 0.78);
      return Stack(
        fit: StackFit.passthrough,
        children: [
          img,
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.85,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: alpha),
                    ],
                    stops: const [0.48, 1.0],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return img;
  }
}
