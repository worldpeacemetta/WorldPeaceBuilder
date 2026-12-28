import '../l10n/localization.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

class AtTableSwipeActions extends StatelessWidget {
  const AtTableSwipeActions({
    super.key,
    required this.onEdit,
    required this.onDelete,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return ColoredBox(
      color: cs.card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 8, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _SwipeAction(
                label: context.l10n.edit,
                icon: Icons.edit_outlined,
                background: cs.bg,
                foreground: cs.textPrimary,
                border: cs.border,
                onPressed: onEdit,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _SwipeAction(
                label: context.l10n.delete,
                icon: Icons.delete_outline,
                background: Color.alphaBlend(
                  cs.kcalColor.withValues(alpha: 0.12),
                  cs.card,
                ),
                foreground: cs.kcalColor,
                onPressed: onDelete,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeAction extends StatelessWidget {
  const _SwipeAction({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.border,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final Color? border;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: border == null ? null : BorderSide(color: border!),
        backgroundColor: background,
        foregroundColor: foreground,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
