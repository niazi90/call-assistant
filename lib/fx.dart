import 'dart:math';
import 'package:flutter/material.dart';

const ink = Color(0xFF3346A8);
const teal = Color(0xFF1B7F8C);
const gold = Color(0xFFFFD166);

/// Raised button that sinks when pressed
class Button3D extends StatefulWidget {
  const Button3D({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  State<Button3D> createState() => _Button3DState();
}

class _Button3DState extends State<Button3D> {
  bool down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) {
          setState(() => down = false);
          widget.onTap();
        },
        child: AnimatedContainer(
          duration: Duration(milliseconds: 90),
          margin: EdgeInsets.only(top: down ? 4 : 0, bottom: down ? 1 : 5),
          padding: EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [ink, teal]),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                  color: Color(0xFF1D2763), offset: Offset(0, down ? 1 : 5))
            ],
          ),
          child: Text(widget.label,
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ),
      );
}

/// The app icon in motion: floating tile, ringing rings when active
class Emblem extends StatefulWidget {
  const Emblem({super.key, required this.active});
  final bool active;
  @override
  State<Emblem> createState() => _EmblemState();
}

class _EmblemState extends State<Emblem> with SingleTickerProviderStateMixin {
  late final c =
      AnimationController(vsync: this, duration: Duration(seconds: 3))
        ..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 112,
        height: 112,
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final wave = sin(c.value * 2 * pi);
            return Stack(alignment: Alignment.center, children: [
              if (widget.active)
                Container(
                    width: 76 + 36 * c.value,
                    height: 76 + 36 * c.value,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: gold.withValues(alpha: 1 - c.value),
                            width: 2))),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.002)
                  ..rotateY(wave * 0.35),
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF5468D4), teal]),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black38,
                          blurRadius: 14,
                          offset: Offset(0, 8 + wave * 3))
                    ],
                  ),
                  child: Stack(children: [
                    Center(
                        child:
                            Icon(Icons.call, color: Colors.white, size: 40)),
                    Positioned(
                        right: 10,
                        top: 10,
                        child: Icon(Icons.nightlight_round,
                            color: gold, size: 20)),
                  ]),
                ),
              ),
            ]);
          },
        ),
      );
}

/// Cards slide and fade in
class Appear extends StatelessWidget {
  const Appear({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + index * 120),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, v, w) => Opacity(
            opacity: v,
            child: Transform.translate(
                offset: Offset(0, 30 * (1 - v)), child: w)),
      );
}
