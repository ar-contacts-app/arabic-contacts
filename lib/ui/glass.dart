import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const ink = Color(0xFF14213D);
const muted = Color(0xFF51607E);
const blue = Color(0xFF3A70E8);

Widget svg(String data, double size) =>
    SvgPicture.string(data, width: size, height: size);

/// Light translucent blurred surface, no border.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double opacity;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;
  const Glass({
    super.key,
    required this.child,
    this.radius = 36,
    this.opacity = .34,
    this.blur = 20,
    this.padding,
    this.height,
    this.width,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            height: height,
            width: width,
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(opacity),
              borderRadius: BorderRadius.circular(radius),
              boxShadow: const [
                BoxShadow(color: Color(0x0D3C5A8C), blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
            child: child,
          ),
        ),
      );
}

class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: Color(0xFFCFDDEE)),
        child: Stack(children: [
          const Positioned.fill(child: _Blob(Alignment(.7, -.55), Color(0xFFA9C4F5))),
          const Positioned.fill(child: _Blob(Alignment(-.8, .1), Color(0xFFC9D8F7))),
          const Positioned.fill(child: _Blob(Alignment(.7, .75), Color(0xFFB5D9EA))),
          Positioned.fill(child: child),
        ]),
      );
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
