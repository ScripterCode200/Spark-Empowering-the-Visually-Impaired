import 'package:flutter/material.dart';

import '../../core/theme/spark_theme.dart';

/// Displays the user's Spark logo (`assets/images/spark_logo.png`) inside an
/// accessible, theme-aware container.
class SparkLogo extends StatelessWidget {
  const SparkLogo({
    super.key,
    this.size = 56,
    this.semanticLabel = 'Spark app logo',
  });

  final double size;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final radius = BorderRadius.circular(size * 0.28);

    return Semantics(
      image: true,
      label: semanticLabel,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: palette.isHighContrast ? palette.primary : palette.border,
            width: palette.isHighContrast ? 2.5 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/images/spark_logo.png',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Icon(
            Icons.bolt_rounded,
            size: size * 0.6,
            color: const Color(0xFF14213D),
          ),
        ),
      ),
    );
  }
}
