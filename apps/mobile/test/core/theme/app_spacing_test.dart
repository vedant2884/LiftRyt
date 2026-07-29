import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_spacing.dart';

void main() {
  test('spacing scale is strictly increasing', () {
    const scale = [
      AppSpacing.xs,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.xl,
      AppSpacing.xxl,
    ];

    for (var i = 1; i < scale.length; i++) {
      expect(scale[i], greaterThan(scale[i - 1]));
    }
  });

  test('base unit is 8', () {
    expect(AppSpacing.sm, 8);
    expect(AppSpacing.md, 16);
  });
}
