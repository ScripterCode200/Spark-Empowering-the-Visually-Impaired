import 'package:flutter/material.dart';

import '../../core/theme/spark_theme.dart';

/// Calm central voice orb exceeding 64dp touch target and honoring [reduceMotion].
class VoicePulseOrb extends StatefulWidget {
  const VoicePulseOrb({
    super.key,
    required this.onTap,
    required this.isActive,
    required this.reduceMotion,
    required this.semanticLabel,
    required this.semanticHint,
    this.icon = Icons.mic_rounded,
    this.size = 148,
  });

  final VoidCallback onTap;
  final bool isActive;
  final bool reduceMotion;
  final String semanticLabel;
  final String semanticHint;
  final IconData icon;
  final double size;

  @override
  State<VoicePulseOrb> createState() => _VoicePulseOrbState();
}

class _VoicePulseOrbState extends State<VoicePulseOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant VoicePulseOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion ||
        oldWidget.isActive != widget.isActive) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.reduceMotion) {
      _controller.stop();
      _controller.value = 0.0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final pulse = widget.reduceMotion ? 0.0 : _controller.value;
          final outerSize =
              widget.size + (widget.isActive ? 36 : 24) + (pulse * 14);
          final midSize = widget.size + 14 + (pulse * 6);

          return SizedBox(
            width: widget.size + 52,
            height: widget.size + 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: outerSize,
                  height: outerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (widget.isActive ? palette.accent : palette.primary)
                        .withValues(alpha: palette.isHighContrast ? 0.22 : 0.10),
                  ),
                ),
                Container(
                  width: midSize,
                  height: midSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (widget.isActive ? palette.accent : palette.primary)
                        .withValues(alpha: palette.isHighContrast ? 0.34 : 0.18),
                  ),
                ),
                child!,
              ],
            ),
          );
        },
        child: Material(
          color: widget.isActive ? palette.accent : palette.primary,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: widget.onTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.isHighContrast
                      ? palette.textPrimary
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: Icon(
                widget.icon,
                size: widget.size * 0.42,
                color: widget.isActive ? palette.onAccent : palette.onPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
