import 'package:flutter/material.dart';

import '../../core/theme/spark_theme.dart';

enum StatusTone { neutral, safe, caution, danger, active }

/// Status indicator pairing an icon with readable text (never color alone).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.icon,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  final IconData icon;
  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;

    final Color bg;
    final Color fg;
    final Color border;

    switch (tone) {
      case StatusTone.neutral:
        bg = palette.surfaceElevated;
        fg = palette.textPrimary;
        border = palette.border;
      case StatusTone.safe:
        bg = palette.isHighContrast
            ? palette.surface
            : palette.safe.withValues(alpha: 0.14);
        fg = palette.safe;
        border = palette.safe;
      case StatusTone.caution:
        bg = palette.isHighContrast
            ? palette.surface
            : palette.caution.withValues(alpha: 0.16);
        fg = palette.caution;
        border = palette.caution;
      case StatusTone.danger:
        bg = palette.isHighContrast
            ? palette.surface
            : palette.danger.withValues(alpha: 0.16);
        fg = palette.danger;
        border = palette.danger;
      case StatusTone.active:
        bg = palette.isHighContrast
            ? palette.surface
            : palette.accent.withValues(alpha: 0.14);
        fg = palette.accent;
        border = palette.accent;
    }

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: border,
            width: palette.isHighContrast ? 2.0 : 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  color: palette.isHighContrast ? fg : palette.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
