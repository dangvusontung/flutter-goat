import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../src/rust/api.dart';

const names = [
  'An',
  'Đức',
  'Nam',
  'Bình',
  'Hải',
  'Huy',
  'Minh',
  'Khoa',
  'Duy',
  '★ Tùng',
  'Sơn',
  'Long',
  'Trung',
  'Đạt',
  'Phúc',
  'Lâm',
  'Vũ',
  'Hoàng',
  'Khôi',
  'Tú',
  'Quân',
  'Bảo',
];
const gold = Color(0xffffdb67), ink = Color(0xff102330);
String label(dynamic action) {
  if (action is Map) {
    final who = action['i'] == null ? '' : names[action['i']];
    return {
      'runTo': 'Chạy tới đây',
      'carryTo': 'Rê tới đây',
      'layTo': 'Nhả cho $who',
      'passTo': 'Chuyền → $who',
    }[action['type']]!;
  }
  const simple = {
    'run': 'Chạy sâu',
    'drop': 'Lùi hỗ trợ',
    'auto': 'Để AI xử lý',
    'shoot': 'Sút',
    'forward': 'Rê tiến',
    'retreat': 'Rê lùi',
    'up': 'Rê trái',
    'down': 'Rê phải',
  };
  if (simple.containsKey(action)) return simple[action]!;
  final key = action as String;
  return '${{'pass': 'Chuyền', 'lead': 'Chọc khe', 'wall': '1–2'}[key.substring(0, 4)]} · ${names[int.parse(key.substring(4))]}';
}

class PitchScreen extends StatefulWidget {
  const PitchScreen({super.key});
  @override
  State<PitchScreen> createState() => _PitchState();
}

