import 'package:flutter/material.dart';

/// Index zero is a tap, followed by up, down, left and right.
class PitchActionButton extends StatefulWidget {
  const PitchActionButton({
    super.key,
    required this.labels,
    required this.onPick,
    this.travelBounds,
  });
  final List<String?> labels;
  final ValueChanged<int> onPick;
  final Rect? travelBounds;

  @override
  State<PitchActionButton> createState() => _PitchActionButtonState();
}

class _PitchActionButtonState extends State<PitchActionButton> {
  Offset origin = Offset.zero;
  int choice = 0;
  Offset travel = Offset.zero;

  void track(Offset delta) {
    final index = delta.distance < 14
        ? 0
        : delta.dx.abs() > delta.dy.abs()
        ? (delta.dx < 0 ? 3 : 4)
        : (delta.dy < 0 ? 1 : 2);
    final move = index == 0
        ? Offset.zero
        : Offset.fromDirection(
            delta.direction,
            delta.distance.clamp(0.0, 64.0),
          );
    if (choice != index || travel != move)
      setState(() {
        choice = index;
        travel = move;
      });
  }

  void finish() {
    final index = choice;
    track(Offset.zero);
    if (widget.labels[index] != null) widget.onPick(index);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.labels.first,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onPick(0),
      onLongPressStart: (_) => track(Offset.zero),
      onLongPressMoveUpdate: (e) => track(e.offsetFromOrigin),
      onLongPressEnd: (e) {
        track(e.globalPosition - origin);
        finish();
      },
      onLongPressCancel: () => track(Offset.zero),
      onPanDown: (e) => origin = e.globalPosition,
      onPanUpdate: (e) => track(e.globalPosition - origin),
      onPanEnd: (_) => finish(),
      onPanCancel: () => track(Offset.zero),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final active = choice != 0;
          final width = active
              ? (widget.travelBounds?.width ?? 136.0)
                    .clamp(48.0, 136.0)
                    .toDouble()
              : constraints.maxWidth;
          final bounds = widget.travelBounds;
          final dx = bounds == null
              ? travel.dx
              : travel.dx
                    .clamp(bounds.left + width / 2, bounds.right - width / 2)
                    .toDouble();
          final dy = bounds == null
              ? travel.dy
              : travel.dy.clamp(bounds.top + 24, bounds.bottom - 24).toDouble();
          return OverflowBox(
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: Transform.translate(
              offset: Offset(dx, dy),
              transformHitTests: false,
              child: Container(
                width: width,
                height: 48,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: widget.labels[choice] == null
                      ? Colors.grey
                      : const Color(0xffffdb67),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.black87, width: 2),
                ),
                child: active
                    ? Text(
                        widget.labels[choice] ?? 'Không khả dụng',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : const Icon(Icons.touch_app, color: Colors.black87),
              ),
            ),
          );
        },
      ),
    ),
  );
}
