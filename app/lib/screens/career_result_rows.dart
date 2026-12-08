import 'package:flutter/material.dart';

import '../bridge/dtos.dart';
import '../career_theme.dart';

/// A career result and its context. Long club names and large text can wrap.
class CareerResultRow extends StatelessWidget {
  const CareerResultRow({
    super.key,
    required this.title,
    required this.detail,
    this.result,
    this.action,
    this.highlight = false,
  });

  final String title;
  final String detail;
  final String? result;
  final Widget? action;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: type.titleMedium),
            if (result != null)
              Text(
                result!,
                style: type.bodySmall?.copyWith(
                  color: highlight
                      ? CareerPalette.gold
                      : CareerPalette.lavender,
                ),
              ),
            const SizedBox(height: 4),
            Text(detail, style: type.bodyMedium),
            if (action != null) ...[
              const SizedBox(height: 8),
              Align(alignment: AlignmentDirectional.centerStart, child: action),
            ],
          ],
        ),
      ),
    );
  }
}

/// Use the same scale and numeric readout during a career and at retirement.
class LegacyAxes extends StatelessWidget {
  const LegacyAxes(this.axes, {super.key});
  final List<LegacyAxisDto> axes;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final (index, axis) in axes.indexed) ...[
              if (index != 0) const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text(axis.name, style: type.bodyMedium)),
                  const SizedBox(width: 8),
                  Text('${axis.value}', style: type.bodySmall),
                ],
              ),
              const SizedBox(height: 4),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: axis.value / 100,
                  minHeight: 6,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