class _PitchState extends State<PitchScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker ticker;
  Duration last = Duration.zero;
  List frames = [], bodies = [], options = [];
  Map? decision, previous;
  int id = 0, start = 0, seed = 42, speed = 30, inspect = 9;
  double cursor = 0;
  bool busy = false, playing = true, assist = false;
  Offset? point;
  String? error;
  int get end => start + frames.length - 1;
  bool get waiting =>
      frames.isNotEmpty && cursor == frames.length - 1 && decision != null;
  @override
  void initState() {
    super.initState();
    ticker = createTicker(tick)..start();
    request({'seed': seed});
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  void tick(Duration now) {
    final dt = (now - last).inMicroseconds / 1000000;
    last = now;
    if (busy || frames.isEmpty || error != null || !playing) return;
    if (cursor >= frames.length - 1) {
      if (assist && decision?['kind'] == 'ball') request({'pick': 'auto'});
      return;
    }
    final slow = previous != null && previous!['manual'] == true && cursor < 40;
    final rate = slow
        ? 1
        : frames[cursor.floor()]['dead'] > 0
        ? math.min(speed, 4)
        : speed;
    setState(
      () => cursor = math.min(
        frames.length - 1.0,
        cursor + math.min(dt, 0.05) * 5 * rate,
      ),
    );
  }

  Future<void> request(Map cmd) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = jsonDecode(
        await pitchRequest(
          command: jsonEncode({'id': id, 'tick': end, ...cmd}),
        ),
      );
      if (!mounted) return;
      if (cmd.containsKey('x')) {
        options = data;
        point = Offset(cmd['x'], cmd['y']);
        inspect = 9;
      } else {
        options = [];
        point = null;
        inspect = 9;
        playing = true;
        if (cmd.containsKey('undo')) {
          frames = previous!['frames'];
          start = previous!['start'];
          decision = previous!['decision'];
          cursor = frames.length - 1.0;
          previous = null;
          assist = false;
        } else if (cmd.containsKey('seed')) {
          id = data[0];
          final batch = data[1];
          frames = batch['frames'];
          decision = batch['decision'];
          bodies = batch['bodies'];
          start = 0;
          cursor = 0;
          previous = null;
        } else {
          previous = {
            'frames': frames,
            'start': start,
            'decision': decision,
            'manual': cmd['pick'] != 'auto',
          };
          start = end;
          frames = [frames.last, ...data['frames']];
          decision = data['decision'];
          cursor = 0;
        }
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void tap(Offset local, Size size, PitchPainter painter, bool infoOnly) {
    if (busy) return;
    final at = painter.inverse(local, size);
    int? hit;
    double best = 3;
    for (int i = 0; i < 22; i++) {
      final delta = (painter.position(i) - at).distance;
      if (delta < best) {
        hit = i;
        best = delta;
      }
    }
    hit ??= painter.nameHit(local, size);
    if (hit != null) {
      setState(() {
        inspect = hit!;
        point = null;
        options = [];
        if (!infoOnly &&
            waiting &&
            decision!['kind'] == 'ball' &&
            inspect != 9) {
          options = [
            'pass$inspect',
            'lead$inspect',
            'wall$inspect',
          ].where((k) => decision!['options'].contains(k)).toList();
        }
      });
    } else if (!infoOnly &&
        waiting &&
        at.dx >= 0 &&
        at.dx <= 105 &&
        at.dy >= 0 &&
        at.dy <= 68) {
      request({'x': at.dx.clamp(1.0, 104.0), 'y': at.dy.clamp(1.0, 67.0)});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (frames.isEmpty || error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error!),
                    TextButton(
                      onPressed: () => request({'seed': seed}),
                      child: const Text('Mở lại'),
                    ),
                  ],
                ),
        ),
      );
    }
    final j = cursor.floor(), k = start + j;
    final f = frames[j], next = frames[math.min(j + 1, frames.length - 1)];
    final painter = PitchPainter(
      f,
      next,
      cursor - j,
      bodies,
      point,
      options,
      inspect,
    );
    final clock =
        '${(k ~/ 300).toString().padLeft(2, "0")}:${(k ~/ 5 % 60).toString().padLeft(2, "0")}';
    final ball = decision?['kind'] == 'ball';
    final actions = !waiting
        ? []
        : options.isNotEmpty
        ? options
        : ball
        ? [if (decision!['options'].contains('shoot')) 'shoot', 'auto']
        : ['run', 'drop'];
    final body = bodies[inspect];
    return Scaffold(
      backgroundColor: ink,
      appBar: AppBar(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        toolbarHeight: 48,
        title: Text(
          '$clock   Lam ${k < 13500 ? "↑" : "↓"}  ${f["score"].join("–")}  San hô',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: 'Trận mới',
            icon: const Icon(Icons.refresh),
            onPressed: busy ? null : () => request({'seed': ++seed}),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Text(
              '${names[inspect]}  ·  #${inspect % 11 + 1}  ·  ${body[0]} cm  /  ${body[1]} kg',
              style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
            ),
            const Text(
              '▲ Hướng nhìn   ·   Chạm người xem thể hình   ·   Chụm để zoom',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
            Expanded(
              child: InteractiveViewer(
                maxScale: 4,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final size = c.biggest;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (e) =>
                          tap(e.localPosition, size, painter, false),
                      onLongPressStart: (e) =>
                          tap(e.localPosition, size, painter, true),
                      child: CustomPaint(size: size, painter: painter),
                    );
                  },
                ),
              ),
            ),
            Text(
              k == 27000 ? 'Hết trận' : f['caption'],
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            if (waiting)
              Text(
                point != null
                    ? 'Chạm chỗ khác để đổi đích'
                    : ball
                    ? 'Chạm khoảng trống để nhả, chuyền hoặc rê'
                    : 'Chạm sân để chọn điểm chạy',
                style: const TextStyle(color: gold),
              ),
            SizedBox(
              height: 52,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final a in actions)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: gold,
                            foregroundColor: ink,
                          ),
                          onPressed: busy ? null : () => request({'pick': a}),
                          child: Text(
                            a == 'shoot'
                                ? 'Sút · ${decision!["range"].round()} m'
                                : label(a),
                          ),
                        ),
                      ),
                    if (options.isNotEmpty)
                      IconButton(
                        color: Colors.white,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          options = [];
                          point = null;
                        }),
                      ),
                  ],
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  color: Colors.white,
                  tooltip: 'Phát / dừng',
                  onPressed: () => setState(() => playing = !playing),
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                ),
                TextButton(
                  onPressed: () => setState(
                    () => speed = switch (speed) {
                      1 => 4,
                      4 => 30,
                      30 => 60,
                      _ => 1,
                    },
                  ),
                  child: Text('$speed×', style: const TextStyle(color: gold)),
                ),
                IconButton(
                  color: Colors.white,
                  tooltip: 'Đến pha chọn',
                  onPressed: () => setState(() => cursor = frames.length - 1.0),
                  icon: const Icon(Icons.skip_next),
                ),
                IconButton(
                  color: Colors.white,
                  tooltip: 'Chọn lại pha trước',
                  onPressed: previous == null || busy
                      ? null
                      : () => request({'undo': true}),
                  icon: const Icon(Icons.undo),
                ),
                FilterChip(
                  label: const Text('AI bóng'),
                  selected: assist,
                  onSelected: (v) => setState(() {
                    assist = v;
                    playing = true;
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PitchPainter extends CustomPainter {
  PitchPainter(
    this.f,
    this.next,
    this.fraction,
    this.bodies,
    this.point,
    this.options,
    this.inspect,
  );
  final Map f, next;
  final double fraction;
  final List bodies, options;
  final Offset? point;
  final int inspect;
  final badges = <int, Rect>{};
  Offset position(int i) {
    Offset read(Map frame) => Offset(
      (frame['xy'][2 * i] as num).toDouble(),
      (frame['xy'][2 * i + 1] as num).toDouble(),
    );
    return Offset.lerp(read(f), read(next), next['reset'] ? 0 : fraction)!;
  }

  double scale(Size s) => math.min(s.width / 74, s.height / 113);
  Offset screen(Offset p, Size s) =>
      s.center(Offset.zero) + Offset(p.dy - 34, 52.5 - p.dx) * scale(s);
  Offset inverse(Offset p, Size s) {
    final d = (p - s.center(Offset.zero)) / scale(s);
    return Offset(52.5 - d.dy, 34 + d.dx);
  }

  int? nameHit(Offset p, Size size) {
    for (final e in badges.entries) {
      if (e.value.contains(p)) return e.key;
    }
    return null;
  }

  @override
  void paint(Canvas c, Size s) {
    final z = scale(s);
    Offset xy(double x, double y) => screen(Offset(x, y), s);
    Offset at(int i) => screen(position(i), s);
    final line = Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = z * .18;
    Paint fill(Color color) => Paint()..color = color;
    Rect box(double x, double y, double a, double b) =>
        Rect.fromPoints(xy(x, y), xy(a, b));
    for (int i = 0; i < 14; i++) {
      c.drawRect(
        box(i * 7.5, 0, (i + 1) * 7.5, 68),
        fill(i.isEven ? const Color(0xff226a50) : const Color(0xff287657)),
      );
    }
    c.drawRect(box(0, 0, 105, 68), line);
    c.drawLine(xy(52.5, 0), xy(52.5, 68), line);
    c.drawCircle(xy(52.5, 34), 9.15 * z, line);
    for (final x in [0.0, 105.0]) {
      final d = x == 0 ? 1 : -1;
      c.drawRect(box(x, 13.84, x + d * 16.5, 54.16), line);
      c.drawRect(box(x, 24.84, x + d * 5.5, 43.16), line);
      c.drawRect(box(x, 30.34, x - d * 2, 37.66), line);
    }
    if (point != null) {
      final dest = screen(point!, s);
      line
        ..color = gold
        ..strokeWidth = z * .42;
      c.drawLine(at(9), dest, line);
      c.drawCircle(dest, 1.5 * z, line);
      for (final a in options.whereType<Map>()) {
        if (a['i'] == null) continue;
        final from = at(a['i']);
        for (int i = 0; i < 12; i += 2) {
          c.drawLine(
            Offset.lerp(from, dest, i / 12)!,
            Offset.lerp(from, dest, (i + 1) / 12)!,
            line,
          );
        }
      }
    } else if (options.isNotEmpty && inspect != 9) {
      c.drawLine(at(9), at(inspect), line..color = gold);
    }
    TextPainter text(String t, double size, Color color) => TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final occupied = <Rect>[];
    for (int i = 0; i < 22; i++) {
      final p = at(i), h = bodies[i][0] as int, w = bodies[i][1] as int;
      final r = z * (1.38 + (w - 63) * .018 + (h - 168) * .006);
      final color = i == 0
          ? gold
          : i == 11
          ? const Color(0xffbc9fff)
          : i < 11
          ? const Color(0xff77c5ff)
          : const Color(0xffff897c);
      occupied.add(Rect.fromCircle(center: p, radius: r + z * .9));
      c.drawCircle(p, r + z * .2, fill(ink));
      c.drawCircle(p, r, fill(color));
      if (i == 9 || inspect == i) {
        c.drawCircle(
          p,
          r + z * .48,
          line
            ..color = gold
            ..strokeWidth = z * .32,
        );
      }
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(f['head'][i] * math.pi / 180);
      final arrow = Path()
        ..moveTo(-z * .92, -r * .86)
        ..lineTo(0, -r - z * 1.35)
        ..lineTo(z * .92, -r * .86)
        ..close();
      c.drawPath(arrow, fill(i == 9 ? gold : Colors.white));
      c.drawPath(
        arrow,
        line
          ..color = ink
          ..strokeWidth = .17 * z,
      );
      c.restore();
      final number = text('${i % 11 + 1}', z * 1.75, ink);
      number.paint(c, p - Offset(number.width / 2, number.height / 2));
    }
    final ball =
        at(22) + (f['owner'] == null ? Offset.zero : Offset(z * 1.8, 0));
    c.drawCircle(ball, z * .91, fill(ink));
    c.drawCircle(ball, z * .68, fill(Colors.white));
    badges.clear();
    for (final i in {9, inspect, ...List.generate(22, (i) => i)}) {
      final p = at(i),
          t = text(names[i], z * 1.85, i == 9 ? ink : Colors.white);
      final w = t.width + z, h = t.height;
      Rect? rect;
      for (final delta in [
        Offset(0, z * 3.2 + h / 2),
        Offset(0, -z * 3.2 - h / 2),
        Offset(w / 2 + 3 * z, 0),
        Offset(-w / 2 - 3 * z, 0),
      ]) {
        final b = Rect.fromCenter(center: p + delta, width: w, height: h);
        if (b.left >= 0 &&
            b.right <= s.width &&
            b.top >= 0 &&
            b.bottom <= s.height &&
            !occupied.any(b.overlaps)) {
          rect = b;
          break;
        }
      }
      if (rect == null) continue;
      badges[i] = rect;
      occupied.add(rect);
      c.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(z * .4)),
        fill(i == 9 ? gold : ink),
      );
      t.paint(c, rect.topLeft + Offset(z * .5, 0));
    }
  }

  @override
  bool shouldRepaint(PitchPainter oldDelegate) => true;
}
