import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const ink = Color(0xFF14213D);
const muted = Color(0xFF51607E);
const blue = Color(0xFF3A70E8);

/// Icons are decoded once and the widget instance is reused everywhere it
/// appears. v1.0.2 built a fresh SvgPicture for every icon of every row on
/// every build, which showed up as jank while scrolling and typing.
final Map<String, Widget> _iconCache = <String, Widget>{};

Widget svg(String data, double size) => _iconCache.putIfAbsent(
      '$size|$data',
      () => SvgPicture.string(data, width: size, height: size),
    );

/// Light translucent surface, no border.
///
/// v1.0.2 wrapped every one of these in a [BackdropFilter] blur. On a smooth
/// gradient backdrop the blur is almost invisible, but each one costs a
/// full-screen saveLayer plus blur pass. With a blurred card behind every list
/// row the app paid for dozens of those per frame: while scrolling, on every
/// keystroke in search, and again every time the keyboard inset changed.
/// A flat translucent fill over the same background looks the same and needs
/// no layer at all.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double opacity;

  /// Kept so call sites stay unchanged. No blur is drawn any more.
  final double blur;

  /// Draws the surface as if it were frosted over the app background: an
  /// opaque fill equal to what white-at-[opacity] looked like over the blurred
  /// gradient. Used where the surface sits over list content (dialogs and the
  /// sort menu), so the content behind does not read through the card.
  final bool frost;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;

  const Glass({
    super.key,
    required this.child,
    this.radius = 36,
    this.opacity = .34,
    this.blur = 20,
    this.frost = false,
    this.padding,
    this.height,
    this.width,
  });

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: width,
        padding: padding,
        decoration: BoxDecoration(
          color: frost
              ? Color.lerp(const Color(0xFFCFDDEE), Colors.white, opacity)
              : Colors.white.withOpacity(opacity),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0D3C5A8C),
                blurRadius: 4,
                offset: Offset(0, 1)),
          ],
        ),
        child: child,
      );
}

class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xFFCFDDEE)),
        child: Stack(children: [
          // The gradient never changes, so it is rasterised once instead of
          // being repainted behind the list on every frame.
          const Positioned.fill(child: RepaintBoundary(child: _Blobs())),
          Positioned.fill(child: child),
        ]),
      );
}

class _Blobs extends StatelessWidget {
  const _Blobs();

  @override
  Widget build(BuildContext context) => const Stack(children: [
        Positioned.fill(child: _Blob(Alignment(.7, -.55), Color(0xFFA9C4F5))),
        Positioned.fill(child: _Blob(Alignment(-.8, .1), Color(0xFFC9D8F7))),
        Positioned.fill(child: _Blob(Alignment(.7, .75), Color(0xFFB5D9EA))),
      ]);
}

class _Blob extends StatelessWidget {
  final Alignment at;
  final Color color;
  const _Blob(this.at, this.color);

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: at,
            radius: .6,
            colors: [color, color.withOpacity(0)],
            stops: const [0, 1],
          ),
        ),
      );
}
