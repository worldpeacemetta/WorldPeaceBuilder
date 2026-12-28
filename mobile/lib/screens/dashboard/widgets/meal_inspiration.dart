import '../../../l10n/localization.dart';
import 'package:flutter/material.dart';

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
