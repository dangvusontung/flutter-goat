import 'dart:async';
import 'package:flutter/material.dart';
import '../career_theme.dart';
import '../src/rust/api.dart' as rust;

class TrialScreen extends StatefulWidget {
  const TrialScreen({super.key});
  @override
  State<TrialScreen> createState() => _TrialScreenState();
}

class _TrialScreenState extends State<TrialScreen> with WidgetsBindingObserver {
  final seed = TextEditingController(text: '42');
  final commands = <int>[];
  int pressure = 35, branch = 0, revision = 0;
  bool short = false,
      deep = false,
      bench = false,
      fast = false,
      auto = false,
      match = false,
      active = true;
  rust.TrialView? view;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    seed.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    schedule();
  }

  void schedule() {
    timer?.cancel();
    final v = view;
    if (!active ||
        !match ||
        v == null ||
        v.done ||
        (!auto && v.choices.isNotEmpty)) {
      return;
    }
    timer = Timer(Duration(milliseconds: fast ? 110 : 850), () {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        step(v.choices.isEmpty ? -1 : -2);
      }
    });
  }

  void step(int command) {
    commands.add(command);
    final result = rust.trialMatch(
      seed: int.parse(seed.text),
      short: short,
      deep: deep,
      bench: bench,
      pressure: pressure,
      commands: commands,
    );
    setState(() {
      view = result;
      revision++;
    });
    schedule();
  }

  void start() {
    final n = int.tryParse(seed.text);
    if (n == null || n < 0 || n > 4294967295) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nhập seed từ 0 đến 4294967295.')),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    commands.clear();
    match = true;
    auto = false;
    step(-1);
  }

  void contract(int next) {
    timer?.cancel();
    setState(() {
      match = false;
      branch = next;
      view = rust.trialContract(branch: branch);
      revision++;
    });
  }

  void setup() {
    timer?.cancel();
    setState(() {
      view = null;
      revision++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = view;
    final rev = revision;
    final theme = Theme.of(context);
    return PopScope(
      canPop: v == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setup();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Chơi thử P0')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                key: ValueKey(rev),
                padding: const EdgeInsets.all(16),
                children: [
                  if (v == null) ...[
                    const CareerBanner(
                      caption: 'CHƠI THỬ P0',
                      actionArt: true,
                      child: Text(
                        'Dùng dữ liệu mẫu. Kết quả không ghi vào sự nghiệp.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.handshake_outlined),
                      onPressed: () => contract(0),
                      label: const Text('Đàm phán hợp đồng'),
                    ),
                    const Divider(height: 36),
                    Text('Trận 15 phút', style: theme.textTheme.titleLarge),
                    SwitchListTile(
                      title: Text(short ? 'Phối hợp ngắn' : 'Đá trực diện'),
                      value: short,
                      onChanged: (x) => setState(() => short = x),
                    ),
                    SwitchListTile(
                      title: Text(
                        deep ? 'Hàng thủ lùi sâu' : 'Hàng thủ dâng cao',
                      ),
                      value: deep,
                      onChanged: (x) => setState(() => deep = x),
                    ),
                    SwitchListTile(
                      title: Text(bench ? 'Dự bị · theo dõi' : 'Đá tiền đạo'),
                      value: bench,
                      onChanged: (x) => setState(() => bench = x),
                    ),
                    Text('Sức ép lên người chuyền · $pressure'),
                    Slider(
                      value: pressure.toDouble(),
                      max: 100,
                      divisions: 100,
                      onChanged: (x) => setState(() => pressure = x.round()),
                    ),
                    TextField(
                      controller: seed,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Seed · giữ nguyên để thử lại',
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: start,
                      child: const Text('Bắt đầu trận'),
                    ),
                  ] else ...[
                    CareerBanner(
                      caption: match ? 'TRẬN 15 PHÚT' : 'ĐÀM PHÁN HỢP ĐỒNG',
                      actionArt: match,
                      child: Text(v.title, style: theme.textTheme.titleLarge),
                    ),
                    if (match && !v.done)
                      Wrap(
                        spacing: 8,
                        children: [
                          FilterChip(
                            label: const Text('Tua nhanh'),
                            selected: fast,
                            onSelected: (x) {
                              setState(() => fast = x);
                              schedule();
                            },
                          ),
                          FilterChip(
                            label: const Text('Tự đá'),
                            selected: auto,
                            onSelected: (x) {
                              setState(() => auto = x);
                              schedule();
                            },
                          ),
                        ],
                      ),
                    if (v.cue.isNotEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            v.cue,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ),
                    if (!match || !auto)
                      for (final e in v.choices.asMap().entries)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: OutlinedButton(
                            onPressed: () {
                              if (rev != revision) return;
                              if (match) {
                                step(e.key);
                              } else {
                                contract((branch == 0 ? 1 : 3) + e.key);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(e.value),
                            ),
                          ),
                        ),
                    if (v.done) ...[
                      FilledButton(
                        onPressed: match ? start : () => contract(0),
                        child: Text(
                          match ? 'Chơi lại cùng seed' : 'Thử điều khoản khác',
                        ),
                      ),
                      TextButton(
                        onPressed: setup,
                        child: const Text('Đổi bản thử'),
                      ),
                    ],
                    if (v.history.isNotEmpty) ...[
                      const Divider(height: 28),
                      Text(
                        'Diễn biến · mới nhất trước',
                        style: theme.textTheme.titleMedium,
                      ),
                      for (final line in v.history)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(line),
                        ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
