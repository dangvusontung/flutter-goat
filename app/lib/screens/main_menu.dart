import 'pitch_screen.dart' show PitchScreen;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'trial_screen.dart';
import '../career_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'career_label.dart';
import '../main.dart';
import '../state/game_controller.dart';
import 'create_player.dart';
import 'home_shell.dart';

class MainMenuScreen extends ConsumerWidget {
  const MainMenuScreen({super.key});

  Future<void> _load(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(gameControllerProvider.notifier);
    final state = await controller.loadGame(await saveSlotPath());
    if (!context.mounted) return;
    if (state == null) {
      // Missing/corrupt save: report it and stay on the menu.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No save found (or the file is corrupt).'),
        ),
      );
      return;
    }
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    listenForErrors(context, ref);
    final busy = ref.watch(gameControllerProvider.select((s) => s.busy));
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Command(
          primary: true,
          onTap: busy
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreatePlayerScreen()),
                ),
        ),
        const SizedBox(height: 8),
        _Command(
          primary: false,
          onTap: busy ? null : () => _load(context, ref),
        ),
        if (!kIsWeb)
          TextButton.icon(
            icon: const Icon(Icons.sports_soccer),
            label: const Text("Chơi thử P0"),
            onPressed: busy
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TrialScreen()),
                  ),
          ),
        if (!kIsWeb)
          OutlinedButton.icon(
            icon: const Icon(Icons.stadium),
            label: const Text("Sân 2D · 2 hiệp × 90 giây"),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const PitchScreen())),
          ),
        if (!kIsWeb)
          TextButton.icon(
            icon: const Icon(Icons.sports),
            label: const Text('Tập luyện · Tối đa 90 giây'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const PitchScreen(training: true),
              ),
            ),
          ),
        if (busy) const LinearProgressIndicator(),
      ],
    );
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth > box.maxHeight;
          final reduced = MediaQuery.disableAnimationsOf(context);
          final clear = ink.withValues(alpha: 0);
          return Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: reduced ? 1 : 1.08, end: 1),
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 1250),
                curve: Curves.easeOutCubic,
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: wide ? box.maxWidth * .75 : box.maxWidth,
                    height: box.maxHeight,
                    child: Image.asset(
                      'assets/career/entrance.webp',
                      fit: BoxFit.cover,
                      alignment: Alignment(
                        0,
                        box.maxWidth > box.maxHeight * 2 ? -.48 : -.25,
                      ),
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: wide
                      ? LinearGradient(
                          colors: [ink, clear],
                          stops: const [.25, .56],
                        )
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            ink.withValues(alpha: .6),
                            clear,
                            clear,
                            ink.withValues(alpha: .88),
                          ],
                          stops: const [0, .31, .57, 1],
                        ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safe) {
                    final width = (safe.maxWidth * (wide ? .38 : .82)).clamp(
                      0.0,
                      396.0,
                    );
                    final mark = Semantics(
                      header: true,
                      label: 'GOAT',
                      child: SizedBox(
                        width: width.clamp(
                          0.0,
                          safe.maxHeight * (wide ? .8 : .51),
                        ),
                        child: const AspectRatio(
                          aspectRatio: 3,
                          child: CustomPaint(painter: _Mark()),
                        ),
                      ),
                    );
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: safe.maxHeight),
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: wide ? safe.maxWidth * .055 : 0,
                            top: wide ? 16 : safe.maxHeight * .055,
                            bottom: wide ? 16 : safe.maxHeight * .055,
                          ),
                          child: Align(
                            alignment: wide
                                ? Alignment.centerLeft
                                : Alignment.center,
                            child: SizedBox(
                              width: width,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: wide ? 0 : safe.maxHeight * .89,
                                ),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    mark,
                                    Padding(
                                      padding: EdgeInsets.only(
                                        top: wide ? 32 : 16,
                                      ),
                                      child: actions,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Command extends StatelessWidget {
  const _Command({required this.primary, required this.onTap});
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = Row(
      children: [
        Expanded(
          child: primary
              ? const CareerLabel('start', Text('New Career'))
              : const Row(
                  children: [
                    Icon(Icons.history),
                    SizedBox(width: 8),
                    Flexible(child: Text('Load Career')),
                  ],
                ),
        ),
        Icon(primary ? Icons.double_arrow : Icons.chevron_right),
      ],
    );
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.skewX(-.16),
      child: primary
          ? FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 60),
                shape: const RoundedRectangleBorder(),
              ),
              child: label,
            )
          : OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(64, 52),
                shape: const RoundedRectangleBorder(),
                backgroundColor: ink.withValues(alpha: .94),
                foregroundColor: CareerPalette.muted,
              ),
              child: label,
            ),
    );
  }
}

// Angular wordmark with cut-outs and a star inside the O.
class _Mark extends CustomPainter {
  const _Mark();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 300, size.height / 100);
    canvas.translate(21, 3);
    canvas.skew(-.21, 0);
    final letters = Path()..fillType = PathFillType.evenOdd;
    void polygon(Path path, List<int> xy) {
      path.addPolygon([
        for (var i = 0; i < xy.length; i += 2)
          Offset(xy[i].toDouble(), xy[i + 1].toDouble()),
      ], true);
    }

    polygon(letters, [
      0,
      16,
      16,
      0,
      66,
      0,
      66,
      20,
      26,
      20,
      22,
      24,
      22,
      63,
      44,
      63,
      44,
      50,
      32,
      50,
      32,
      32,
      66,
      32,
      66,
      69,
      52,
      83,
      0,
      83,
    ]);
    polygon(letters, [72, 15, 87, 0, 141, 0, 141, 68, 126, 83, 72, 83]);
    polygon(letters, [93, 20, 120, 20, 120, 63, 93, 63]);
    polygon(letters, [
      144,
      83,
      158,
      0,
      204,
      0,
      216,
      83,
      193,
      83,
      191,
      66,
      169,
      66,
      166,
      83,
    ]);
    polygon(letters, [172, 47, 188, 47, 185, 20, 176, 20]);
    polygon(letters, [
      210,
      0,
      275,
      0,
      275,
      21,
      254,
      21,
      254,
      83,
      231,
      83,
      231,
      21,
      213,
      21,
    ]);
    canvas.drawPath(letters.shift(const Offset(0, 5)), Paint()..color = ink);
    canvas.drawPath(letters, Paint()..color = Colors.white);
    final accent = Path();
    polygon(accent, [
      107,
      27,
      110,
      38,
      119,
      41,
      110,
      44,
      106,
      56,
      103,
      44,
      94,
      41,
      103,
      38,
    ]);
    polygon(accent, [0, 96, 254, 86, 246, 94]);
    canvas.drawPath(accent, Paint()..color = coral);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}
