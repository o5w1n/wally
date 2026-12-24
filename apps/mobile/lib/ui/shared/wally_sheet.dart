import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Light status-bar icons while a sheet is open: the scrim darkens whatever
/// sits under the status bar, in both themes.
const _overScrim = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);

/// A sheet's top bar: a quiet way out on the left, the title centred on the
/// sheet even when large text widens the buttons, and an optional action.
class WallySheetHeader extends StatelessWidget {
  const WallySheetHeader({
    super.key,
    required this.leading,
    required this.title,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(24) + 32,
      child: NavigationToolbar(
        leading: leading,
        // One line always: at the largest sizes the title shrinks rather
        // than breaking mid-word between the buttons.
        middle: FittedBox(
          fit: BoxFit.scaleDown,
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
        ),
        trailing: trailing,
        middleSpacing: 8,
      ),
    );
  }
}

/// The muted text button that closes or cancels a sheet.
class WallySheetDismissButton extends StatelessWidget {
  const WallySheetDismissButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        // The label, not its padding, sits on the sheet's margin.
        padding: EdgeInsets.zero,
        alignment: AlignmentDirectional.centerStart,
        foregroundColor: WallyTheme.semanticOf(context).mutedText,
      ),
      child: Text(label),
    );
  }
}

/// Opens a Wally bottom sheet on the root navigator: scroll-controlled,
/// inside the safe area, with the shared drawer motion.
Future<T?> showWallySheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final localizations = MaterialLocalizations.of(context);
  return navigator.push(
    _WallySheetRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
      sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
      backgroundColor: backgroundColor,
    ),
  );
}

/// The style has to sit on the scrim: the sheet itself is clipped to its
/// rounded shape, so an annotation inside it never reaches the status bar.
class _WallySheetRoute<T> extends ModalBottomSheetRoute<T> {
  _WallySheetRoute({
    required super.builder,
    required super.capturedThemes,
    required super.isScrollControlled,
    required super.useSafeArea,
    required super.barrierLabel,
    required super.barrierOnTapHint,
    required super.modalBarrierColor,
    required super.sheetAnimationStyle,
    super.backgroundColor,
  });

  @override
  Widget buildModalBarrier() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _overScrim,
      child: super.buildModalBarrier(),
    );
  }
}
