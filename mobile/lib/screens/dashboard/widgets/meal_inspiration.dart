import '../../../l10n/food_localization.dart';
import '../../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../providers/smart_insight_provider.dart';
import '../../../widgets/add_entry_sheet.dart';
import '../../../widgets/at_table_pictogram.dart';

import '../../../theme.dart';
import '../../../widgets/at_table.dart';

const _dishes = [
  ('mediterranean-bowl.jpg', 'Mediterranean chicken bowl'),
  (
    'meal_inspiration/greek-yogurt-granola.jpg',
    'Greek yogurt, berries & granola'
  ),
  ('meal_inspiration/miso-salmon-rice.jpg', 'Miso salmon, rice & edamame'),
  ('meal_inspiration/avocado-egg-toast.jpg', 'Avocado & soft-boiled egg toast'),
  (
    'meal_inspiration/sweet-potato-chickpeas.jpg',
    'Roasted sweet potato & chickpeas'
  ),
  (
    'meal_inspiration/burrata-tomato-pasta.jpg',
    'Roasted tomato & burrata pasta'
  ),
  ('meal_inspiration/ginger-lime-tofu-soba.jpg', 'Ginger-lime tofu & soba'),
];

class MealInspiration extends StatelessWidget {
  const MealInspiration({super.key, required this.date});

  final String date;

