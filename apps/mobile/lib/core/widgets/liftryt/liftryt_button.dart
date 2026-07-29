import 'package:flutter/material.dart';
import 'package:mobile/core/motion/app_motion.dart';
import 'package:mobile/core/motion/motion_context.dart';
import 'package:mobile/core/theme/app_colors.dart';

enum LiftRytButtonVariant { primary, outlined, text }

/// Wraps `ElevatedButton`/`OutlinedButton`/`TextButton` behind one API so
/// every button in the app shares sizing, loading behavior, and press
/// feedback — the app's `splashFactory` is globally `NoSplash`, so
/// without this a button has *no* press feedback at all. `LiftRytButton`
/// supplies its own (a slight press-scale), driven by the button's own
/// `statesController` rather than a wrapping `GestureDetector` — a
/// second tap recognizer layered on top of the button's own would
/// compete with it in the same gesture arena.
class LiftRytButton extends StatefulWidget {
  const LiftRytButton({
    required this.onPressed,
    required this.child,
    this.variant = LiftRytButtonVariant.primary,
    this.fullWidth = false,
    this.loading = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final LiftRytButtonVariant variant;
  final bool fullWidth;

  /// Auto-disables the button and swaps [child] for a small spinner —
  /// replaces the hand-rolled `isBusy ? spinner : Text(...)` ternary
  /// previously duplicated across a couple of screens.
  final bool loading;

  @override
  State<LiftRytButton> createState() => _LiftRytButtonState();
}

class _LiftRytButtonState extends State<LiftRytButton> {
  final _statesController = WidgetStatesController();
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _statesController.addListener(_handleStatesChanged);
  }

  void _handleStatesChanged() {
    final pressed = _statesController.value.contains(WidgetState.pressed);
    if (pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  void dispose() {
    _statesController
      ..removeListener(_handleStatesChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: switch (widget.variant) {
                LiftRytButtonVariant.primary => context.colors.onPrimary,
                LiftRytButtonVariant.outlined ||
                LiftRytButtonVariant.text => context.colors.textPrimary,
              },
            ),
          )
        : widget.child;

    final onPressed = widget.loading ? null : widget.onPressed;

    final button = switch (widget.variant) {
      LiftRytButtonVariant.primary => ElevatedButton(
        statesController: _statesController,
        onPressed: onPressed,
        child: child,
      ),
      LiftRytButtonVariant.outlined => OutlinedButton(
        statesController: _statesController,
        onPressed: onPressed,
        child: child,
      ),
      LiftRytButtonVariant.text => TextButton(
        statesController: _statesController,
        onPressed: onPressed,
        child: child,
      ),
    };

    final sized = widget.fullWidth
        ? SizedBox(width: double.infinity, child: button)
        : button;

    return AnimatedScale(
      scale: _pressed ? 0.97 : 1,
      duration: context.motionDuration(AppMotion.fast),
      curve: AppMotion.standard,
      child: sized,
    );
  }
}
