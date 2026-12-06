import 'dart:math' as math;
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

const night = Color(0xff27223e);
const lavender = Color(0xffd6c7ff);
const coral = Color(0xffff735c);

enum Phase { approach, decide, pass, shoot, goal, saved }

class AttackDemo extends StatefulWidget {
  const AttackDemo({super.key});
  @override
  State<AttackDemo> createState() => _AttackDemoState();
}

class _AttackDemoState extends State<AttackDemo> {
  final game = AttackGame();
  @override
  void dispose() {
    game.phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: night,
    appBar: AppBar(
      backgroundColor: night,
      foregroundColor: Colors.white,
      title: const Text('GOAT   /   Pha bóng mẫu'),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                '78′    •    PHẢN CÔNG     /     BẠN LÀ SỐ 7',
                style: TextStyle(color: lavender, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              AspectRatio(
                aspectRatio: 360 / 396,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: GameWidget(game: game),
                ),
              ),
              const SizedBox(height: 18),
              ValueListenableBuilder(
                valueListenable: game.phase,
                builder: (context, phase, _) {
                  final (title, detail) = switch (phase) {
                    Phase.approach => (
                      'Tiến vào vòng cấm',
                      'Số 9 đang chạy bên cánh trái.',
                    ),
                    Phase.decide => (
                      'Chuyền hay sút?',
                      'Thủ môn đang khép góc gần.',
                    ),
                    Phase.pass => ('Căng ngang!', 'Số 9 băng vào đệm bóng.'),
                    Phase.shoot => ('Dứt điểm!', 'Số 7 nhắm góc gần.'),
                    Phase.goal => (
                      'Vào!  •  1–0',
                      'Bạn kiến tạo cho số 9 ghi bàn.',
                    ),
                    Phase.saved => (
                      'Cản phá!  •  0–0',
                      'Thủ môn bắt gọn cú sút của bạn.',
                    ),
                  };
                  Widget button(String label, Phase next, Color color) =>
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: night,
                          minimumSize: const Size(0, 52),
                          textStyle: const TextStyle(
                            fontSize: 18,
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: () => game.move(next),
                        child: Text(label),
                      );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        detail,
                        style: const TextStyle(
                          color: Color(0xffd4cde5),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (phase == Phase.decide)
                        Row(
                          children: [
                            Expanded(
                              child: button('Chuyền', Phase.pass, lavender),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: button('Sút', Phase.shoot, Colors.white),
                            ),
                          ],
                        ),
                      if (phase == Phase.goal || phase == Phase.saved)
                        button('Chơi lại', Phase.approach, lavender),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class AttackGame extends FlameGame {
  final phase = ValueNotifier(Phase.approach);
  double time = 0;
  void move(Phase next) {
    time = 0;
    phase.value = next;
  }

  @override
  void update(double dt) {
    super.update(dt);
    time += math.min(dt, .05);
    if (phase.value == Phase.approach && time >= 2) move(Phase.decide);
    if (phase.value == Phase.pass && time >= 1.7) move(Phase.goal);
    if (phase.value == Phase.shoot && time >= .85) move(Phase.saved);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    canvas.save();
    canvas.scale(size.x / 360, size.y / 396);
    final paint = Paint();
    const chalk = Color(0xffa3dac0);
    void rect(double x, double y, double w, double h, Color color) {
      canvas.drawRect(Rect.fromLTWH(x, y, w, h), paint..color = color);
    }

    void line(Offset a, Offset b, Color color, [double width = 2]) {
      canvas.drawLine(
        a,
        b,
        paint
          ..color = color
          ..strokeWidth = width,
      );
    }

    void dot(Offset p, double radius, Color color) {
      canvas.drawCircle(p, radius, paint..color = color);
    }

    for (int i = 0; i < 9; i++) {
      rect(
        0,
        i * 44,
        360,
        44,
        i.isEven ? const Color(0xff19765e) : const Color(0xff208268),
      );
    }
    for (final box in [
      const Rect.fromLTRB(14, 44, 346, 440),
      const Rect.fromLTRB(42, 44, 318, 203),
      const Rect.fromLTRB(104, 44, 256, 102),
    ]) {
      canvas.drawRect(
        box,
        Paint()
          ..color = chalk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    dot(const Offset(180, 151), 3, chalk);
    canvas.drawArc(
      const Rect.fromLTRB(100, 71, 260, 231),
      .71,
      1.72,
      false,
      Paint()
        ..color = chalk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    rect(136, 16, 88, 28, Colors.white);
    rect(139, 19, 82, 25, night);
    for (double x = 144; x < 222; x += 7) {
      rect(x, 19, 1, 25, chalk);
    }
    for (double y = 23; y < 44; y += 7) {
      rect(139, y, 82, 1, chalk);
    }
    final state = phase.value;
    final approach = state == Phase.approach ? time / 2 : 1.0;
    final passing = state == Phase.pass || state == Phase.goal;
    final shooting = state == Phase.shoot || state == Phase.saved;
    final t = state == Phase.goal || state == Phase.saved ? 2.0 : time;
    Offset mix(Offset a, Offset b, double u) =>
        Offset.lerp(a, b, u.clamp(0, 1))!;
    final me = mix(const Offset(305, 352), const Offset(264, 174), approach);
    final runner = mix(const Offset(70, 313), const Offset(90, 184), approach);
    final nine = passing
        ? mix(runner, const Offset(121, 130), t / .85)
        : runner;
    final keeper = mix(const Offset(180, 67), const Offset(206, 72), approach);
    final goalie = passing
        ? mix(keeper, const Offset(179, 72), (t - .7) / .7)
        : shooting
        ? mix(keeper, const Offset(219, 77), t / .6)
        : keeper;
    final origin =
        me + Offset(-9, -19 - 8 * math.sin(approach * math.pi * 6).abs());
    const touch = Offset(133, 115),
        net = Offset(148, 29),
        catchPoint = Offset(222, 90);
    var ball = origin;
    if (passing) {
      ball = t < .85
          ? mix(origin, touch, t / .85)
          : mix(touch, net, (t - .85) / .58);
      line(origin, t < .85 ? ball : touch, lavender, 3);
      if (t >= .85) line(touch, ball, Colors.white, 3);
    } else if (shooting) {
      ball = mix(origin, catchPoint, t / .6);
      line(origin, ball, Colors.white, 3);
    } else if (state == Phase.decide) {
      for (final end in [touch, catchPoint]) {
        for (double u = .1; u < 1; u += .1) {
          dot(mix(origin, end, u), 2, end == touch ? lavender : Colors.white);
        }
      }
    }
    void player(Offset p, String number, Color color) {
      dot(p + const Offset(0, 4), 16, const Color(0x660a1725));
      dot(p, 16, night);
      dot(p, 14, color);
      final label = TextPainter(
        text: TextSpan(
          text: number,
          style: const TextStyle(
            color: night,
            fontSize: 15,
            fontFamily: 'Nunito',
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, p - Offset(label.width / 2, label.height / 2));
      label.dispose();
    }

    player(
      mix(const Offset(188, 277), const Offset(186, 184), approach),
      '4',
      coral,
    );
    player(
      mix(const Offset(249, 376), const Offset(290, 227), approach),
      '5',
      coral,
    );
    player(goalie, '1', const Color(0xffffb948));
    player(nine, '9', lavender);
    dot(me, 20, Colors.white);
    player(me, '7', lavender);
    dot(ball, 8, night);
    dot(ball, 6, Colors.white);
    dot(ball, 2.5, night);
    canvas.restore();
  }
}
