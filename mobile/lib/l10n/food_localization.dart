import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/default_foods.dart';
import '../models/food.dart';
import '../providers/settings_provider.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';
import 'localization.dart';

/// Adapt only unchanged, application-seeded names. User names and recipes stay
/// verbatim. Existing seed IDs work immediately without rewriting server data.
String foodName(BuildContext context, Food food) =>
    localizedSeedName(context, food.id, food.name);

final _seedNameKeys = <String, String>{
  for (final seed in kDefaultFoods)
    for (final l10n in [AppLocalizationsEn(), AppLocalizationsFr()])
      localizedLabelWith(l10n, seed['name'] as String): seed['name'] as String,
};

String localizedSeedName(BuildContext context, String? id, String name) {
  if (id == null) return name;
  final canonical = _seedNameKeys[name];
  if (canonical == null) return name;
  AppSettings settings;
  try {
    settings = ProviderScope.containerOf(context, listen: false)
        .read(settingsProvider);
  } on StateError {
    return name;
  }
  return settings.defaultFoodIds.contains(id)
      ? localizedLabel(context, canonical)
      : name;
}

String foodDisplayName(BuildContext context, Food food) {
  final name = foodName(context, food);
  return food.brand != null && food.brand!.isNotEmpty
      ? '$name · ${food.brand}'
      : name;
}
