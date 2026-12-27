import '../l10n/localization.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'at_table_traced_check.dart';

/// The time a confirmed submission stays visible before its sheet closes.
const atTableConfirmationDuration = Duration(milliseconds: 650);

class AtTableCommitButton extends StatelessWidget {
  const AtTableCommitButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.saving,
    required this.confirmed,
    this.logging = false,
    this.oliveConfirmation = false,
    this.secondary = false,
    this.progressLabel,
    this.confirmationLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool saving;
  final bool confirmed;
  final bool logging;
  final bool oliveConfirmation;
  final bool secondary;
  final String? progressLabel;
  final String? confirmationLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColorScheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final inFlight = saving && !confirmed;
    final olive = confirmed && (logging || oliveConfirmation);
    final subtle = secondary && !confirmed;
    final foreground = olive
        ? (dark ? const Color(0xFF202C1C) : const Color(0xFFFFF9F0))
        : subtle
            ? colors.kcalColor
            : theme.colorScheme.onPrimary;
    final background = olive
        ? colors.proteinColor
        : subtle
            ? Colors.transparent
            : Color.lerp(
                colors.kcalColor,
                colors.textPrimary,
                confirmed
                    ? 0.22
                    : inFlight
                        ? 0.09
                        : 0)!;
    final status = confirmed
        ? confirmationLabel ??
            (logging ? context.l10n.foodLogged : context.l10n.changesSaved)
        : inFlight
            ? progressLabel ??
                (logging ? context.l10n.logging : context.l10n.saving)
            : label;
    final locked = saving || confirmed;

    return Semantics(
      liveRegion: locked,
      child: FilledButton(
        onPressed: locked ? null : onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(51),
          shape: const StadiumBorder(),
          foregroundColor: foreground,
          backgroundColor: background,
          disabledForegroundColor: locked ? foreground : null,
          disabledBackgroundColor: locked ? background : null,
          animationDuration:
              reducedMotion ? Duration.zero : const Duration(milliseconds: 180),
        ),
        child: AnimatedSwitcher(
          duration:
              reducedMotion ? Duration.zero : const Duration(milliseconds: 160),
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.center,
            children: [
              for (final child in previous) ExcludeSemantics(child: child),
              if (current != null) current,
            ],
          ),
          child: Row(
            key: ValueKey(status),
            mainAxisSize: MainAxisSize.min,
            children: [
              if (confirmed)
                AtTableTracedCheck(
                  key: const ValueKey('at-table-traced-check'),
                  color: foreground,
                )
              else if (inFlight)
                if (reducedMotion)
                  const Icon(Icons.hourglass_top_rounded, size: 18)
                else
                  SizedBox.square(
                    dimension: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: foreground,
                      backgroundColor: foreground.withValues(alpha: 0.33),
                    ),
                  ),
              if (locked) const SizedBox(width: 8),
              Flexible(child: Text(status, textAlign: TextAlign.center)),
            ],
          ),
        ),
      ),
    );
  }
}
