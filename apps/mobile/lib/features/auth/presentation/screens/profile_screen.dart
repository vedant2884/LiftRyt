import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile/core/error/failures.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/motion/liftryt_fade_switcher.dart';
import 'package:mobile/core/storage/hive_service.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/theme_providers.dart';
import 'package:mobile/core/utils/avatar_url.dart';
import 'package:mobile/core/utils/weight_units.dart';
import 'package:mobile/core/widgets/async_state_views.dart';
import 'package:mobile/core/widgets/liftryt/liftryt_card.dart';
import 'package:mobile/features/auth/domain/entities/user_profile.dart';
import 'package:mobile/features/auth/presentation/providers/auth_providers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// The user's personal control center — identity, preferences, data, and
/// account management, replacing Phase 1's identity-plus-logout stand-in.
/// One screen, four clearly separated sections, rather than a flat list of
/// settings: recognition over recall (each section's purpose is legible
/// from its heading alone) and a stable place for everything the rest of
/// the app defers to this tab for (theme, units).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final me = ref.watch(meProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(meProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              LiftRytFadeSwitcher(
                child: me.when(
                  data: (profile) => _ProfileBody(
                    key: const ValueKey('data'),
                    profile: profile,
                  ),
                  loading: () => const LoadingView(key: ValueKey('loading')),
                  error: (error, _) => ErrorView(
                    key: const ValueKey('error'),
                    failure: error is Failure ? error : null,
                    fallbackMessage: "Couldn't load your profile",
                    onRetry: () => ref.invalidate(meProvider),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: Text(
                  'LiftRyt',
                  style: textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withValues(
                      alpha: 0.35,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.profile, super.key});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ProfileHeader(profile: profile),
        const SizedBox(height: AppSpacing.lg),
        _PreferencesSection(profile: profile),
        const SizedBox(height: AppSpacing.md),
        const _DataSection(),
        const SizedBox(height: AppSpacing.md),
        const _AccountSection(),
      ],
    );
  }
}

class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader({required this.profile});

  final UserProfile profile;

  Future<void> _openAvatarSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => _AvatarActionsSheet(hasAvatar: profile.avatarUrl != null),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final avatarState = ref.watch(avatarControllerProvider);
    final resolvedUrl = resolveAvatarUrl(profile.avatarUrl);

    return LiftRytCard(
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: colors.surfaceElevated,
                backgroundImage: resolvedUrl != null
                    ? NetworkImage(resolvedUrl)
                    : null,
                child: resolvedUrl == null
                    ? Icon(Icons.person, color: colors.textTertiary)
                    : null,
              ),
              if (avatarState.isLoading)
                Positioned.fill(
                  child: CircleAvatar(
                    backgroundColor: colors.background.withValues(alpha: 0.6),
                    child: const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Material(
                  color: colors.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => unawaited(_openAvatarSheet(context, ref)),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.edit,
                        size: 14,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName ?? 'Athlete',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  profile.email,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Member since ${_formatMonthYear(profile.createdAt)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatMonthYear(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }
}

class _AvatarActionsSheet extends ConsumerWidget {
  const _AvatarActionsSheet({required this.hasAvatar});

  final bool hasAvatar;

  Future<void> _choosePhoto(BuildContext context, WidgetRef ref) async {
    Navigator.of(context).pop();
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    final success = await ref
        .read(avatarControllerProvider.notifier)
        .upload(picked.path);
    if (!success && context.mounted) {
      _showError(context, ref);
    }
  }

  Future<void> _removePhoto(BuildContext context, WidgetRef ref) async {
    Navigator.of(context).pop();
    final success = await ref.read(avatarControllerProvider.notifier).remove();
    if (!success && context.mounted) {
      _showError(context, ref);
    }
  }

  void _showError(BuildContext context, WidgetRef ref) {
    final failure = ref.read(avatarControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure is Failure ? failure.message : "Couldn't update your photo",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from library'),
            onTap: () => unawaited(_choosePhoto(context, ref)),
          ),
          if (hasAvatar)
            ListTile(
              leading: Icon(Icons.delete_outline, color: colors.error),
              title: Text(
                'Remove photo',
                style: TextStyle(color: colors.error),
              ),
              onTap: () => unawaited(_removePhoto(context, ref)),
            ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

class _PreferencesSection extends ConsumerWidget {
  const _PreferencesSection({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final themeMode = ref.watch(appThemeModeProvider);
    final unit = WeightUnit.fromApiValue(profile.unitPreference);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Preferences', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.md),
          Text('Theme', style: textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ThemeMode>(
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('System', softWrap: false),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Light', softWrap: false),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('Dark', softWrap: false),
              ),
            ],
            selected: {themeMode},
            onSelectionChanged: (selection) {
              unawaited(
                ref
                    .read(appThemeModeProvider.notifier)
                    .setMode(selection.first),
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Units', style: textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<WeightUnit>(
            segments: const [
              ButtonSegment(
                value: WeightUnit.kg,
                label: Text('Kilograms (kg)'),
              ),
              ButtonSegment(value: WeightUnit.lb, label: Text('Pounds (lb)')),
            ],
            selected: {unit},
            onSelectionChanged: (selection) {
              unawaited(
                ref
                    .read(updateUnitPreferenceControllerProvider.notifier)
                    .save(selection.first),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DataSection extends ConsumerWidget {
  const _DataSection();

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    final json = await ref.read(exportDataControllerProvider.notifier).export();
    if (json == null) {
      if (context.mounted) {
        final failure = ref.read(exportDataControllerProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failure is Failure
                  ? failure.message
                  : "Couldn't export your data",
            ),
          ),
        );
      }
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/liftryt-export.json');
    await file.writeAsString(json);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: 'My LiftRyt data'),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    final exportState = ref.watch(exportDataControllerProvider);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your Data', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Download everything LiftRyt has stored for you — workouts, '
            'weight history, and custom exercises — as a single file.',
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: exportState.isLoading
                  ? null
                  : () => unawaited(_exportData(context, ref)),
              icon: exportState.isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined, size: 18),
              label: const Text('Export my data'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  Future<void> _signOut(WidgetRef ref) async {
    final result = await ref.read(signOutUseCaseProvider).call();
    if (result is Ok) {
      await HiveService.clearUserScopedData();
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This permanently deletes your workouts, weight history, and '
          'custom exercises. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final deleted = await ref
        .read(deleteAccountControllerProvider.notifier)
        .delete();
    if (deleted) {
      await ref.read(signOutUseCaseProvider).call();
      await HiveService.clearUserScopedData();
    } else if (context.mounted) {
      final failure = ref.read(deleteAccountControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failure is Failure
                ? failure.message
                : "Couldn't delete your account",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final deleteState = ref.watch(deleteAccountControllerProvider);

    return LiftRytCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Account', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => unawaited(_signOut(ref)),
              child: const Text('Sign out'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: deleteState.isLoading
                  ? null
                  : () => unawaited(_confirmDeleteAccount(context, ref)),
              style: TextButton.styleFrom(foregroundColor: colors.error),
              child: deleteState.isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Delete account'),
            ),
          ),
        ],
      ),
    );
  }
}
