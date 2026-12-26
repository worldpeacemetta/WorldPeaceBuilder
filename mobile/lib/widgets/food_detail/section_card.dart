import 'package:flutter/material.dart';

import '../../theme.dart';
import '../at_table.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.atTable = false,
  });
  final String title;
  final Widget child;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cs.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            atTable ? title : title.toUpperCase(),
            style: atTable
                ? AtTable.display(context, 30)
                : TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: cs.textMuted,
                    letterSpacing: 1.0,
                  ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
