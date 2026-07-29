import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/error/result.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/exercises/presentation/providers/exercise_providers.dart';

/// Optimistic toggle: flips instantly, syncs in the background, and
/// reverts silently if the sync fails — favoriting should never feel like
/// it's "loading." Mirrors the Workout Logger's set-completion button,
/// which makes the same trade-off for the same reason.
class FavoriteStarButton extends ConsumerStatefulWidget {
  const FavoriteStarButton({
    required this.exerciseId,
    required this.isFavorite,
    super.key,
  });

  final int exerciseId;
  final bool isFavorite;

  @override
  ConsumerState<FavoriteStarButton> createState() => _FavoriteStarButtonState();
}

class _FavoriteStarButtonState extends ConsumerState<FavoriteStarButton> {
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
  }

  @override
  void didUpdateWidget(covariant FavoriteStarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFavorite != widget.isFavorite) {
      _isFavorite = widget.isFavorite;
    }
  }

  Future<void> _toggle() async {
    final next = !_isFavorite;
    setState(() => _isFavorite = next);

    final result = await ref
        .read(toggleFavoriteUseCaseProvider)
        .call(widget.exerciseId, isFavorite: next);

    result.when(
      ok: (_) {
        ref
          ..invalidate(exerciseSearchProvider)
          ..invalidate(recentExercisesProvider)
          ..invalidate(exerciseDetailProvider(widget.exerciseId));
      },
      err: (_) {
        if (mounted) setState(() => _isFavorite = !next);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return IconButton(
      icon: Icon(_isFavorite ? Icons.star : Icons.star_border),
      color: _isFavorite ? colors.primary : colors.textTertiary,
      tooltip: _isFavorite ? 'Remove from favorites' : 'Add to favorites',
      onPressed: () => unawaited(_toggle()),
    );
  }
}
