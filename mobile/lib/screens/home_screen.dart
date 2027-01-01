import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/utils.dart';
import '../l10n/localization.dart';
import '../providers/date_provider.dart';
import '../providers/entries_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/smart_insight_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import '../widgets/at_table.dart';
import '../widgets/add_entry_sheet.dart';
import '../widgets/home_screen_widgets.dart';
import '../widgets/smart_insight/sparkle.dart';
import '../widgets/smart_insight_sheet.dart';

// Dashboard branch index in the StatefulNavigationShell
const _kDashboardIndex = 1;

// ── Nav item descriptor ───────────────────────────────────────────────────────

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
  });
}

const _leftItems = [
  _NavItem(
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
      label: 'Dashboard',
      index: 1),
  _NavItem(
      icon: Icons.edit_note_outlined,
      activeIcon: Icons.edit_note_rounded,
      label: 'Log',
      index: 0),
];
const _rightItems = [
  _NavItem(
      icon: Icons.restaurant_menu_outlined,
      activeIcon: Icons.restaurant_menu_rounded,
      label: 'Foods',
      index: 2),
  _NavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profile',
      index: 3),
];

// ── Screen ────────────────────────────────────────────────────────────────────

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  String _date = todayISO();
  Timer? _midnight;
  bool _takingAction = false;
  bool _loggingFood = false;
  Map<String, Object>? _lastSnapshot;

  @override
  void initState() {
    super.initState();
    if (!supportsHomeWidgets) return;
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
    homeWidgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'widgetTapped') unawaited(_openWidget());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _openWidget());
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _updateDate);
  }

  void _updateDate() {
    if (!mounted) return;
    final date = todayISO();
    if (_date != date) setState(() => _date = date);
    _scheduleMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _updateDate();
    unawaited(_openWidget());
  }

  Future<void> _openWidget() async {
    if (!mounted || _takingAction) return;
    _takingAction = true;
    final action = await callHomeWidget<String>('takeAction');
    _takingAction = false;
    if (!mounted || action == null || _loggingFood) return;
    final today = todayISO();
    setAllDates(ref, today);
    if (action == 'energy') {
      widget.shell.goBranch(_kDashboardIndex, initialLocation: true);
    } else if (action == 'log') {
      _loggingFood = true;
      try {
        await showAddEntrySheet(context, ref, today);
      } finally {
        _loggingFood = false;
      }
    }
  }

  void _publishSnapshot() {
    final entries = ref.watch(entriesProvider(_date)).asData;
    final settings = ref.watch(settingsProvider);
    if (entries == null) return;
    final totals = ref.watch(macroTotalsProvider(_date));
    final goals = settings.goalsForDate(_date);
    final snapshot = <String, Object>{
      'date': _date,
      'language': settings.language,
      'mode': settings.modeLabelForDate(_date),
      'kcal': totals.kcal,
      'protein': totals.protein,
      'carbs': totals.carbs,
      'fat': totals.fat,
      'kcalGoal': goals.kcal,
      'proteinGoal': goals.protein,
      'carbsGoal': goals.carbs,
      'fatGoal': goals.fat,
    };
    if (mapEquals(snapshot, _lastSnapshot)) return;
    _lastSnapshot = snapshot;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(snapshot, _lastSnapshot)) {
        unawaited(callHomeWidget<void>('publish', snapshot));
      }
    });
  }

  @override
  void dispose() {
    if (supportsHomeWidgets) {
      WidgetsBinding.instance.removeObserver(this);
      _midnight?.cancel();
      homeWidgetChannel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (supportsHomeWidgets) _publishSnapshot();
    final shell = widget.shell;
    void selectTab(int index) {
      if (index == _kDashboardIndex) {
        ref.read(dashboardActivationProvider.notifier).state++;
      }
      shell.goBranch(index, initialLocation: index == shell.currentIndex);
    }

    void addFood(BuildContext context) {
      final today = todayISO();
      // Keep the dashboard and log dates in sync with the global add button.
      setAllDates(ref, today);
      showAddEntrySheet(context, ref, today);
    }

    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;

    final hasInsight = !atTable &&
        (ref.watch(smartInsightProvider).valueOrNull?.available ?? false);
    return Scaffold(
      extendBody: atTable,
      body: shell,
      bottomNavigationBar: atTable
          ? Theme(
              data: AtTable.theme(Theme.of(context)),
              child: Builder(
                builder: (context) => TableNavBar(
                  currentIndex: shell.currentIndex,
                  onTabSelected: selectTab,
                  onAddFood: () => addFood(context),
                ),
              ),
            )
          : _ArchNavBar(
              currentIndex: shell.currentIndex,
              hasInsight: hasInsight,
              onTabSelected: selectTab,
              onFabTap: () => addFood(context),
              onInsightTap: () => showSmartInsightSheet(context, ref),
            ),
    );
  }
}

