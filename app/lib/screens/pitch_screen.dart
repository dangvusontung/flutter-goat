import 'dart:convert';
import '../pitch_log.dart';
import 'dart:developer' show TimelineTask;
import 'pitch_report.dart';
import 'pitch_action_button.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../src/rust/api.dart';
import '../main.dart' show saveSlotPath;

const gold = Color(0xffffdb67), ink = Color(0xff102330);
String label(dynamic action, List<String> names) {
  if (action is Map) {
    final who = action['i'] == null ? '' : names[action['i']];
    return {
      'runTo': 'Chạy tới đây',
      'carryTo': 'Rê tới đây',
      'layTo': 'Nhả cho $who',
      'curlTo': 'Xoáy trái → $who',
      'bendTo': 'Xoáy phải → $who',
      'groundToFeet': 'Chuyền sệt → $who',
      'loftToFeet': 'Chuyền bổng → $who',
      'passTo': action['ahead'] == true
          ? 'Chọc khe sệt → $who'
          : 'Chuyền sệt tới điểm hẹn → $who',
      'loftThrough': 'Chọc khe bổng → $who',
    }[action['type']]!;
  }
  const simple = {
    'press': 'Áp sát bóng',
    'offsideTrap': 'Dâng hàng thủ bẫy việt vị',
    'cover': 'Lùi thủ ép góc',
    'tackle': 'Tắc bóng',
    'slide': 'Xoạc bóng',
    'hold': 'Giữ vị trí',
    'runBeyond': 'Chạy vượt bóng',
    'support': 'Lùi làm điểm chuyền',
    'wide': 'Dạt ra biên',
    'run': 'Chạy sâu',
    'drop': 'Lùi hỗ trợ',
    'auto': 'Để AI xử lý',
    'shoot': 'Sút',
    'takeOn': 'Qua người',
    'feint': 'Đảo chân qua người',
    'forward': 'Rê tiến',
    'retreat': 'Rê lùi',
    'up': 'Rê trái',
    'down': 'Rê phải',
  };
  if (simple.containsKey(action)) return simple[action]!;
  final key = action as String;
  if (key.startsWith('cross'))
    return 'Căng ngang · ${names[int.parse(key.substring(5))]}';
  return '${{'pass': 'Chuyền', 'lead': 'Chọc khe', 'wall': '1–2', 'curl': 'Xoáy trái', 'bend': 'Xoáy phải'}[key.substring(0, 4)]} · ${names[int.parse(key.substring(4))]}';
}

class PitchScreen extends StatefulWidget {
  const PitchScreen({super.key, this.training = false});
  final bool training;
  @override
  State<PitchScreen> createState() => _PitchState();
}

