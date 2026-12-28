import 'package:flutter/material.dart';
import '../l10n/localization.dart';

import '../theme.dart';
import 'at_table.dart';

Future<void> showProfileDrawer(
  BuildContext context, {
  required String title,
  required bool atTable,
  required WidgetBuilder builder,
  String? closeLabel,
}) {
  final base = Theme.of(context);
  final theme = atTable ? AtTable.theme(base) : base;

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    enableDrag: true,
    showDragHandle: true,
    backgroundColor: theme.extension<AppColorScheme>()!.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (context) => Theme(
      data: theme,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: atTable
                          ? AtTable.display(context, 37)
                          : theme.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: closeLabel ?? context.l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(child: Builder(builder: builder)),
          ],
        ),
      ),
    ),
  );
}
