import 'package:flame/game.dart';
import 'package:flutter/material.dart';

/// Highlights the region reported by Rust. No individual coordinates are known.
class LivePitch extends StatelessWidget {
  const LivePitch({super.key, required this.zone, required this.situation});
  final int zone;
  final String situation;

  @override
  Widget build(BuildContext context) {
    if (zone < 0 || zone > 4) return const SizedBox.shrink();
    final label = switch (situation) {
      'ball' => 'On the ball',
      'movement' => 'Off the ball',
      'defend' => 'Defending',
      'clash' => 'Confrontation',
      _ => 'Live play',
    };
    return Column(
      children: [
        Text(
          '$label   ·   Our attack →',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 112,
          width: 290,
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              image: true,
              label: 'Pitch zone ${zone + 1} of 5 from left to right',
              child: IgnorePointer(
                child: GameWidget<_Pitch>.controlled(
                  key: ValueKey((zone, situation)),
                  gameFactory: () => _Pitch(zone, situation == 'defend'),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Pitch extends FlameGame {
  _Pitch(this.zone, this.defending);
  final int zone;
  final bool defending;
  double elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    elapsed += dt;
    if (elapsed >= .32) pauseEngine();
  }

  @override
  Color backgroundColor() => const Color(0xff103e37);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final w = size.x - 16;
    final h = size.y - 16;
    if (w <= 0 || h <= 0) return;
    canvas.save();
    canvas.translate(8, 8);
    final fill = Paint()..color = const Color(0xff175147);
    for (int i = 0; i < 10; i += 2) {
      canvas.drawRect(Rect.fromLTWH(i * w / 10, 0, w / 10, h), fill);
    }
    final accent = defending
        ? const Color(0xffffad76)
        : const Color(0xffdcff80);
    const edges = [0.0, .16, .4, .6, .84, 1.0];
    final box = zone == 0 || zone == 4;
    final region = Rect.fromLTRB(
      w * edges[zone],
      box ? h * .19 : 0,
      w * edges[zone + 1],
      box ? h * .81 : h,
    );
    canvas.drawRect(region, fill..color = accent.withValues(alpha: .37));
    final line = Paint()
      ..color = const Color(0xffb1dacc)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), line);
    canvas.drawLine(Offset(w / 2, 0), Offset(w / 2, h), line);
    canvas.drawCircle(Offset(w / 2, h / 2), h * .15, line);
    for (final right in [false, true]) {
      for (final (depth, height) in [(.16, .62), (.055, .28)]) {
        canvas.drawRect(
          Rect.fromLTWH(
            right ? w * (1 - depth) : 0,
            h * (1 - height) / 2,
            w * depth,
            h * height,
          ),
          line,
        );
      }
      canvas.drawRect(Rect.fromLTWH(right ? w : -5, h * .43, 5, h * .14), line);
    }
    canvas.drawRect(
      region,
      line
        ..color = accent
        ..strokeWidth = 2,
    );
    final t = (elapsed / .32).clamp(0.0, 1.0);
    canvas.drawCircle(
      region.center,
      6 + 9 * t,
      line..color = accent.withValues(alpha: 1 - t),
    );
    canvas.drawCircle(region.center, 6, fill..color = const Color(0xff103e37));
    canvas.drawCircle(region.center, 4, fill..color = accent);
    canvas.restore();
  }
}
