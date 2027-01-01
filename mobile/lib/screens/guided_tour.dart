import 'package:flutter/material.dart';

import '../core/utils.dart';
import '../l10n/localization.dart';
import '../models/food.dart';
import '../providers/settings_provider.dart' show MacroGoals;
import '../widgets/at_table.dart';
import 'dashboard/widgets/meal_inspiration.dart';
import 'home_screen.dart' show TableNavBar;

Future<void> showGuidedTour(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
          fullscreenDialog: true,
          builder: (context) => Theme(
              data: AtTable.theme(Theme.of(context)), child: const _Tour())),
    );

enum _Stage { invite, start, pick, create, portion, totals, finish, journal }

class _Tour extends StatefulWidget {
  const _Tour();
  @override
  State<_Tour> createState() => _TourState();
}

// This route owns the entire practice session. No account or journal writes.
class _TourState extends State<_Tour> {
  _Stage stage = _Stage.invite;
  final samples = <Food>[];
  late Food selected;
  int meal = 1;
  double? grams = 100;
  bool scanned = false;
  String query = '';
  final form = GlobalKey<FormState>();
  late List<String> fields;
  AppLocalizations get l => context.l10n;
  List<String> get meals => [l.breakfast, l.lunch, l.dinner, l.snack];
  MacroValues get totals => selected.scaledMacros(grams!);
  void close() => Navigator.pop(context);
  void move(_Stage next) {
    FocusScope.of(context).unfocus();
    setState(() {
      stage = next;
      query = '';
      if (next == _Stage.start) {
        samples.clear();
        meal = 1;
      }
    });
  }

  Food sample(
          String name, double kcal, double protein, double carbs, double fat) =>
      Food(
          id: 'tour',
          userId: '',
          name: name,
          unit: 'per100g',
          kcal: kcal,
          protein: protein,
          carbs: carbs,
          fat: fat);
  void choose(Food food) {
    selected = food;
    grams = 100;
    move(_Stage.portion);
  }

  void create(bool scan) {
    scanned = scan;
    fields = [l.tourGranola, '450', '10', '62', '18'];
    move(_Stage.create);
  }

