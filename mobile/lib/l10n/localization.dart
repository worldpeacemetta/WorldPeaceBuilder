import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import '../core/constants.dart';
import '../models/entry.dart';
import 'app_localizations.dart';
import 'app_localizations_en.dart';

export 'app_localizations.dart';

extension LocalizedContext on BuildContext {
  // Standalone widget hosts (including tests) keep the English default.
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      AppLocalizationsEn('en_US');
  String macroInitial(String key) => switch (key) {
        'carbs' => l10n.localeName.startsWith('fr') ? 'G' : 'C',
        'fat' => l10n.localeName.startsWith('fr') ? 'L' : 'F',
        _ => 'P',
      };
  String weekdayInitial(int index) =>
      dateFormat('E').format(DateTime(2026, 1, 5 + index)).substring(0, 1);
  String number(num value) =>
      NumberFormat.decimalPattern(l10n.localeName).format(value.round());
  String formatNumber(num value,
      {int decimals = 1, bool trimZeros = true, bool grouping = true}) {
    final f = NumberFormat.decimalPattern(l10n.localeName)
      ..minimumFractionDigits = trimZeros ? 0 : decimals
      ..maximumFractionDigits = decimals;
    if (!grouping) f.turnOffGrouping();
    return f.format(value);
  }

  void localizeInputs(Iterable<TextEditingController> controllers) {
    if (!l10n.localeName.startsWith('fr')) return;
    for (final c in controllers) {
      final value = double.tryParse(c.text.trim().replaceAll(',', '.'));
      if (value != null && value.isFinite) {
        c.text = formatNumber(value, decimals: 2, grouping: false);
      }
    }
  }

  DateFormat dateFormat(String pattern) {
    final french = l10n.localeName.startsWith('fr');
    final localized = french
        ? switch (pattern) {
            'MMM d' => 'd MMM',
            'MMM d, yyyy' => 'd MMM yyyy',
            'EEEE, MMMM d' => 'EEEE d MMMM',
            'EEEE, MMM d' => 'EEEE d MMM',
            'EEE, MMM d' => 'EEE d MMM',
            'M/d' => 'dd/MM',
            _ => pattern,
          }
        : pattern;
    return DateFormat(localized, l10n.localeName);
  }

  String dateDisplay(String iso) =>
      dateFormat('MMM d').format(DateTime.parse(iso));
  String dateFull(String iso) =>
      dateFormat('EEEE, MMMM d').format(DateTime.parse(iso));
  String weekRange(String iso) {
    final d = DateTime.parse(iso);
    final mon = d.subtract(Duration(days: d.weekday - 1));
    return '${dateFormat('MMM d').format(mon)} – ${dateFormat('MMM d').format(mon.add(const Duration(days: 6)))}';
  }
}

/// Resolve application-owned labels only. Never pass user-authored names here.
String localizedLabel(BuildContext context, String label) =>
    localizedLabelWith(context.l10n, label);
