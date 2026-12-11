import 'package:flutter/material.dart';

import '../../core/theme/spark_theme.dart';

enum SparkButtonTone { primary, secondary, danger, subtle }

/// Accessible button enforcing a minimum 64dp touch target, icon + label pairing,
/// and explicit TalkBack semantics.
class SparkActionButton extends StatelessWidget {
  const SparkActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtitle,
    this.tone = SparkButtonTone.primary,
    this.semanticHint,
    this.expand = true,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onPressed;
  final SparkButtonTone tone;
  final String? semanticHint;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;

    final Color bg;
    final Color fg;
    final Color borderColor;

    switch (tone) {
      case SparkButtonTone.primary:
        bg = palette.primary;
        fg = palette.onPrimary;
        borderColor = palette.primary;
      case SparkButtonTone.secondary:
        bg = palette.surface;
        fg = palette.textPrimary;
        borderColor = palette.isHighContrast ? palette.primary : palette.border;
      case SparkButtonTone.danger:
        bg = palette.danger;
        fg = palette.onStatus;
        borderColor = palette.isHighContrast ? palette.textPrimary : palette.danger;
      case SparkButtonTone.subtle:
        bg = palette.surfaceElevated;
        fg = palette.textPrimary;
        borderColor = palette.isHighContrast ? palette.border : Colors.transparent;
    }

    final borderWidth = palette.isHighContrast ? 2.0 : 1.5;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: subtitle == null ? label : '$label, $subtitle',
      hint: semanticHint,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: 64,
          minWidth: expand ? double.infinity : 64,
        ),
        child: Material(
          color: onPressed == null ? palette.surfaceElevated : bg,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: onPressed == null ? palette.border : borderColor,
                  width: borderWidth,
                ),
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: subtitle != null
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 28,
                      color: onPressed == null ? palette.textSecondary : fg,
                    ),
                    const SizedBox(width: 16),
                  ],
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: subtitle != null
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Text(
                          label,
                          style: textTheme.labelLarge?.copyWith(
                            color: onPressed == null ? palette.textSecondary : fg,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: textTheme.bodyMedium?.copyWith(
                              color: fg.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(width: 12),
                    Icon(Icons.arrow_forward_rounded, size: 22, color: fg),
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
