import 'dart:convert';
import 'package:flutter/services.dart';
import '../career_theme.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../main.dart';
import '../state/game_controller.dart';
import 'home_shell.dart';

class CreatePlayerScreen extends ConsumerStatefulWidget {
  const CreatePlayerScreen({super.key});

  @override
  ConsumerState<CreatePlayerScreen> createState() => _CreatePlayerState();
}

class _CreatePlayerState extends ConsumerState<CreatePlayerScreen> {
  final _name = TextEditingController();
  final _nameKey = GlobalKey<FormFieldState<String>>();
  final _nameFocus = FocusNode();
  int _step = 0;
  String _foot = 'Right';
  int _position = 0;
  int? _clubId;
  String? _nationality;
  int _role = -1;
  late Future<(List<ClubDto>, List<CreationRole>, List<String>)> _options =
      _load();

  Future<(List<ClubDto>, List<CreationRole>, List<String>)> _load() async {
    final controller = ref.read(gameControllerProvider.notifier);
    return (
      await controller.listClubs(_seed),
      await controller.listRolesForCreation(),
      await controller.listNationalities(),
    );
  }

  late final int _seed = Random().nextInt(1 << 30);

  @override
  void dispose() {
    _nameFocus.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_name.text.trim().isEmpty) {
      _nameKey.currentState?.validate();
      _nameFocus.requestFocus();
      return;
    }
    final controller = ref.read(gameControllerProvider.notifier);
    // lifestyle arg is ignored by the core (FFI compat) — pass 1.
    await controller.newGame(
      _name.text.trim(),
      _position,
      _clubId!,
      _seed,
      lifestyle: 1,
      nationality: _nationality,
      primaryRole: _role < 0 ? null : _role,
    );
    if (!mounted) return;
    if (ref.read(gameControllerProvider).snapshot != null) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    }
  }

  @override
  Widget build(BuildContext context) {
    listenForErrors(context, ref);
    final busy = ref.watch(gameControllerProvider.select((s) => s.busy));
    return PopScope(
      canPop: _step == 0 && !busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !busy && _step > 0) setState(() => _step--);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Create Player'),
          leading: _step == 0
              ? null
              : IconButton(
                  icon: const BackButtonIcon(),
                  tooltip: 'Back',
                  onPressed: busy ? null : () => setState(() => _step--),
                ),
        ),
        body: FutureBuilder<(List<ClubDto>, List<CreationRole>, List<String>)>(
          future: _options,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError ||
                snap.data!.$1.isEmpty ||
                snap.data!.$2.isEmpty) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _options = _load();
                  }),
                  child: const Text('Could not load career options. Retry'),
                ),
              );
            }
            final (clubs, roles, nations) = snap.data!;
            _clubId ??= clubs.first.club_id;
            final league = clubs
                .firstWhere((club) => club.club_id == _clubId)
                .div_idx;
            final leagues = {
              for (final club in clubs) club.div_idx: club.div_name,
            };
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                key: ValueKey(_step),
                padding: EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: max(
                    20.0,
                    (MediaQuery.sizeOf(context).width - 520) / 2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CareerBanner(
                      caption: 'STEP ${_step + 1} OF 3',
                      child: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _name,
                        builder: (context, name, _) => Text(
                          '${name.text.trim().isEmpty ? "Player" : name.text}  ·  ${kPositions[_position]}',
                          style: Theme.of(context).textTheme.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (_step == 0)
                      TextFormField(
                        key: _nameKey,
                        focusNode: _nameFocus,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'Enter a player name'
                            : null,
                        controller: _name,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                          labelText: 'Name',
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (_step == 0) ...[
                      _NationalityPicker(
                        nations: nations,
                        selected: _nationality,
                        onSelected: (value) =>
                            setState(() => _nationality = value),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_step == 1) ...[
                      Text('Position · ${_positions[_position]}'),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 340,
                        child: ColoredBox(
                          color: const Color(0xff23533e),
                          child: CustomPaint(
                            painter: _PitchLines(),
                            child: Stack(
                              children: [
                                for (var i = 0; i < kPositions.length; i++)
                                  Align(
                                    alignment: _spots[i],
                                    child: ChoiceChip(
                                      label: Text(kPositions[i]),
                                      selected: _position == i,
                                      onSelected: (_) =>
                                          setState(() => _position = i),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('Preferred foot'),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final foot in ['Left', 'Right'])
                            ChoiceChip(
                              label: Text(foot),
                              selected: _foot == foot,
                              onSelected: (_) => setState(() => _foot = foot),
                            ),
                        ],
                      ),
                      const Text('Preferred foot is only kept during setup.'),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _role,
                        decoration: const InputDecoration(
                          labelText: 'Primary role',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: -1,
                            child: Text('Automatic'),
                          ),
                          for (final role in roles)
                            DropdownMenuItem(
                              value: role.id,
                              child: Text(
                                role.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _role = v ?? -1),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_step == 2) ...[
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: league,
                        decoration: const InputDecoration(labelText: 'League'),
                        items: [
                          for (final entry in leagues.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null)
                            setState(
                              () => _clubId = clubs
                                  .firstWhere((c) => c.div_idx == value)
                                  .club_id,
                            );
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        key: ValueKey(league),
                        initialValue: _clubId,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.shield_outlined),
                          labelText: 'Club',
                        ),
                        items: [
                          for (final c in clubs.where(
                            (c) => c.div_idx == league,
                          ))
                            DropdownMenuItem(
                              value: c.club_id,
                              child: Text(
                                '${c.name} (${c.div_name}) — ${c.strength}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _clubId = v),
                      ),
                      const SizedBox(height: 16),
                    ],
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : _step == 2
                          ? _start
                          : () {
                              if (_step == 0 &&
                                  !_nameKey.currentState!.validate()) {
                                _nameFocus.requestFocus();
                                return;
                              }
                              FocusScope.of(context).unfocus();
                              setState(() => _step++);
                            },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(_step == 2 ? 'Begin Career' : 'Next'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

const _positions = [
  'Striker',
  'Winger',
  'Wide midfielder',
  'Attacking midfielder',
  'Central midfielder',
  'Defensive midfielder',
  'Full-back',
  'Centre-back',
];

const _spots = [
  Alignment(0, -.92),
  Alignment(.84, -.76),
  Alignment(-.84, -.27),
  Alignment(0, -.47),
  Alignment(0, 0),
  Alignment(0, .47),
  Alignment(.84, .64),
  Alignment(0, .92),
];

class _PitchLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white54
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final field = (Offset.zero & size).deflate(6);
    canvas.drawRect(field, line);
    canvas.drawLine(field.centerLeft, field.centerRight, line);
    canvas.drawCircle(field.center, 32, line);
    for (final y in [field.top, field.bottom - 46]) {
      canvas.drawRect(
        Rect.fromLTWH(field.left + field.width * .25, y, field.width * .5, 46),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_PitchLines oldDelegate) => false;
}

class _NationalityPicker extends StatefulWidget {
  final List<String> nations;
  final String? selected;
  final ValueChanged<String?> onSelected;
  const _NationalityPicker({
    required this.nations,
    required this.selected,
    required this.onSelected,
  });

  @override
  State<_NationalityPicker> createState() => _NationalityPickerState();
}

class _NationalityPickerState extends State<_NationalityPicker> {
  String query = '';
  String? continent;
  late final metadata = rootBundle
      .loadString('assets/nationality_display.json')
      .then((data) => jsonDecode(data) as Map<String, dynamic>);
  late final sorted = [...widget.nations]..sort();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: metadata,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Could not load countries');
        final display = snapshot.data;
        if (display == null) return const LinearProgressIndicator();
        return _picker(display);
      },
    );
  }

  Widget _picker(Map<String, dynamic> display) {
    final continents =
        display.values.map((entry) => entry[0] as String).toSet().toList()
          ..sort();
    final matches = sorted
        .where(
          (n) =>
              (continent == null || display[n]?[0] == continent) &&
              n.toLowerCase().contains(query),
        )
        .toList();
    final selectedFlag = display[widget.selected]?[1];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.selected == null
              ? 'Nationality · Same as starting club'
              : 'Nationality · $selectedFlag ${widget.selected}',
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final region in <String?>[null, ...continents])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(region ?? 'All continents'),
                    selected: region == continent,
                    onSelected: (_) => setState(() => continent = region),
                  ),
                ),
            ],
          ),
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Search countries'),
          onChanged: (text) =>
              setState(() => query = text.trim().toLowerCase()),
        ),
        if (query.isEmpty && continent == null)
          ListTile(
            title: const Text('Same as starting club'),
            selected: widget.selected == null,
            onTap: () => widget.onSelected(null),
          ),
        if (matches.isEmpty)
          const Text('No matching countries')
        else
          SizedBox(
            height: matches.length == 1 ? 56 : 168,
            child: ListView.builder(
              primary: false,
              key: ValueKey((continent, query)),
              itemCount: matches.length,
              itemBuilder: (context, index) {
                final name = matches[index];
                return ListTile(
                  leading: Text(display[name]?[1] as String? ?? '🌐'),
                  title: Text(name),
                  selected: name == widget.selected,
                  onTap: () => widget.onSelected(name),
                );
              },
            ),
          ),
      ],
    );
  }
}
