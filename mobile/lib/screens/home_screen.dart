import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/utils.dart';
import '../providers/date_provider.dart';
import '../providers/smart_insight_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import '../widgets/at_table.dart';
import '../widgets/add_entry_sheet.dart';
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
  _NavItem(icon: Icons.bar_chart_outlined, activeIcon: Icons.bar_chart_rounded,   label: 'Dashboard', index: 1),
  _NavItem(icon: Icons.edit_note_outlined, activeIcon: Icons.edit_note_rounded,   label: 'Log',       index: 0),
];
const _rightItems = [
  _NavItem(icon: Icons.restaurant_menu_outlined, activeIcon: Icons.restaurant_menu_rounded, label: 'Foods',   index: 2),
  _NavItem(icon: Icons.person_outline_rounded,   activeIcon: Icons.person_rounded,           label: 'Profile', index: 3),
];

// ── Screen ────────────────────────────────────────────────────────────────────

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasInsight =
        ref.watch(smartInsightProvider).valueOrNull?.available ?? false;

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

    return Scaffold(
      extendBody: atTable,
      body: shell,
      bottomNavigationBar: atTable
          ? Theme(
              data: AtTable.theme(Theme.of(context)),
              child: Builder(
                builder: (context) => _TableNavBar(
                  currentIndex: shell.currentIndex,
                  onTabSelected: selectTab,
                  onAddFood: () => addFood(context),
                  onInsight: hasInsight
                      ? () => showSmartInsightSheet(context, ref)
                      : null,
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

class _TableNavBar extends StatelessWidget {
  const _TableNavBar({
    required this.currentIndex,
    required this.onTabSelected,
    required this.onAddFood,
    this.onInsight,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onAddFood;
  final VoidCallback? onInsight;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onInsight != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(backgroundColor: colors.card),
                    onPressed: onInsight,
                    icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                    label: const Text('Smart Insight'),
                  ),
                ),
              DecoratedBox(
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
                            _tab(context, _leftItems[0], 'Today',
                                Icons.light_mode_outlined),
                            _tab(context, _leftItems[1], 'Journal',
                                Icons.menu_book_outlined),
                            Expanded(
                              child: Center(
                                child: IconButton.filled(
                                  onPressed: onAddFood,
                                  tooltip: 'Log food for today',
                                  icon: const Icon(Icons.add),
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size.square(48),
                                    padding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ),
                            _tab(context, _rightItems[0], 'Foods',
                                Icons.restaurant_outlined),
                            _tab(context, _rightItems[1], 'Profile',
                                Icons.person_outline_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
    const radius = BorderRadius.all(Radius.circular(40));
    return Expanded(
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
              onTap: () => onTabSelected(item.index),
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                child: Column(
                  children: [
                    Icon(icon, size: 20, color: ink),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ink,
                        fontSize: 10,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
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

  static const _archRise   = 22.0;  // how much center lifts above edges
  static const _barH       = 62.0;  // nav content height (excl. safe area)
  static const _fabD       = 52.0;  // FAB diameter
  static const _fabHalf    = _fabD / 2;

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
                        'Smart Insight',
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
            item.label,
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
        size.width / 2, -archRise,
        size.width, archRise,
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
  bool shouldRepaint(_ArchPainter old) => old.archRise != archRise || old.cardColor != cardColor;
}
