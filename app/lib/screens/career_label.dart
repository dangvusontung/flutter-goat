import '../career_theme.dart';
import 'package:flutter/material.dart';

class CareerLabel extends StatelessWidget {
  const CareerLabel(this.icon, this.label, {super.key});

  final String icon;
  final Text label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon == 'start')
          Image.asset(
            'assets/career/tab_player.png',
            width: 32,
            height: 24,
            color:
                IconTheme.of(context).color ??
                DefaultTextStyle.of(context).style.color,
            excludeFromSemantics: true,
          )
        else
          ColorFiltered(
            colorFilter: careerArt,
            child: Image.asset(
              'assets/career/$icon.png',
              width: 32,
              height: 32,
              filterQuality: FilterQuality.none,
              excludeFromSemantics: true,
            ),
          ),
        const SizedBox(width: 8),
        Flexible(child: label),
      ],
    );
  }
}
