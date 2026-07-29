import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_radius.dart';
import 'package:mobile/core/theme/app_spacing.dart';

/// The app's brandmark: the logo image with the "LIFTRYT" wordmark beneath
/// it. The source art is a self-contained dark badge (its own background,
/// not transparent), so it reads correctly in both light and dark theme
/// without needing a separate variant per theme.
class LiftRytLogo extends StatelessWidget {
  const LiftRytLogo({this.fontSize = 20, super.key});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final markSize = fontSize * 3.2;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Image.asset(
            'assets/icon/logo_square.png',
            width: markSize,
            height: markSize,
          ),
        ),
        SizedBox(height: fontSize * 0.3 + AppSpacing.xs),
        Text(
          'LIFTRYT',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}