  @override
  Widget build(BuildContext context) {
    final day = DateTime.parse('${date}T00:00:00Z');
    final index = day.difference(DateTime.utc(1970)).inDays % _dishes.length;
    final (asset, title) = _dishes[index];
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.elliptical(100, 26),
        bottom: Radius.circular(15),
      ),
      child: Stack(
        children: [
          ExcludeSemantics(
            child: Image.asset(
              'assets/at_table/$asset',
              width: double.infinity,
              height: 164,
              fit: BoxFit.cover,
              alignment: const Alignment(0, 0.13),
              errorBuilder: (_, __, ___) => ColoredBox(
                color: AppColorScheme.of(context).card,
                child: const SizedBox(width: double.infinity, height: 164),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xE6201009)],
                  stops: [.30, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 15,
            right: 15,
            bottom: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.mealInspiration,
                  style:
                      const TextStyle(color: Color(0xFFFFF1DF), fontSize: 11),
                ),
                Text(
                  localizedLabel(context, title),
                  style: AtTable.display(context, 30)
                      .copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _illustrations = {
  'breakfast': (
    tone: AtTablePictogramTone.ochre,
    background: Color(0xfff5dfac),
    svg:
        '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 140 110" stroke="currentColor" stroke-width="1.8" fill="none" stroke-linecap="round" stroke-linejoin="round">
<circle cx="70" cy="55" r="44" fill="white" fill-opacity=".25" stroke="none"/>
<path d="M32 47h64v16q0 21-22 21H54Q32 84 32 63ZM96 49h7q22 0 6 17-4 4-13 4M19 85h99l-15 6H35ZM50 39q-7-6 0-13t0-13M67 39q-7-6 0-13t0-13M82 39q-7-6 0-13M39 54h50M39 60q0 12 9 16M55 78h5M44 96h49M111 22v10m-5-5h10M28 34v9m-4-4h8"/>
</svg>'''
  ),
  'lunch': (
    tone: AtTablePictogramTone.sage,
    background: Color(0xffdbe2c7),
    svg:
        '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 140 110" stroke="currentColor" stroke-width="1.8" fill="none" stroke-linecap="round" stroke-linejoin="round">
<circle cx="70" cy="55" r="44" fill="white" fill-opacity=".25" stroke="none"/>
<path d="M23 52h94Q112 86 82 86H58Q28 86 23 52ZM28 59h84M46 91h48M39 96h62M66 51Q41 52 38 25Q63 27 66 51ZM72 51Q73 21 102 19Q99 49 72 51ZM72 51L93 29M66 51L48 35M69 37V20M35 64q5 11 15 13M55 79h5M111 22v10m-5-5h10M28 34v9m-4-4h8"/>
</svg>'''
  ),
  'dinner': (
    tone: AtTablePictogramTone.brick,
    background: Color(0xffefd2bc),
    svg:
        '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 140 110" stroke="currentColor" stroke-width="1.8" fill="none" stroke-linecap="round" stroke-linejoin="round">
<circle cx="70" cy="55" r="44" fill="white" fill-opacity=".16" stroke="none"/>
<path d="M25 92Q68 98 117 92M40 97h60M52 100h34" stroke-width="1"/>
<path d="M64 34q-9-11 5-11t5 11" fill="#fff3d8"/>
<path d="M24 77Q26 34 69 33Q109 34 114 77Z" fill="white" fill-opacity=".28"/>
<path d="M32 68Q36 48 53 43M31 72l.2-1M59 40l4-1"/>
<path d="M17 77H122L110 87Q68 91 29 87Z" fill="white" fill-opacity=".28"/>
<path d="M24 81h91M36 85h36M29 73h82" stroke-width="1"/>
<path d="M101 25q0 10 8 10-8 0-8 10 0-10-8-10 8 0 8-10ZM115 18v10m-5-5h10M28 34v9m-4-4h8"/>
<path stroke-width=".95" d="M105 72l1.6 -2"/><path stroke-width=".95" d="M102 72l3.2 -4"/><path stroke-width=".95" d="M99 72l4.800000000000001 -6"/><path stroke-width=".95" d="M96 72l6.4 -8"/><path stroke-width=".95" d="M93 72l8.0 -10"/><path stroke-width=".95" d="M90 72l9 -12"/><path stroke-width=".95" d="M87 72l9 -12"/><path stroke-width=".95" d="M84 72l9 -12"/><path stroke-width=".95" d="M81 72l9 -12"/><path stroke-width=".95" d="M78 72l9 -12"/>
</svg>'''
  ),
  'snack': (
    tone: AtTablePictogramTone.plum,
    background: Color(0xffefd7df),
    svg:
        '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 140 110" stroke="currentColor" stroke-width="1.8" fill="none" stroke-linecap="round" stroke-linejoin="round">
<circle cx="70" cy="55" r="44" fill="white" fill-opacity=".25" stroke="none"/>
<path d="M70 39C28 13 22 70 48 87Q57 94 70 87Q97 101 109 60Q86 58 102 36Q88 29 70 39ZM70 39Q68 23 59 16M72 30Q75 13 96 14Q89 31 72 30ZM42 59Q42 47 51 44M43 65l1 3M43 94h54M55 98h30M111 22v10m-5-5h10M28 34v9m-4-4h8"/>
</svg>'''
  ),
};

class TodayInspiration extends ConsumerWidget {
  const TodayInspiration({super.key, required this.date});
  final String date;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(dailyIdeasProvider(date)).asData?.value;
    final ideas = result?.suggestions;
    final preferred =
        suggestedMeal(typical: result?.typicalMinutes ?? const {});
    final order = switch (preferred) {
      'breakfast' => ['breakfast', 'lunch', 'dinner', 'snack'],
      'lunch' => ['lunch', 'dinner', 'snack'],
      'dinner' => ['dinner', 'snack'],
      _ => ['snack', 'dinner'],
    };
    final meal = order.where((m) => ideas?[m]?.isNotEmpty == true).firstOrNull;
    if (meal == null) return MealInspiration(date: date);
    final idea = ideas![meal]!.first;
    final art = _illustrations[meal]!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = Color(dark ? art.tone.darkInk : art.tone.lightInk);
    final text =
        TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600);
    return Material(
        color: dark ? Color(art.tone.darkSurface) : art.background,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(
            top: Radius.elliptical(100, 26), bottom: Radius.circular(15)),
        child: InkWell(
          onTap: () => showAddEntrySheet(context, ref, date,
              initialMeal: meal, ideas: ideas),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 19, 17, 14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(
                                context.l10n.suggestionForMeal(
                                    localizedMeal(context, meal)),
                                style: text),
                            Text(context.l10n.basedOnYourJournalAndDailyGoals,
                                style: text),
                            const SizedBox(height: 8),
                            Text(
                                idea.items
                                    .map((e) => foodName(context, e.food))
                                    .join(', '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AtTable.display(context, 31)
                                    .copyWith(color: color, height: 1.04)),
                          ])),
                      SvgPicture.string(art.svg,
                          width:
                              MediaQuery.sizeOf(context).width < 360 ? 82 : 116,
                          theme: SvgTheme(currentColor: color),
                          excludeFromSemantics: true),
                    ]),
                    Divider(height: 22, color: color.withValues(alpha: .28)),
                    Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Text(
                              context.l10n.valueKcalValueGProtein(
                                  (context.number(idea.totalMacros.kcal))
                                      .toString(),
                                  (context.number(idea.totalMacros.protein))
                                      .toString()),
                              style:
                                  text.copyWith(fontWeight: FontWeight.normal)),
                          Text(
                              context.l10n.reviewValue(
                                  (localizedMeal(context, meal)).toString()),
                              style: text),
                        ])
                  ])),
        ));
  }
}