class TableNavBar extends StatelessWidget {
  const TableNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onAddFood,
    this.guided = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onAddFood;
  final bool guided;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(999));
    final rim = dark ? const Color(0x66FFD9C3) : const Color(0xDCFFFAF0);
    final glass = dark ? const Color(0xBC322321) : const Color(0x50F6EADF);
    final reflections = dark
        ? const [Color(0x35FFCDB9), Color(0x09FFE3C9), Color(0x1CE59664)]
        : const [Color(0xA3FFFAF0), Color(0x27FFF3E3), Color(0x74FFFAF0)];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(11, 0, 11, 10),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF311B1C)
                      .withValues(alpha: dark ? 0.42 : 0.23),
                  blurRadius: 19,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: rim),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.44, 1],
                      colors: [
                        for (final reflection in reflections)
                          Color.alphaBlend(reflection, glass),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      children: [
                        _tab(context, _leftItems[0], context.l10n.today,
                            Icons.light_mode_outlined),
                        _tab(context, _leftItems[1], context.l10n.journal,
                            Icons.menu_book_outlined),
                        _tab(context, _rightItems[0], context.l10n.foods,
                            Icons.restaurant_outlined),
                        _tab(context, _rightItems[1], context.l10n.profile,
                            Icons.person_outline_rounded),
                        Container(
                            width: 1,
                            height: 28,
                            margin: const EdgeInsets.only(left: 6, right: 12),
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: .28)),
                        SizedBox(
                          width: 48,
                          child: Center(
                            heightFactor: 1,
                            child: IconButton.filled(
                              onPressed: onAddFood,
                              tooltip: context.l10n.logFoodForToday,
                              icon: const Icon(Icons.add),
                              style: IconButton.styleFrom(
                                side: guided
                                    ? BorderSide(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface,
                                        width: 2)
                                    : null,
                                minimumSize: const Size.square(48),
                                padding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ),
                        if (!guided) MealIdeasButton(date: todayISO()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
      BuildContext context, _NavItem item, String label, IconData icon) {
    final selected = item.index == currentIndex;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark
        ? (selected ? const Color(0xFFFFE1CB) : const Color(0xFFFFF5E5))
        : (selected ? const Color(0xFF872A1C) : const Color(0xFF342018));
    const radius = BorderRadius.all(Radius.circular(999));
    final french = Localizations.localeOf(context).languageCode == 'fr';
    // Give Aujourd’hui more space in French.
    return Expanded(
      flex: french
          ? switch (item.index) { 1 => 12, 0 => 9, 2 => 11, _ => 10 }
          : 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected
                ? (dark ? const Color(0x36FFD4B5) : const Color(0xA9FFFAF0))
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: selected
                  ? BorderSide(
                      color: dark
                          ? const Color(0x59FFD4B5)
                          : const Color(0xA9FFF5E8),
                    )
                  : BorderSide.none,
            ),
            child: InkWell(
              onTap: guided ? null : () => onTabSelected(item.index),
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 20, color: ink),
                    const SizedBox(height: 3),
                    SizedBox(
                        height:
                            MediaQuery.textScalerOf(context).scale(10) * 1.4,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: ink,
                              fontSize: 10,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        )),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Arch nav bar ──────────────────────────────────────────────────────────────

class _ArchNavBar extends StatelessWidget {
  const _ArchNavBar({
    required this.currentIndex,
    required this.onTabSelected,
    required this.onFabTap,
    required this.hasInsight,
    required this.onInsightTap,
  });

  final int currentIndex;
  final void Function(int) onTabSelected;
  final VoidCallback onFabTap;
  final bool hasInsight;
  final VoidCallback onInsightTap;

  static const _archRise = 22.0; // how much center lifts above edges
  static const _barH = 62.0; // nav content height (excl. safe area)
  static const _fabD = 52.0; // FAB diameter
  static const _fabHalf = _fabD / 2;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final bottomPad = MediaQuery.of(context).padding.bottom;
    // Total arch-bar height: rise + content + safe-area
    final archBarH = _archRise + _barH + bottomPad;
    // Widget height adds top half of FAB so it isn't clipped
    final widgetH = archBarH + _fabHalf;

    return SizedBox(
      height: widgetH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ── Arch background + nav buttons ──────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: archBarH,
            child: CustomPaint(
              painter: _ArchPainter(archRise: _archRise, cardColor: cs.card),
              child: Padding(
                padding: EdgeInsets.only(
                  top: _archRise,
                  bottom: bottomPad,
                ),
                child: Row(
                  children: [
                    // Left items
                    ..._leftItems.map((item) => Expanded(
                          child: _NavBtn(
                            item: item,
                            selected: currentIndex == item.index,
                            onTap: () => onTabSelected(item.index),
                          ),
                        )),
                    // Centre gap for FAB
                    const SizedBox(width: _fabD + 16),
                    // Right items
                    ..._rightItems.map((item) => Expanded(
                          child: _NavBtn(
                            item: item,
                            selected: currentIndex == item.index,
                            onTap: () => onTabSelected(item.index),
                          ),
                        )),
                  ],
                ),
              ),
            ),
          ),

          // ── Smart Insight icon — sits just below the FAB ──
          if (hasInsight)
            Positioned(
              top: _fabD - 12,
              left: 0,
              right: 0,
              height: 86,
              child: Center(
                child: GestureDetector(
                  onTap: onInsightTap,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SpinningSparkle(size: 26, color: cs.smartInsightColor),
                      const SizedBox(height: 3),
                      Text(
                        context.l10n.smartInsight,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: cs.smartInsightColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ── FAB at arch peak ───────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: onFabTap,
                child: Container(
                  width: _fabD,
                  height: _fabD,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 10,
                        spreadRadius: 1,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.add, color: Colors.black, size: 26),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Nav button ────────────────────────────────────────────────────────────────

class _NavBtn extends StatelessWidget {
  const _NavBtn({
    required this.item,
    required this.selected,
    required this.onTap,
  });
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final color = selected ? cs.textPrimary : cs.textMuted;
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(selected ? item.activeIcon : item.icon, color: color, size: 22),
          const SizedBox(height: 2),
          Text(
            localizedLabel(context, item.label),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Arch painter ──────────────────────────────────────────────────────────────

class _ArchPainter extends CustomPainter {
  const _ArchPainter({required this.archRise, required this.cardColor});
  final double archRise;
  final Color cardColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Path: bottom-left → left arch base → arch peak (center top) → right arch
    // base → bottom-right → close
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, archRise)
      // Quadratic bezier: control at (width/2, -archRise) ensures the peak
      // passes exactly through (width/2, 0) — i.e. the very top of the area.
      ..quadraticBezierTo(
        size.width / 2,
        -archRise,
        size.width,
        archRise,
      )
      ..lineTo(size.width, size.height)
      ..close();

    // Shadow
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.6), 12, true);

    // Fill
    canvas.drawPath(
      path,
      Paint()
        ..color = cardColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_ArchPainter old) =>
      old.archRise != archRise || old.cardColor != cardColor;
}

class MealIdeasButton extends ConsumerWidget {
  const MealIdeasButton({super.key, required this.date});
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(dailyIdeasProvider(date)).asData?.value;
    final visible = result != null && result.available;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: visible ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      builder: (context, progress, child) {
        if (progress == 0) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: progress,
            heightFactor: 1,
            child: Opacity(opacity: progress, child: child),
          ),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 6),
          _star(context, visible ? () => _open(context, ref, result) : null),
        ],
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, SmartInsightResult result) {
    final preferred = suggestedMeal(typical: result.typicalMinutes);
    final order = switch (preferred) {
      'breakfast' => kSmartInsightMealSlots,
      'lunch' => ['lunch', 'dinner', 'snack'],
      'dinner' => ['dinner', 'snack'],
      _ => ['snack', 'dinner'],
    };
    final meal = [...order, ...kSmartInsightMealSlots]
        .firstWhere((slot) => result.suggestions[slot]?.isNotEmpty == true);
    showAddEntrySheet(context, ref, date,
        initialMeal: meal, ideas: result.suggestions);
  }

  Widget _star(BuildContext context, VoidCallback? onTap) {
    final colors = Theme.of(context).colorScheme;
    final ring = Ink(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffeaaa53), Color(0xffae3627), Color(0xffffbb7b)]),
        boxShadow: [
          BoxShadow(
              color: colors.primary.withValues(alpha: .28), blurRadius: 10)
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(1.7),
        decoration:
            BoxDecoration(color: colors.surface, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: CustomPaint(
            size: const Size.square(19.2), painter: _IdeaStar(colors.primary)),
      ),
    );
    final button = Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(dimension: 48, child: Center(child: ring)),
      ),
    );
    if (onTap == null) {
      return ExcludeSemantics(child: IgnorePointer(child: button));
    }
    return Tooltip(message: context.l10n.personalizedMealIdeas, child: button);
  }
}

class _IdeaStar extends CustomPainter {
  const _IdeaStar(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = Path()
      ..moveTo(12, 0)
      ..cubicTo(14, 9, 15, 10, 24, 12)
      ..cubicTo(15, 14, 14, 15, 12, 24)
      ..cubicTo(10, 15, 9, 14, 0, 12)
      ..cubicTo(9, 10, 10, 9, 12, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IdeaStar oldDelegate) => oldDelegate.color != color;
}