class _PitchState extends State<PitchScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker ticker;
  Duration last = Duration.zero;
  List<String> names = [];
  List ratings = [];
  List frames = [], bodies = [], options = [];
  Map? decision, previous;
  int id = 0, start = 0, seed = 42, speed = 1, inspect = 9;
  static const scenarios = {
    'career': 'Đội hình hiện tại',
    'strongWeak': 'Mạnh gặp yếu',
    'strongStrong': 'Mạnh gặp mạnh',
  };
  static const roles = {
    'forward': 'Tiền đạo',
    'midfielder': 'Tiền vệ',
    'defender': 'Hậu vệ',
  };
  static const wideModes = {
    'central': 'Số 6 · Mất bóng ở trung lộ',
    'defend': '3 đánh 2 · Phòng ngự',
    'attackPress': '3 đánh 2 · Công gặp áp sát',
    'attackCover': '3 đánh 2 · Công gặp ép góc',
  };
  String? wideMode;
  bool finished = false;
  bool experimental = false;
  bool prefetching = false;
  bool pauseForSubstitution = false;
  TimelineTask? pickTiming;
  int firstPickTick = 0;
  int sequence = 0;
  int pickSequence = 0;
  Stopwatch? pickWatch;
  bool reverseView = false;
  String? terminal;
  Map? report;
  List? restart;
  String role = 'forward';
  int controlled = 9;
  String scenario = 'career';
  double cursor = 0;
  double trainingSeconds = 0;
  bool trainingExpired = false;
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
    pickTiming?.finish(arguments: {'result': 'screen closed'});
    ticker.dispose();
    super.dispose();
  }

  void tick(Duration now) {
    final dt = (now - last).inMicroseconds / 1000000;
    last = now;
    if ((busy && !prefetching) || frames.isEmpty || error != null || !playing)
      return;
    if (cursor >= frames.length - 1) {
      if (pauseForSubstitution && restart != null) {
        setState(() {
          playing = false;
          pauseForSubstitution = false;
        });
        return;
      }
      if ((widget.training || experimental) && !finished && decision == null)
        request({'continue': true});
      if (assist && decision?['kind'] == 'ball') request({'pick': 'auto'});
      return;
    }
    if (widget.training && !busy) {
      trainingSeconds += dt.clamp(0.0, 0.25);
      if (trainingSeconds >= 90) {
        setState(() {
          trainingExpired = true;
          playing = false;
        });
        pitchLog("training_time_limit", {
          "session": id,
          "tick": start + cursor.floor(),
        });
        return;
      }
    }
    final slow =
        previous != null &&
        previous!['manual'] == true &&
        start + cursor < previous!['decisionTick'] + 40;
    final rate = !widget.training
        ? 1
        : slow
        ? 1
        : frames[cursor.floor()]['dead'] > 0
        ? math.min(speed, 4)
        : speed;
    if (experimental &&
        !busy &&
        !finished &&
        decision == null &&
        restart == null &&
        frames.length - 1 - cursor <= math.min(25, math.max(2, rate * 1.25))) {
      request({'continue': true}, prefetch: true);
    }
    setState(
      () => cursor = math.min(
        frames.length - 1.0,
        cursor + math.min(dt, 0.05) * 5 * rate,
      ),
    );
  }

  Future<void> request(Map cmd, {bool prefetch = false}) async {
    if (busy) return;
    final seq = ++sequence;
    final operation = cmd.keys.first;
    final timer = Stopwatch()..start();
    final fromTick = end;
    if (operation != 'continue') {
      pitchLog('request', {
        'seq': seq,
        'session': id,
        'tick': fromTick,
        'op': operation,
        if (operation == 'seed') ...{
          'seed': seed,
          'training': widget.training,
          'clockScale': widget.training ? 1 : 30,
          'playbackRate': widget.training ? speed : 1,
          'mode': wideMode,
          'engine': experimental ? 2 : 1,
          'scenario': scenario,
        },
        if (operation == 'pick') 'pick': cmd['pick'],
      });
    }
    if (cmd.containsKey('pick')) {
      pickSequence = seq;
      pickWatch = timer;
      pickTiming?.finish(arguments: {'result': 'superseded'});
      firstPickTick = end + 1;
      pickTiming = TimelineTask()..start('GOAT pick to first frame');
    } else if (cmd.containsKey('seed') || cmd.containsKey('undo')) {
      pickTiming?.finish(arguments: {'result': 'cancelled'});
      pickTiming = null;
    }
    setState(() {
      busy = true;
      prefetching = prefetch;
      error = null;
    });
    try {
      if (cmd.containsKey('seed')) {
        pauseForSubstitution = false;
        trainingSeconds = 0;
        trainingExpired = false;
        cmd['training'] = widget.training;
        cmd['mobileRules'] = true;
        if (!widget.training) cmd['shortClock'] = true;
        if (experimental) cmd['engineVersion'] = 2;
        cmd['role'] = role;
        if (wideMode != null) cmd['wideMode'] = wideMode;
        cmd['scenario'] = scenario;
        if (scenario == 'career') cmd['savePath'] = await saveSlotPath();
      }
      final bridgeTimer = Stopwatch()..start();
      final data = jsonDecode(
        await pitchRequest(
          command: jsonEncode({'id': id, 'tick': end, ...cmd}),
        ),
      );
      if (!mounted) return;
      bridgeTimer.stop();
      final batch = operation == 'seed' ? data[1] : data;
      final incidents = batch is Map ? batch['events'] as List? : null;
      if (operation != 'continue' ||
          bridgeTimer.elapsedMilliseconds >= 100 ||
          (incidents?.isNotEmpty ?? false) ||
          (batch is Map &&
              (batch['decision'] != null ||
                  batch['restart'] != null ||
                  batch['finished'] == true))) {
        pitchLog('reply', {
          'seq': seq,
          'session': operation == 'seed' ? data[0] : id,
          'op': operation,
          'fromTick': fromTick,
          'bridgeMs': bridgeTimer.elapsedMilliseconds,
          if (batch is Map) ...{
            'endTick': batch['endTick'],
            'frames': (batch['frames'] as List?)?.length,
            'decision': batch['decision']?['kind'],
            'restart': batch['restart'],
            'terminal': batch['terminal'],
            if (incidents != null && incidents.isNotEmpty)
              'incidents': [
                for (final e in incidents.take(12))
                  {'tick': e['k'], 'kind': e['kind']},
              ],
            if (incidents != null && incidents.length > 12)
              'incidentCount': incidents.length,
          },
        });
      }
      if (cmd.containsKey('x')) {
        options = List.of(data);
        point = options.isEmpty ? null : Offset(cmd['x'], cmd['y']);
        inspect = controlled;
      } else {
        options = [];
        point = null;
        inspect = controlled;
        if (!prefetch) playing = true;
        if (cmd.containsKey('undo')) {
          finished = false;
          terminal = null;
          report = null;
          names = List<String>.from(previous!["names"]);
          ratings = List.of(previous!["ratings"]);
          restart = previous!["restart"];
          frames = previous!['frames'];
          start = previous!['start'];
          decision = previous!['decision'];
          cursor = frames.length - 1.0;
          previous = null;
          assist = false;
        } else if (cmd.containsKey('seed')) {
          report = null;
          id = data[0];
          names = List<String>.from(data[2]);
          ratings = data[3];
          controlled = data[4];
          inspect = controlled;
          names[controlled] = '★ ${names[controlled]}';
          final batch = data[1];
          terminal = batch["terminal"];
          restart = batch["restart"];
          finished = batch['finished'] == true;
          frames = batch['frames'];
          decision = batch['decision'];
          bodies = batch['bodies'];
          start = 0;
          cursor = 0;
          previous = null;
        } else {
          if (cmd['continue'] != true) {
            previous = {
              'frames': frames,
              'start': start,
              'decision': decision,
              'manual': cmd['pick'] != 'auto',
              'decisionTick': end,
              'names': List<String>.of(names),
              'ratings': List.of(ratings),
              'restart': restart,
            };
          }
          terminal = data["terminal"];
          restart = data["restart"];
          finished = data['finished'] == true;
          final retained = prefetch ? cursor.floor() : frames.length - 1;
          start += retained;
          frames = [...frames.skip(retained), ...data['frames']];
          decision = data['decision'];
          cursor = prefetch ? cursor - retained : 0;
          if (experimental && cmd.containsKey('pick') && frames.length > 1)
            cursor = 1;
          if (experimental && end != data['endTick'])
            throw StateError('Stale session cursor');
        }
      }
      await saveFinalReport();
    } catch (e) {
      pickTiming?.finish(arguments: {'result': 'error'});
      pickTiming = null;
      error = e.toString();
      pitchLog('error', {
        'seq': seq,
        'session': id,
        'tick': end,
        'op': operation,
        'error': error,
      });
      if (experimental && error!.contains('Stale session')) {
        try {
          final current = jsonDecode(
            await pitchRequest(command: jsonEncode({'id': id, 'sync': true})),
          );
          if (!mounted) return;
          frames = current['frames'];
          start = current['endTick'];
          pitchLog('resync', {'seq': seq, 'session': id, 'tick': start});
          finished = current['finished'];
          decision = current['decision'];
          terminal = current['terminal'];
          restart = current['restart'];
          names = List<String>.from(current['names']);
          names[controlled] = '★ ' + names[controlled];
          ratings = current['ratings'];
          report = null;
          await saveFinalReport();
          cursor = 0;
          previous = null;
          options = [];
          error = null;
        } catch (_) {
          // A replacement session requires the existing reopen control.
        }
      }
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          prefetching = false;
        });
    }
  }

  Future<void> saveFinalReport() async {
    if (experimental &&
        finished &&
        terminal != "abandoned" &&
        !widget.training &&
        report == null) {
      report = jsonDecode(
        await pitchRequest(
          command: jsonEncode({
            'id': id,
            'tick': end,
            'saveReport': true,
            'historyDir': await historyDir(),
          }),
        ),
      );
    }
  }

  Future<void> substitute() async {
    if (busy || restart == null) return;
    setState(() => busy = true);
    try {
      final team = inspect ~/ 11;
      final bench =
          jsonDecode(
                await pitchRequest(
                  command: jsonEncode({'id': id, 'tick': end, 'bench': team}),
                ),
              )
              as List;
      if (!mounted) return;
      final incoming = await showDialog<Map>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('Replace ' + names[inspect]),
          children: [
            for (final entry in bench)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, entry),
                child: Text(entry['name']),
              ),
          ],
        ),
      );
      if (incoming == null || !mounted) return;
      final sub = jsonDecode(
        await pitchRequest(
          command: jsonEncode({
            'id': id,
            'tick': end,
            'substitute': inspect,
            'reserve': incoming['id'],
          }),
        ),
      );
      previous = {
        'frames': frames,
        'start': start,
        'decision': decision,
        'names': List<String>.of(names),
        'ratings': List.of(ratings),
        'manual': true,
        'decisionTick': end,
        'restart': restart,
      };
      names[inspect] = (inspect == controlled ? '★ ' : '') + sub['name'];
      ratings[inspect] = sub['ratings'];
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String> historyDir() async => (await saveSlotPath()) + '.pitch';
  Future<void> history() async {
    final dir = await historyDir();
    final ids =
        jsonDecode(
              await pitchRequest(
                command: jsonEncode({'listReports': true, 'historyDir': dir}),
              ),
            )
            as List;
    if (!mounted) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Match history'),
        children: ids.isEmpty
            ? [const ListTile(title: Text('No completed matches'))]
            : [
                for (final id in ids)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, id),
                    child: Text(id),
                  ),
              ],
      ),
    );
    if (selected == null) return;
    final saved = jsonDecode(
      await pitchRequest(
        command: jsonEncode({'loadReport': selected, 'historyDir': dir}),
      ),
    );
    if (mounted)
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PitchReport(saved)),
      );
  }

  void tap(Offset local, Size size, PitchPainter painter, bool infoOnly) {
    if (busy) return;
    final at = painter.inverse(local, size);
    int? hit;
    double best = 3;
    for (int i = 0; i < 22; i++) {
      if (!painter.onPitch(i)) continue;
      final delta = (painter.position(i) - at).distance;
      if (delta < best) {
        hit = i;
        best = delta;
      }
    }
    hit ??= painter.nameHit(local, size);
    if (!infoOnly && waiting && hit != controlled) {
      if (decision!['kind'] == 'ball' &&
          hit != null &&
          hit ~/ 11 == controlled ~/ 11) {
        final receiver = hit;
        final legal = decision!['options'] as List;
        setState(() {
          inspect = receiver;
          point = legal.contains('pass$receiver')
              ? painter.position(receiver)
              : null;
          options = [
            for (final key in ['pass$receiver', 'lead$receiver'])
              if (legal.contains(key)) key,
          ];
        });
        return;
      }
      if (at.dx >= 0 && at.dx <= 105 && at.dy >= 0 && at.dy <= 68) {
        request({'x': at.dx, 'y': at.dy});
        return;
      }
    }
    if (hit != null) {
      setState(() {
        inspect = hit!;
        point = null;
        options = [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (trainingExpired) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hết lượt tập')),
        body: Center(
          child: FilledButton(
            onPressed: busy ? null : () => request({'seed': seed}),
            child: const Text('Tập lại · 90 giây'),
          ),
        ),
      );
    }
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
    final timing = pickTiming;
    if (timing != null && k >= firstPickTick) {
      pickTiming = null;
      final watch = pickWatch;
      final seq = pickSequence;
      final session = id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        timing.finish(arguments: {'result': 'rendered', 'tick': k});
        pitchLog('pick_frame', {
          'session': session,
          'seq': seq,
          'tick': k,
          'elapsedMs': watch?.elapsedMilliseconds,
        });
      });
    }
    final f = frames[j], next = frames[math.min(j + 1, frames.length - 1)];
    final painter = PitchPainter(
      f,
      next,
      cursor - j,
      bodies,
      names,
      controlled,
      waiting ? decision!['vision'] : null,
      point,
      options,
      inspect,
      wideMode != null && wideMode != 'central',
      reverseView && wideMode == 'central',
    );
    final periodClock = f['clock'];
    final clockTick = periodClock == null
        ? k
        : (periodClock[0] - 1) * 13500 + periodClock[1];
    final clock = periodClock != null && periodClock[1] >= 13500
        ? (periodClock[0] * 45).toString() +
              '+' +
              ((periodClock[1] - 13500) ~/ 300).toString() +
              '′'
        : '${(clockTick ~/ 300).toString().padLeft(2, "0")}:${(clockTick ~/ 5 % 60).toString().padLeft(2, "0")}';
    final ball = decision?['kind'] == 'ball';
    final actions = !waiting
        ? []
        : ball
        ? [
            ...(decision!['options'] as List).whereType<String>().where(
              (key) => key.startsWith('lead') || key.startsWith('cross'),
            ),
            for (final key in ['feint', 'takeOn', 'shoot', 'auto'])
              if (decision!['options'].contains(key)) key,
          ]
        : decision!['options'] as List;
    final pointActions = List<dynamic>.filled(5, null);
    if (waiting &&
        point != null &&
        inspect != controlled &&
        options.isNotEmpty) {
      pointActions[0] = 'pass$inspect';
      if (options.contains('lead$inspect'))
        pointActions.fillRange(1, 5, 'lead$inspect');
    }
    final showPointMenu =
        waiting &&
        !busy &&
        point != null &&
        options.isNotEmpty &&
        inspect == controlled;
    final gestureLabels = [
      for (final a in pointActions) a == null ? null : label(a, names),
    ];
    final stats = ratings[inspect];
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '$clock   Lam ${widget.training || (periodClock == null ? k < 13500 : periodClock[0] == 1) ? "↑" : "↓"}  ${f["score"].join("–")}  San hô',
          style: theme.textTheme.bodySmall,
        ),
        actions: [
          if (wideMode == "central")
            IconButton(
              tooltip: "Switch team perspective",
              icon: const Icon(Icons.flip_camera_android),
              onPressed: () => setState(() => reverseView = !reverseView),
            ),
          PopupMenuButton<String>(
            enabled: !busy,
            tooltip: "Match options",
            onSelected: (value) {
              if (value == "history") {
                history();
              } else if (value == "subWindow") {
                setState(() => pauseForSubstitution = !pauseForSubstitution);
              } else {
                experimental = value == "v2";
                if (!experimental && wideMode == 'central') wideMode = null;
                request({"seed": seed});
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: "v2", child: Text("11v11 preview")),
              const PopupMenuItem(value: "legacy", child: Text("Legacy pitch")),
              const PopupMenuItem(
                value: "history",
                child: Text("Match history"),
              ),
              if (experimental && !widget.training && !finished)
                CheckedPopupMenuItem(
                  value: "subWindow",
                  checked: pauseForSubstitution,
                  child: const Text("Pause for substitution"),
                ),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: widget.training
                ? 'Chọn bài tập và phía chơi'
                : 'Chọn vị trí để bắt đầu trận',
            enabled: !busy,
            initialValue: wideMode ?? role,
            icon: const Icon(Icons.person_pin_circle),
            onSelected: (value) {
              wideMode = wideModes.containsKey(value) ? value : null;
              if (wideMode == null) role = value;
              if (value == 'central') experimental = true;
              request({'seed': seed});
            },
            itemBuilder: (_) => [
              for (final entry in [
                ...roles.entries,
                if (widget.training) ...wideModes.entries,
              ])
                CheckedPopupMenuItem(
                  value: entry.key,
                  checked: entry.key == (wideMode ?? role),
                  child: Text(entry.value),
                ),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'Chọn đội hình để bắt đầu trận',
            enabled: !busy,
            initialValue: scenario,
            icon: const Icon(Icons.groups),
            onSelected: (value) {
              scenario = value;
              request({'seed': seed});
            },
            itemBuilder: (_) => [
              for (final entry in scenarios.entries)
                CheckedPopupMenuItem(
                  value: entry.key,
                  checked: entry.key == scenario,
                  child: Text(entry.value),
                ),
            ],
          ),
          IconButton(
            tooltip: widget.training ? 'Tập lại' : 'Trận mới',
            icon: const Icon(Icons.refresh),
            onPressed: busy
                ? null
                : () => request({'seed': widget.training ? seed : ++seed}),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Text(
                '${names[inspect]}  ·  #${inspect % 11 + 1}  ·  Tốc độ ${stats[0]} · Chuyền ngắn ${stats[1]} · Dứt điểm ${stats[2]} · Phản ứng ${stats[3]}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
              Text(
                '${widget.training ? "Tập luyện · " : ""}${wideModes[wideMode] ?? roles[role]} · ${scenarios[scenario]} · Chạm cầu thủ xem chỉ số',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  maxScale: 4,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final size = c.biggest;
                      final anchor = point == null
                          ? Offset.zero
                          : painter.screen(point!, size);
                      final left = (anchor.dx - 24)
                          .clamp(0.0, math.max(0.0, size.width - 48))
                          .toDouble();
                      final top = (anchor.dy - 24)
                          .clamp(0.0, math.max(0.0, size.height - 48))
                          .toDouble();
                      final menuAbove = anchor.dy > size.height / 2;
                      final menuWidth = math.min(208.0, size.width);
                      final gap = 16.0;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (e) =>
                            tap(e.localPosition, size, painter, false),
                        onLongPressStart: (e) =>
                            tap(e.localPosition, size, painter, true),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CustomPaint(size: size, painter: painter),
                            if (pointActions.first != null && !busy)
                              Positioned(
                                left: left,
                                top: top,
                                width: 48,
                                height: 48,
                                child: PitchActionButton(
                                  labels: gestureLabels,
                                  travelBounds: (Offset.zero & size).shift(
                                    -Offset(left + 24, top + 24),
                                  ),
                                  onPick: (i) =>
                                      request({'pick': pointActions[i]}),
                                ),
                              ),
                            if (showPointMenu) ...[
                              Positioned(
                                left: anchor.dx - 12,
                                top: anchor.dy - 12,
                                width: 24,
                                height: 24,
                                child: IconButton.filled(
                                  key: const ValueKey('point-marker'),
                                  tooltip: 'Bỏ chọn điểm',
                                  padding: EdgeInsets.zero,
                                  iconSize: 16,
                                  style: IconButton.styleFrom(
                                    backgroundColor: gold,
                                    foregroundColor: ink,
                                  ),
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() {
                                    point = null;
                                    options = [];
                                  }),
                                ),
                              ),
                              Positioned(
                                left: (anchor.dx - menuWidth / 2).clamp(
                                  0.0,
                                  size.width - menuWidth,
                                ),
                                width: menuWidth,
                                top: menuAbove ? null : anchor.dy + gap,
                                bottom: menuAbove
                                    ? size.height - anchor.dy + gap
                                    : null,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight: math.max(
                                      0.0,
                                      (menuAbove
                                              ? anchor.dy
                                              : size.height - anchor.dy) -
                                          gap,
                                    ),
                                  ),
                                  child: Material(
                                    elevation: 4,
                                    borderRadius: BorderRadius.circular(12),
                                    clipBehavior: Clip.antiAlias,
                                    child: SingleChildScrollView(
                                      key: const ValueKey('point-options'),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          for (final action in options)
                                            TextButton(
                                              onPressed: () =>
                                                  request({'pick': action}),
                                              child: Text(
                                                label(action, names),
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (f['goal'] == true)
                              const IgnorePointer(
                                child: Center(
                                  child: Text(
                                    'GOAL',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 56,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black,
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .48,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Text(
                        !widget.training &&
                                (experimental
                                    ? finished && j == frames.length - 1
                                    : finished && j == frames.length - 1)
                            ? (terminal == 'abandoned'
                                  ? 'Trận bị dừng'
                                  : 'Hết trận')
                            : f['caption'],
                        style: theme.textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      if (report != null && finished && j == frames.length - 1)
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PitchReport(report!),
                            ),
                          ),
                          child: const Text("Match report"),
                        ),
                      if (experimental &&
                          restart != null &&
                          j == frames.length - 1)
                        TextButton(
                          onPressed: busy ? null : substitute,
                          child: const Text("Substitute selected player"),
                        ),
                      if (waiting)
                        Visibility(
                          visible: point == null,
                          maintainSize: true,
                          maintainState: true,
                          maintainAnimation: true,
                          child: Text(
                            ball
                                ? 'Vùng xanh là tầm nhìn · Chọn người hoặc điểm chuyền'
                                : decision?['defending'] == true
                                ? 'Chọn cách ngăn người cầm bóng'
                                : 'Chạm sân để chọn điểm chạy',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      if (actions.isNotEmpty)
                        Visibility(
                          visible: point == null,
                          maintainSize: true,
                          maintainState: true,
                          maintainAnimation: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final a in actions)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      child: FilledButton(
                                        onPressed: busy
                                            ? null
                                            : () => request({'pick': a}),
                                        child: Text(
                                          a == 'shoot'
                                              ? 'Sút · ${decision!["range"].round()} m'
                                              : label(a, names),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Phát / dừng',
                            onPressed: () => setState(() => playing = !playing),
                            icon: Icon(
                              playing ? Icons.pause : Icons.play_arrow,
                            ),
                          ),
                          if (widget.training)
                            TextButton(
                              onPressed: () => setState(
                                () => speed = switch (speed) {
                                  1 => 4,
                                  4 => 30,
                                  30 => 60,
                                  _ => 1,
                                },
                              ),
                              child: Text(
                                '$speed×',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: 'Đến pha chọn',
                            onPressed: () =>
                                setState(() => cursor = frames.length - 1.0),
                            icon: const Icon(Icons.skip_next),
                          ),
                          IconButton(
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
              ),
            ],
          ),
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
    this.names,
    this.controlled,
    this.vision,
    this.point,
    this.options,
    this.inspect,
    this.wide,
    this.reversed,
  );
  final bool wide, reversed;
  final Map f, next;
  final double fraction;
  final List bodies, options;
  final List<String> names;
  final Offset? point;
  final int inspect, controlled;
  final Map? vision;
  final badges = <int, Rect>{};
  bool onPitch(int i) => ((f['dismissedMask'] as int? ?? 0) & (1 << i)) == 0;
  Offset position(int i) {
    Offset read(Map frame) => Offset(
      (frame['xy'][2 * i] as num).toDouble(),
      (frame['xy'][2 * i + 1] as num).toDouble(),
    );
    return Offset.lerp(read(f), read(next), next['reset'] ? 0 : fraction)!;
  }

  double scale(Size s) => wide
      ? math.min(s.width / 55, s.height / 59)
      : math.min(s.width / 74, s.height / 113);
  Offset screen(Offset p, Size s) =>
      s.center(Offset.zero) +
      Offset(p.dy - (wide ? 24 : 34), (wide ? 82 : 52.5) - p.dx) *
          scale(s) *
          (reversed ? -1.0 : 1.0);
  Offset inverse(Offset p, Size s) {
    final d = (p - s.center(Offset.zero)) / scale(s) * (reversed ? -1.0 : 1.0);
    return Offset((wide ? 82 : 52.5) - d.dy, (wide ? 24 : 34) + d.dx);
  }

  int? nameHit(Offset p, Size size) {
    for (final e in badges.entries) {
      if (e.value.contains(p)) return e.key;
    }
    return null;
  }

  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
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
    if (vision case final view?) {
      final center = at(controlled);
      final radius = (view['radius'] as num).toDouble() * z;
      final half = (view['halfAngle'] as num).toDouble() * math.pi / 180;
      final heading =
          (view['heading'] as num).toDouble() * math.pi / 180 -
          math.pi / 2 +
          (reversed ? math.pi : 0);
      final cone = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          heading - half,
          2 * half,
          false,
        )
        ..close();
      final near = Path()
        ..addOval(Rect.fromCircle(center: center, radius: view['near'] * z));
      final area = Path.combine(PathOperation.union, cone, near);
      c.save();
      c.clipRect(box(0, 0, 105, 68));
      c.drawPath(area, fill(const Color(0x446de5ed)));
      c.drawPath(
        area,
        Paint()
          ..color = const Color(0xbb94f2ee)
          ..style = PaintingStyle.stroke
          ..strokeWidth = z * .24,
      );
      c.restore();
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
      c.drawLine(at(controlled), dest, line);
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
    } else if (options.isNotEmpty && inspect != controlled) {
      c.drawLine(at(controlled), at(inspect), line..color = gold);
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
    double playerRadius(int i) =>
        z * (1.38 + ((bodies[i][1] as int) - 63) * .023);
    for (int i = 0; i < 22; i++) {
      if (!onPitch(i)) continue;
      final height = bodies[i][0] as int;
      final length = z * (1.3 + (height - 168) * .075);
      final radius = playerRadius(i);
      c.save();
      c.translate(at(i).dx, at(i).dy);
      c.rotate(math.pi / 4);
      c.drawOval(
        Rect.fromLTRB(-radius * .7, -radius * .8, radius + length, radius * .8),
        fill(Colors.black38),
      );
      c.restore();
    }
    for (int i = 0; i < 22; i++) {
      if (!onPitch(i)) continue;
      final p = at(i), r = playerRadius(i);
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
      if (i == controlled || inspect == i) {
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
      c.rotate(f['head'][i] * math.pi / 180 + (reversed ? math.pi : 0));
      final arrow = Path()
        ..moveTo(-z * .44, -r * .94)
        ..lineTo(0, -r - z * .48)
        ..lineTo(z * .44, -r * .94)
        ..close();
      c.drawPath(arrow, fill(color));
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
    final h0 = (f['height'] as num?)?.toDouble() ?? 0;
    final h1 = (next['height'] as num?)?.toDouble() ?? 0;
    final height = h0 + (h1 - h0) * fraction;
    final airborne = ball - Offset(0, height * z);
    if (height > .1) c.drawCircle(ball, z * .7, fill(Colors.black38));
    c.drawCircle(airborne, z * .91, fill(ink));
    c.drawCircle(airborne, z * .68, fill(Colors.white));
    badges.clear();
    for (final i in {controlled, inspect, ...List.generate(22, (i) => i)}) {
      if (!onPitch(i)) continue;
      final p = at(i),
          t = text(names[i], z * 1.85, i == controlled ? ink : Colors.white);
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
        fill(i == controlled ? gold : ink),
      );
      t.paint(c, rect.topLeft + Offset(z * .5, 0));
    }
  }

  @override
  bool shouldRepaint(PitchPainter oldDelegate) => true;
}
