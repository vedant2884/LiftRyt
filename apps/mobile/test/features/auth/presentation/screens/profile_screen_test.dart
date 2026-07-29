import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/theme_providers.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:mobile/features/auth/presentation/screens/profile_screen.dart';

final _profile = UserProfile(
  id: 1,
  email: 'athlete@example.com',
  displayName: 'Test Athlete',
  avatarUrl: null,
  unitPreference: 'kg',
  createdAt: DateTime(2026, 3, 10),
);

class _FakeAppThemeMode extends AppThemeMode {
  @override
  ThemeMode build() => ThemeMode.system;
}

Widget _harness(FutureOr<UserProfile> Function(Ref ref) build) {
  return ProviderScope(
    overrides: [
      meProvider.overrideWith(build),
      appThemeModeProvider.overrideWith(_FakeAppThemeMode.new),
    ],
    child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
  );
}

void main() {
  testWidgets('shows a loading indicator while the profile is fetching', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((ref) => Completer<UserProfile>().future));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows a retry action when the profile fails to load', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness((ref) => Future<UserProfile>.error(const NetworkFailure())),
    );
    await tester.pumpAndSettle();

    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);
  });

  testWidgets(
    'shows identity, preferences, data, and account sections once loaded',
    (tester) async {
      await tester.pumpWidget(_harness((ref) async => _profile));
      await tester.pumpAndSettle();

      expect(find.text('Test Athlete'), findsOneWidget);
      expect(find.text('athlete@example.com'), findsOneWidget);
      expect(find.text('Member since March 2026'), findsOneWidget);
      expect(find.text('Preferences'), findsOneWidget);
      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('Units'), findsOneWidget);
      expect(find.text('Your Data'), findsOneWidget);
      expect(find.text('Export my data'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
      expect(find.text('Delete account'), findsOneWidget);
    },
  );

  testWidgets('deleting the account asks for confirmation first', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((ref) async => _profile));
    await tester.pumpAndSettle();

    // The Account section sits below the fold on the default test
    // viewport, and is the last item in the list — `ensureVisible` (not
    // `scrollUntilVisible`) is the correct tool here since the widget
    // already exists in the tree and just needs scrolling fully into
    // view, right up against the viewport's bottom edge.
    await tester.ensureVisible(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();

    expect(find.text('Delete your account?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Delete your account?'), findsNothing);
  });
}
