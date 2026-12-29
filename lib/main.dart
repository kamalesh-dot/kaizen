import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'design.dart';

void main() => runApp(MaterialApp(
      title: 'Kaizen',
      debugShowCheckedModeBanner: false,
      theme: T.theme(Brightness.light),
      darkTheme: T.theme(Brightness.dark),
      home: const Today(),
    ));

class Item {
  Item(this.name, this.habit, [this.done = false]);
  final String name;
  final bool habit;
  bool done;
}

class Today extends StatefulWidget {
  const Today({super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  // Sample data, kept in memory only.
  final items = [
    Item('Drink 2 litres of water', true, true),
    Item('Read 20 pages', true),
    Item('30 minute walk', true),
    Item('Finish study notes', false),
    Item('Review this month’s spending', false),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final done = items.where((i) => i.done).length;
    final score = done / items.length;
    final now = DateTime.now();
    final hello = now.hour < 12 ? 'Good morning' : now.hour < 17 ? 'Good afternoon' : 'Good evening';

    Widget section(String title, bool habit) => Tilt(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: text.titleMedium),
            for (final i in items.where((i) => i.habit == habit))
              CheckRow(i, () {
                HapticFeedback.lightImpact();
                setState(() => i.done = !i.done);
              }),
          ]),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(T.l), children: [
          Text(hello, style: text.headlineMedium),
          Text(MaterialLocalizations.of(context).formatFullDate(now), style: text.bodyMedium),
          const SizedBox(height: T.xl),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: score),
              duration: T.motion(context, T.slow),
              curve: T.curve,
              builder: (context, v, _) => RepaintBoundary(
                child: CustomPaint(
                  size: const Size.square(260),
                  painter: Ring(v),
                  child: SizedBox.square(
                    dimension: 260,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${(v * 100).round()}', style: text.displayLarge),
                      Text('Today’s score', style: text.labelMedium),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: T.xl),
          section('Habits', true),
          const SizedBox(height: T.m),
          section('Important tasks', false),
        ]),
      ),
    );
  }
}

/// Layered ring: stacked offset arcs give it physical depth.
class Ring extends CustomPainter {
  Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final arc = r.deflate(20);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 24
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc.shift(const Offset(0, 10)), 0, 2 * pi, false, p(C.black.withAlpha(60)));
    canvas.drawArc(arc, 0, 2 * pi, false, p(C.silver));
    if (v <= 0) return;
    for (var d = 8; d >= 0; d -= 2) {
      canvas.drawArc(arc.shift(Offset(0, d.toDouble())), -pi / 2, 2 * pi * v, false,
          p(d == 0 ? C.lime : C.slate));
    }
  }

  @override
  bool shouldRepaint(Ring old) => old.v != v;
}

/// Floating card that leans back slightly while pressed.
class Tilt extends StatefulWidget {
  const Tilt({super.key, required this.child});
  final Widget child;
  @override
  State<Tilt> createState() => _TiltState();
}

class _TiltState extends State<Tilt> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => setState(() => down = true),
        onPointerUp: (_) => setState(() => down = false),
        onPointerCancel: (_) => setState(() => down = false),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: down ? 1 : 0),
          duration: T.motion(context, T.fast),
          builder: (context, t, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateX(-0.025 * t),
            child: Container(
              padding: const EdgeInsets.all(T.l),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(T.radius),
                boxShadow: [
                  BoxShadow(color: C.black.withAlpha(50), blurRadius: 24 - 14 * t, offset: Offset(0, 12 - 8 * t)),
                ],
              ),
              child: child,
            ),
          ),
          child: widget.child,
        ),
      );
}

class CheckRow extends StatelessWidget {
  const CheckRow(this.item, this.onTap, {super.key});
  final Item item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium!;
    return Semantics(
      checked: item.done,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: T.s + 4),
          child: Row(children: [
            AnimatedContainer(
              duration: T.motion(context, T.slow),
              curve: T.spring,
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: item.done ? C.lime : C.ivory,
                borderRadius: BorderRadius.circular(item.done ? 14 : 8),
                border: Border.all(color: C.black, width: 2),
              ),
              child: item.done ? const Icon(Icons.check, size: 18, color: C.black) : null,
            ),
            const SizedBox(width: T.m),
            Expanded(
              child: Text(item.name,
                  style: style.copyWith(decoration: item.done ? TextDecoration.lineThrough : null)),
            ),
          ]),
        ),
      ),
    );
  }
}
