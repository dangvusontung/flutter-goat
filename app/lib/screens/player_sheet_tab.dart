import 'dart:ui' show ImageFilter;
import '../career_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';

/// Player Sheet (guide §3.2): read-only identity screen.
class PlayerSheetTab extends ConsumerStatefulWidget {
  const PlayerSheetTab({super.key});

  @override
  ConsumerState<PlayerSheetTab> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<PlayerSheetTab> {
  bool _back = false;
  static const _pages = ['Profile', 'Attributes', 'Roles'];
  void _flip() => setState(() => _back = !_back);
  void _turn(int step) =>
      setState(() => _section = _pages[(_pages.indexOf(_section) + step) % 3]);
  String _section = 'Profile';
  static const _lifestyleLabels = ['Professional', 'Balanced', 'Flashy'];

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(gameControllerProvider.select((s) => s.snapshot));
    if (snap == null) return const SizedBox.shrink();
    final controller = ref.read(gameControllerProvider.notifier);
    final position = kPositions[snap.position];
    final card = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: ClipPath(
        clipper: const _Shield(),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                coral,
                Color(0xffffeab4),
                Color(0xffb85067),
                Color(0xffffdf9b),
                coral,
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: ClipPath(
              clipper: const _Shield(),
              child: ColoredBox(
                color: ink,
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 1.42,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/career/entrance.webp',
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, .12),
                            excludeFromSemantics: true,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, ink],
                                stops: [.68, 1],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 18,
                            top: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(9, 16, 9, 10),
                              decoration: const BoxDecoration(
                                color: CareerPalette.rating,
                                borderRadius: BorderRadius.vertical(
                                  bottom: Radius.circular(18),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${snap.ovr}',
                                    semanticsLabel:
                                        'Overall rating ${snap.ovr}',
                                    textScaler: TextScaler.noScaling,
                                    style: _display(context, 44, ink),
                                  ),
                                  Text(
                                    position,
                                    textScaler: TextScaler.noScaling,
                                    style: _display(context, 20, ink),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        snap.player_name,
                        textAlign: TextAlign.center,
                        style: _display(context, 28, Colors.white),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 3, 12, 12),
                      child: Text(
                        '${snap.club_name}  ·  ${snap.nationality}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: CareerPalette.rating,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    FutureBuilder<FamilyDto?>(
                      future: controller.getFamilies(),
                      builder: (context, s) {
                        if (s.data == null) {
                          return const LinearProgressIndicator();
                        }
                        final entries = s.data!.asMap().entries;
                        return LayoutBuilder(
                          builder: (context, c) {
                            final columns =
                                (c.maxWidth /
                                        MediaQuery.textScalerOf(
                                          context,
                                        ).scale(85))
                                    .floor()
                                    .clamp(1, 3);
                            return Wrap(
                              runSpacing: 8,
                              children: [
                                for (final e in entries)
                                  SizedBox(
                                    width: c.maxWidth / columns,
                                    child: Column(
                                      children: [
                                        Text(
                                          '${e.value}',
                                          style: _display(
                                            context,
                                            23,
                                            Colors.white,
                                          ),
                                        ),
                                        Text(
                                          e.key.toUpperCase(),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: CareerPalette.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 34),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final status = Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        _Status(Icons.bolt, 'Energy ${snap.energy}'),
        _Status(Icons.trending_up, 'Form ${snap.form}'),
        _Status(
          Icons.favorite,
          snap.injury_weeks > 0 ? 'Injured: ${snap.injury_weeks}w' : 'Fit',
        ),
      ],
    );
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous detail',
              onPressed: () => _turn(-1),
              icon: const Icon(Icons.chevron_left, color: coral, size: 32),
            ),
            Expanded(
              child: Text(
                _section,
                textAlign: TextAlign.center,
                style: _display(context, 24, Colors.white),
              ),
            ),
            IconButton(
              tooltip: 'Next detail',
              onPressed: () => _turn(1),
              icon: const Icon(Icons.chevron_right, color: coral, size: 32),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final name in _pages)
              Container(
                width: name == _section ? 24 : 7,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                color: name == _section ? coral : line,
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_section == 'Profile')
          Row(
            children: [
              ColorFiltered(
                colorFilter: careerArt,
                child: Image.asset(
                  'assets/career/pos_$position.png',
                  width: 76,
                  excludeFromSemantics: true,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snap.div_name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Age ${snap.age_years} · ${_wageLabel(snap.wage_annual)}/yr',
                    ),
                    Text(
                      'Lifestyle: ${_lifestyleLabels[snap.lifestyle.clamp(0, 2)]}',
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (_section == 'Attributes')
          FutureBuilder<List<AttrDto>>(
            future: controller.getAttributes(),
            builder: (context, s) {
              final attrs = s.data;
              if (attrs == null) return const LinearProgressIndicator();
              return Column(children: [for (final a in attrs) _AttrBar(a)]);
            },
          ),
        if (_section == 'Roles')
          FutureBuilder<List<RoleDto>>(
            future: controller.getRoles(),
            builder: (context, s) {
              final roles = s.data;
              if (roles == null) return const LinearProgressIndicator();
              return Column(
                children: [
                  for (final r in roles)
                    ListTile(
                      dense: true,
                      title: Text(r.name),
                      subtitle: Text(r.familiarity),
                      trailing: Text('${r.rating}'),
                    ),
                ],
              );
            },
          ),
      ],
    );
    const gold = CareerPalette.gold;
    final reverse = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: ClipPath(
        clipper: const _Shield(),
        child: ColoredBox(
          color: gold,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: ClipPath(
              clipper: const _Shield(),
              child: ColoredBox(
                color: ink,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 42),
                  child: Column(
                    children: [
                      Text(
                        '${snap.ovr}  ·  ${snap.player_name}  ·  $position',
                        style: _display(context, 21, gold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      details,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: _back ? 9 : 3,
            sigmaY: _back ? 9 : 3,
          ),
          child: Image.asset(
            'assets/career/entrance.webp',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [ink, Color(0x70151226), Color(0x96151226), ink],
              stops: [0, .33, .65, 1],
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            key: ValueKey(_back),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    status,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_back),
                        tween: Tween(begin: 1.38, end: 0),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                        builder: (_, angle, child) => Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .001)
                            ..rotateY(angle),
                          child: child,
                        ),
                        child: Semantics(
                          button: true,
                          hint: _back
                              ? 'Show player card'
                              : 'Show player details',
                          child: InkWell(
                            key: ValueKey(
                              _back ? 'player-back' : 'player-front',
                            ),
                            onTap: _flip,
                            child: _back ? reverse : card,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _wageLabel(int annual) {
    // Display formatting only — never feeds back into the core.
    if (annual >= 1000000) return '£${(annual / 1000000).toStringAsFixed(1)}M';
    if (annual >= 1000) return '£${(annual / 1000).round()}k';
    return '£$annual';
  }
}

TextStyle _display(BuildContext context, double size, Color color) => Theme.of(
  context,
).textTheme.titleLarge!.copyWith(fontSize: size, height: 1.08, color: color);

class _Shield extends CustomClipper<Path> {
  const _Shield();
  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    return Path()
      ..moveTo(0, 24)
      ..lineTo(24, 0)
      ..lineTo(w - 24, 0)
      ..lineTo(w, 24)
      ..lineTo(w, h - 34)
      ..lineTo(w - 14, h - 22)
      ..lineTo(w / 2, h)
      ..lineTo(14, h - 22)
      ..lineTo(0, h - 34)
      ..close();
  }

  @override
  bool shouldReclip(_Shield oldClipper) => false;
}

class _AttrBar extends StatelessWidget {
  final AttrDto attr;
  const _AttrBar(this.attr);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(attr.name)),
          Expanded(
            flex: 4,
            child: Stack(
              children: [
                LinearProgressIndicator(
                  value: attr.potential / 100,
                  minHeight: 10,
                  color: CareerPalette.lavender.withValues(alpha: .45),
                  backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                ),
                LinearProgressIndicator(
                  value: attr.current / 100,
                  minHeight: 10,
                  backgroundColor: Colors.transparent,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              '${attr.current}/${attr.potential}',
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 22,
          color: icon == Icons.bolt
              ? CareerPalette.energy
              : icon == Icons.favorite
              ? coral
              : CareerPalette.form,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label, style: _display(context, 16, Colors.white)),
        ),
      ],
    ),
  );
}