String localizedLabelWith(AppLocalizations l10n, String label) =>
    switch (label) {
      "Food & Macro Journal" => l10n.foodMacroJournal,
      "Fruit" => l10n.fruit,
      "Vegetable" => l10n.vegetable,
      "Meat" => l10n.meat,
      "Egg & Egg Products" => l10n.eggEggProducts,
      "Fish & Seafood" => l10n.fishSeafood,
      "Plant Protein" => l10n.plantProtein,
      "Supplements" => l10n.supplements,
      "Bread & Bakery" => l10n.breadBakery,
      "Cereals" => l10n.cereals,
      "Grains" => l10n.grains,
      "Nuts & Seeds" => l10n.nutsSeeds,
      "Milk" => l10n.milk,
      "Yogurt" => l10n.yogurt,
      "Cheese" => l10n.cheese,
      "Creams & Butters" => l10n.creamsButters,
      "Cooking Oil" => l10n.cookingOil,
      "Dressing" => l10n.dressing,
      "Home Recipe" => l10n.homeRecipe,
      "Outside Meal" => l10n.outsideMeal,
      "Sweet" => l10n.sweet,
      "Beverage" => l10n.beverage,
      "Other" => l10n.other,
      "Train / Rest Days" => l10n.trainRestDays,
      "Bulking" => l10n.bulking,
      "Cutting" => l10n.cutting,
      "Maintenance" => l10n.maintenance,
      "Calories" => l10n.calories,
      "Protein" => l10n.protein,
      "Carbs" => l10n.carbs,
      "Fat" => l10n.fat,
      "Tomato" => l10n.tomato,
      "Broccoli" => l10n.broccoli,
      "Spinach" => l10n.spinach,
      "Carrot" => l10n.carrot,
      "Cucumber" => l10n.cucumber,
      "Red Bell Pepper" => l10n.redBellPepper,
      "Onion" => l10n.onion,
      "Zucchini" => l10n.zucchini,
      "Sweet Potato" => l10n.sweetPotato,
      "Lettuce" => l10n.lettuce,
      "Apple" => l10n.apple,
      "Banana" => l10n.banana,
      "Orange" => l10n.orange,
      "Strawberry" => l10n.strawberry,
      "Blueberry" => l10n.blueberry,
      "Mango" => l10n.mango,
      "Grapes" => l10n.grapes,
      "Chicken Breast (cooked)" => l10n.chickenBreastCooked,
      "Egg" => l10n.egg,
      "Salmon" => l10n.salmon,
      "Tuna (canned)" => l10n.tunaCanned,
      "White Rice (cooked)" => l10n.whiteRiceCooked,
      "Pasta (cooked)" => l10n.pastaCooked,
      "Oats" => l10n.oats,
      "Whole Wheat Bread" => l10n.wholeWheatBread,
      "Greek Yogurt" => l10n.greekYogurt,
      "Whole Milk" => l10n.wholeMilk,
      "Cheddar Cheese" => l10n.cheddarCheese,
      "Chickpeas (cooked)" => l10n.chickpeasCooked,
      "Lentils (cooked)" => l10n.lentilsCooked,
      "Black Beans (cooked)" => l10n.blackBeansCooked,
      "Olive Oil" => l10n.oliveOil,
      "Whey Protein (1 scoop)" => l10n.wheyProtein1Scoop,
      "Week Logger" => l10n.weekLogger,
      "Log food 7 days in a row" => l10n.logFood7DaysInARow,
      "Logging Streaks" => l10n.loggingStreaks,
      "Fortnight Logger" => l10n.fortnightLogger,
      "Log food 14 days in a row" => l10n.logFood14DaysInARow,
      "Monthly Logger" => l10n.monthlyLogger,
      "Log food 30 days in a row" => l10n.logFood30DaysInARow,
      "Quarterly Logger" => l10n.quarterlyLogger,
      "Log food 90 days in a row" => l10n.logFood90DaysInARow,
      "Protein Week" => l10n.proteinWeek,
      "Hit protein goal 7 days in a row" => l10n.hitProteinGoal7DaysInARow,
      "Protein Streaks" => l10n.proteinStreaks,
      "Protein Fortnight" => l10n.proteinFortnight,
      "Hit protein goal 14 days in a row" => l10n.hitProteinGoal14DaysInARow,
      "Protein Month" => l10n.proteinMonth,
      "Hit protein goal 30 days in a row" => l10n.hitProteinGoal30DaysInARow,
      "Protein Quarter" => l10n.proteinQuarter,
      "Hit protein goal 90 days in a row" => l10n.hitProteinGoal90DaysInARow,
      "Green Week" => l10n.greenWeek,
      "Log a veggie & fruit daily, 7 days" => l10n.logAVeggieFruitDaily7Days,
      "Special" => l10n.special,
      "First Step" => l10n.firstStep,
      "Log your first food" => l10n.logYourFirstFood,
      "Logging Milestones" => l10n.loggingMilestones,
      "10 Days Logged" => l10n.message10DaysLogged,
      "Log food on 10 different days" => l10n.logFoodOn10DifferentDays,
      "30 Days Logged" => l10n.message30DaysLogged,
      "Log food on 30 different days" => l10n.logFoodOn30DifferentDays,
      "100 Days Logged" => l10n.message100DaysLogged,
      "Log food on 100 different days" => l10n.logFoodOn100DifferentDays,
      "Protein Hit" => l10n.proteinHit,
      "Reach protein goal for the first time" =>
        l10n.reachProteinGoalForTheFirstTime,
      "Protein Milestones" => l10n.proteinMilestones,
      "10 Protein Days" => l10n.message10ProteinDays,
      "Hit protein goal on 10 days" => l10n.hitProteinGoalOn10Days,
      "20 Protein Days" => l10n.message20ProteinDays,
      "Hit protein goal on 20 days" => l10n.hitProteinGoalOn20Days,
      "50 Protein Days" => l10n.message50ProteinDays,
      "Hit protein goal on 50 days" => l10n.hitProteinGoalOn50Days,
      "100 Protein Days" => l10n.message100ProteinDays,
      "Hit protein goal on 100 days" => l10n.hitProteinGoalOn100Days,
      "Perfect Day" => l10n.perfectDay,
      "All macros in range on the same day" =>
        l10n.allMacrosInRangeOnTheSameDay,
      "Perfect Days" => l10n.perfectDays,
      "Hat Trick" => l10n.hatTrick,
      "3 perfect days" => l10n.message3PerfectDays,
      "Perfect Week" => l10n.perfectWeek,
      "7 perfect days" => l10n.message7PerfectDays,
      "Perfect Month" => l10n.perfectMonth,
      "30 perfect days" => l10n.message30PerfectDays,
      "Eat the Rainbow" => l10n.eatTheRainbow,
      "Log a vegetable or fruit" => l10n.logAVegetableOrFruit,
      "Food Collector" => l10n.foodCollector,
      "Add 10 foods to your database" => l10n.add10FoodsToYourDatabase,
      "Food Database" => l10n.foodDatabase,
      "Food Enthusiast" => l10n.foodEnthusiast,
      "Add 25 foods to your database" => l10n.add25FoodsToYourDatabase,
      "Food Expert" => l10n.foodExpert,
      "Add 50 foods to your database" => l10n.add50FoodsToYourDatabase,
      "Food Nerd" => l10n.foodNerd,
      "Add 100 foods to your database" => l10n.add100FoodsToYourDatabase,
      "Food Encyclopaedia" => l10n.foodEncyclopaedia,
      "Add 200 foods to your database" => l10n.add200FoodsToYourDatabase,
      "Home Chef" => l10n.homeChef,
      "Create your first home recipe" => l10n.createYourFirstHomeRecipe,
      "Breakfast" => l10n.breakfast,
      "Lunch" => l10n.lunch,
      "Dinner" => l10n.dinner,
      "Snack" => l10n.snack,
      "Cal" => l10n.cal,
      "Pro" => l10n.pro,
      "Carb" => l10n.carb,
      "PROTEIN" => l10n.protein2,
      "CARBS" => l10n.carbs2,
      "FAT" => l10n.fat2,
      "Log" => l10n.log,
      "Dashboard" => l10n.dashboard,
      "Mediterranean chicken bowl" => l10n.mediterraneanChickenBowl,
      "Greek yogurt, berries & granola" => l10n.greekYogurtBerriesGranola,
      "Miso salmon, rice & edamame" => l10n.misoSalmonRiceEdamame,
      "Avocado & soft-boiled egg toast" => l10n.avocadoSoftBoiledEggToast,
      "Roasted sweet potato & chickpeas" => l10n.roastedSweetPotatoChickpeas,
      "Roasted tomato & burrata pasta" => l10n.roastedTomatoBurrataPasta,
      "Ginger-lime tofu & soba" => l10n.gingerLimeTofuSoba,
      "Foods" => l10n.foods,
      "Profile" => l10n.profile,
      "Male" => l10n.male,
      "Female" => l10n.female,
      "Sedentary (desk job)" => l10n.sedentaryDeskJob,
      "Light (1–3×/week)" => l10n.light13Week,
      "Moderate (3–5×/week)" => l10n.moderate35Week,
      "Active (6–7×/week)" => l10n.active67Week,
      "Very active (2×/day)" => l10n.veryActive2Day,
      "Other / prefer not to say" => l10n.otherPreferNotToSay,
      "Train Day" => l10n.trainDay,
      "Rest Day" => l10n.restDay,
      "Meal journal and portions" => l10n.mealJournalAndPortions,
      "Foods and recipes" => l10n.foodsAndRecipes,
      "Nutrition goals and schedule" => l10n.nutritionGoalsAndSchedule,
      "Body measurements and weight history" =>
        l10n.bodyMeasurementsAndWeightHistory,
      _ => label,
    };

Map<String, String> localizedCategoryLabels(BuildContext c) =>
    categoryLabels.map((k, v) => MapEntry(k, localizedLabel(c, v)));
Map<String, String> localizedMealLabels(BuildContext c) =>
    mealLabels.map((k, v) => MapEntry(k, localizedLabel(c, v)));
Map<String, String> localizedSetupModeLabels(BuildContext c) =>
    setupModeLabels.map((k, v) => MapEntry(k, localizedLabel(c, v)));
Map<String, String> localizedMacroLabels(BuildContext c) =>
    macroLabels.map((k, v) => MapEntry(k, localizedLabel(c, v)));
String localizedMeal(BuildContext c, String key) =>
    c.l10n.localeName.startsWith('fr')
        ? (localizedMealLabels(c)[key] ?? key)
        : key;
