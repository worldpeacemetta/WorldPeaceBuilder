import '../l10n/localization.dart';
import 'package:flutter/material.dart';

import '../models/food.dart';
import '../widgets/at_table.dart';
import '../widgets/food_saved_sheet.dart';

class FoodSavedPreview extends StatefulWidget {
  const FoodSavedPreview({super.key});

  @override
  State<FoodSavedPreview> createState() => _FoodSavedPreviewState();
}

class _FoodSavedPreviewState extends State<FoodSavedPreview> {
  static const _sample = Food(
    id: 'preview',
    userId: 'preview',
    name: 'Avocado & egg toast',
    unit: 'perServing',
    kcal: 340,
    fat: 16,
    carbs: 33,
    protein: 16,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showConfirmation();
    });
  }

  void _showConfirmation() {
    showFoodSavedSheet(context, _sample, atTable: true);
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: AtTable.theme(Theme.of(context)),
        child: Scaffold(
          body: Center(
            child: FilledButton.icon(
              onPressed: _showConfirmation,
              icon: const Icon(Icons.replay_rounded),
              label: Text(context.l10n.replayAnimation),
            ),
          ),
        ),
      );
}