  Widget heading(String label, [double size = 33]) =>
      Text(label, style: AtTable.display(context, size));
  Widget primary(String label, VoidCallback? action) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: action,
          child: Text(label, textAlign: TextAlign.center)));
  Widget panel(List<Widget> children, {bool cream = false}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: cream ? const Color(0xfffff2df) : colors.surface,
            borderRadius: BorderRadius.circular(26),
            border: cream ? null : Border.all(color: colors.outlineVariant)),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children));
  }

  Widget coach(int step, String title, String body, {Widget? action}) {
    const red = Color(0xffa93625);
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
          right: step == 1 ? 18 : null,
          left: step == 1 ? null : 32,
          top: step == 4 ? -6 : null,
          bottom: step == 4 ? null : -6,
          child: Transform.rotate(
              angle: 0.785398,
              child: const SizedBox.square(
                  dimension: 14, child: ColoredBox(color: Color(0xfffff2df))))),
      panel([
        Row(children: [
          for (int i = 1; i <= 4; i++)
            Container(
                width: 14,
                height: 4,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                    color: i <= step ? red : const Color(0xffdfc5af),
                    borderRadius: BorderRadius.circular(3))),
          Expanded(
              child: Text(l.tourStep(step),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: red, fontSize: 12, fontWeight: FontWeight.bold))),
          TextButton(
              onPressed: close,
              style: TextButton.styleFrom(foregroundColor: red),
              child: Text(l.skip))
        ]),
        Text(title,
            style: AtTable.display(context, 30)
                .copyWith(color: const Color(0xff40251c))),
        const SizedBox(height: 8),
        Text(body,
            style: const TextStyle(color: Color(0xff694537), height: 1.35)),
        if (action != null) action,
      ], cream: true)
    ]);
  }

  Widget energy(MacroValues values) => panel([
        AtTableEnergy(
            totals: values,
            goals:
                const MacroGoals(kcal: 2100, protein: 120, carbs: 255, fat: 70))
      ]);
  Widget intro(bool end) => Theme(
      data: AtTable.theme(ThemeData.light()),
      child: Builder(
          builder: (context) => Material(
              color: Colors.transparent,
              child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                      color: const Color(0xfffff2df),
                      borderRadius: BorderRadius.circular(28)),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!end)
                          ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Image.asset(
                                  'assets/at_table/meal_inspiration/avocado-egg-toast.jpg',
                                  height: 155,
                                  fit: BoxFit.cover))
                        else
                          const Icon(Icons.check_circle_outline, size: 60),
                        const SizedBox(height: 18),
                        Center(
                            child: Text(l.tour,
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.bold))),
                        const SizedBox(height: 10),
                        Text(end ? l.tourReady : l.tourIntro,
                            style: AtTable.display(context, 40),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        Text(end ? l.tourEnd : l.tourAbout,
                            textAlign: TextAlign.center),
                        primary(end ? l.tourView : l.tourBegin,
                            () => move(end ? _Stage.journal : _Stage.start)),
                        if (end)
                          TextButton(onPressed: close, child: Text(l.done)),
                        TextButton(
                            onPressed: end ? () => move(_Stage.start) : close,
                            child: Text(end ? l.tourAgain : l.tourLater)),
                        Text(l.tourSafe,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall)
                      ])))));
  Widget picker() {
    final foods = [
      ...samples,
      sample(l.banana, 89, 1.1, 22.8, .3),
      sample(l.carrot, 41, .9, 9.6, .2),
      sample(l.tomato, 18, .9, 3.9, .2)
    ].where((f) => f.name.toLowerCase().contains(query)).toList();
    return panel([
      heading(l.logFood),
      const SizedBox(height: 12),
      TextField(
          decoration: InputDecoration(
              hintText: l.searchFoods, prefixIcon: const Icon(Icons.search)),
          onChanged: (v) => setState(() => query = v.trim().toLowerCase())),
      if (foods.isEmpty)
        Padding(padding: const EdgeInsets.all(12), child: Text(l.noFoodsFound)),
      for (final f in foods)
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(f.name),
            subtitle: Text('${context.number(f.kcal)} kcal · ${l.per100G2}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => choose(f)),
      primary(l.newFood, () => create(false)),
      TextButton.icon(
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(l.tourScan),
          onPressed: () => create(true)),
    ]);
  }

  Widget editor() {
    final labels = [l.name, l.caloriesKcal, l.protein, l.carbs, l.fat];
    Widget field(int i) => TextFormField(
        initialValue: fields[i],
        keyboardType: i == 0
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: labels[i], errorMaxLines: 2),
        onChanged: (v) => fields[i] = v.trim(),
        validator: (v) {
          if (i == 0) return fields.first.isEmpty ? l.tourInvalid : null;
          final value = parseDecimal(fields[i]);
          return value == null || value < 0 || value > (i == 1 ? 900 : 100)
              ? l.tourInvalid
              : null;
        });
    return Form(
        key: form,
        child: panel([
          heading(scanned ? l.tourScan : l.newFood),
          const SizedBox(height: 14),
          field(0),
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(l.per100G2)),
          for (final i in [1, 3])
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: field(i)),
                      const SizedBox(width: 10),
                      Expanded(child: field(i + 1))
                    ])),
          primary(l.saveFood, () {
            if (!form.currentState!.validate()) return;
            final v = fields.skip(1).map((s) => parseDecimal(s)!).toList();
            final food = sample(fields.first, v[0], v[1], v[2], v[3]);
            samples.insert(0, food);
            choose(food);
          }),
          TextButton(onPressed: () => move(_Stage.pick), child: Text(l.cancel))
        ]));
  }

  Widget nutrition() {
    final v = totals;
    return Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        runSpacing: 8,
        children: [
          Text('${context.number(v.kcal)} kcal',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          for (final entry
              in {l.protein: v.protein, l.carbs: v.carbs, l.fat: v.fat}.entries)
            Text('${entry.key} · ${context.formatNumber(entry.value)} g')
        ]);
  }

  Widget portion() => panel([
        heading(l.logFood),
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(selected.name),
            trailing: IconButton(
                tooltip: l.changeSelectedFood,
                onPressed: () => move(_Stage.pick),
                icon: const Icon(Icons.edit_outlined))),
        TextFormField(
            initialValue: '100',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: l.grams,
                errorText: grams == null ? l.tourQty : null,
                errorMaxLines: 3),
            onChanged: (s) {
              final n = parseDecimal(s);
              setState(
                  () => grams = n != null && n > 0 && n <= 5000 ? n : null);
            }),
        const SizedBox(height: 14),
        DropdownButtonFormField<int>(
            initialValue: meal,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.meal),
            items: [
              for (int i = 0; i < meals.length; i++)
                DropdownMenuItem(value: i, child: Text(meals[i]))
            ],
            onChanged: (i) => setState(() => meal = i!)),
        const SizedBox(height: 18),
        if (grams != null) nutrition(),
        primary(
            l.logThisFood, grams == null ? null : () => move(_Stage.totals)),
      ]);
  @override
  Widget build(BuildContext context) {
    final content = switch (stage) {
      _Stage.invite => [intro(false)],
      _Stage.start => [coach(1, l.tourStart, l.tourPlus)],
      _Stage.pick => [coach(2, l.tourPick, l.tourChoose), picker()],
      _Stage.create => [coach(2, l.tourCreate, l.tourLabel), editor()],
      _Stage.portion => [coach(3, l.tourAmount, l.tourAdjust), portion()],
      _Stage.totals => [
          energy(totals),
          coach(4, l.tourTotals, l.tourAdded(context.number(totals.kcal)),
              action: primary(l.tourFinish, () => move(_Stage.finish)))
        ],
      _Stage.finish => [intro(true)],
      _Stage.journal => [
          panel([
            heading(l.tourJournal),
            const SizedBox(height: 16),
            heading(meals[meal], 26),
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(selected.name),
                subtitle: Text('${context.formatNumber(grams!)} g')),
            nutrition(),
            const SizedBox(height: 18),
            Text(l.tourSafe),
            primary(l.done, close),
            TextButton(
                onPressed: () => move(_Stage.start), child: Text(l.tourAgain))
          ])
        ]
    };
    final start = stage == _Stage.start;
    return Scaffold(
        bottomNavigationBar: start
            ? TableNavBar(
                currentIndex: 1,
                guided: true,
                onTabSelected: (_) {},
                onAddFood: () => move(_Stage.pick))
            : null,
        body: SafeArea(
            child: Stack(children: [
          Positioned.fill(
              child: ExcludeSemantics(
                  child: IgnorePointer(
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                heading(l.today, 44),
                                const SizedBox(height: 16),
                                if (stage != _Stage.totals)
                                  energy(stage == _Stage.finish ||
                                          stage == _Stage.journal
                                      ? totals
                                      : const MacroValues()),
                                if (start || stage == _Stage.invite) ...[
                                  const SizedBox(height: 18),
                                  MealInspiration(date: todayISO()),
                                ],
                              ]))))),
          const Positioned.fill(child: ColoredBox(color: Color(0xb31c0c06))),
          Align(
              alignment: start ? Alignment.bottomCenter : Alignment.center,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 510),
                  child: TweenAnimationBuilder<double>(
                      key: ValueKey(stage),
                      tween: Tween(begin: 0.0, end: 1.0),
                      curve: Curves.easeOutCubic,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      builder: (context, value, child) => Transform.translate(
                          offset: Offset(0, 16 * (1 - value)),
                          child: Opacity(opacity: value, child: child)),
                      child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            for (final child in content)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: child)
                          ])))))
        ])));
  }
}
