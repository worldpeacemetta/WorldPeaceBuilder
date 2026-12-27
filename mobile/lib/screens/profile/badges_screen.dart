import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_brand.dart';
import '../../models/badge.dart';
import '../../providers/badges_provider.dart';
import '../../theme.dart';
import '../../widgets/badge_widget.dart';
import '../../widgets/at_table_badge.dart';
import '../../widgets/at_table.dart';
import 'profile_appearance.dart';

class BadgesScreen extends ConsumerStatefulWidget {
  const BadgesScreen({super.key});

  @override
  ConsumerState<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends ConsumerState<BadgesScreen> {
  @override
  void initState() {
    super.initState();
    // Use recompute() not load() — recompute queues newly earned badges for
    // popups and doesn't wipe existing state or the newlyEarnedQueue.
    Future.microtask(() => ref.read(badgesProvider.notifier).recompute());
  }

  @override
  Widget build(BuildContext context) {
    final badgesState = ref.watch(badgesProvider);
    final earned = badgesState.earned;
    final total = kBadges.length;
    final count = kBadges.where((b) => earned.contains(b.stringId)).length;

    // Group badges by category
    final categories = <String, List<BadgeDef>>{};
    for (final b in kBadges) {
      categories.putIfAbsent(b.category, () => []).add(b);
    }

    return ProfileAppearance(
      builder: (context, atTable) => _buildAchievements(
          context, atTable, badgesState, categories, count, total),
    );
  }

  Widget _buildAchievements(
    BuildContext context,
    bool atTable,
    BadgesState badgesState,
    Map<String, List<BadgeDef>> categories,
    int count,
    int total,
  ) {
    final cs = AppColorScheme.of(context);
    return Scaffold(
      backgroundColor: cs.bg,
      appBar: AppBar(
        backgroundColor: atTable ? cs.bg : cs.card,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: cs.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: atTable
            ? Text(appName, style: AtTable.display(context, 28))
            : Text(
                context.l10n.achievements,
                style: TextStyle(
                  color: cs.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '$count / $total',
                style: TextStyle(
                  color: cs.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      body: badgesState.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                if (atTable)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                    child: Text(context.l10n.achievements,
                        style: AtTable.display(context, 49)),
                  ),
                // Progress bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _ProgressBar(count: count, total: total),
                ),
                const SizedBox(height: 20),
                // Categories
                ...categories.entries.map((entry) => _CategorySection(
                      category: entry.key,
                      badges: entry.value,
                      earned: badgesState.earned,
                      atTable: atTable,
                    )),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.count, required this.total});
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final pct = total > 0 ? count / total : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              context.l10n.valueUnlocked((count).toString()),
              style: TextStyle(
                color: cs.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${(pct * 100).round()}%',
              style: TextStyle(
                color: cs.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            backgroundColor: cs.border,
            valueColor: AlwaysStoppedAnimation<Color>(cs.proteinColor),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.category,
    required this.badges,
    required this.earned,
    required this.atTable,
  });
  final String category;
  final List<BadgeDef> badges;
  final Set<String> earned;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Text(
            atTable
                ? localizedLabel(context, category)
                : localizedLabel(context, category).toUpperCase(),
            style: atTable
                ? AtTable.display(context, 30)
                : TextStyle(
                    color: AppColorScheme.of(context).textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
          ),
        ),
        ...badges.map((b) => _BadgeRow(
            def: b, unlocked: earned.contains(b.stringId), atTable: atTable)),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _BadgeRow extends StatelessWidget {
  const _BadgeRow(
      {required this.def, required this.unlocked, required this.atTable});
  final bool atTable;
  final BadgeDef def;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final accent =
        atTable ? AtTableBadge.accentFor(def, context) : def.colorEnd;
    return GestureDetector(
      onTap: () => _showBadgeDetail(context, def, atTable: atTable),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cs.card,
          borderRadius: BorderRadius.circular(12),
          border: unlocked
              ? Border.all(
                  color: accent.withValues(alpha: atTable ? 0.24 : 0.4),
                  width: 1,
                )
              : null,
        ),
        child: Row(
          children: [
            if (atTable)
              AtTableBadge(def: def, size: 48, locked: !unlocked)
            else
              BadgeWidget(def: def, size: 48, locked: !unlocked),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          localizedLabel(context, def.name),
                          style: TextStyle(
                            color: unlocked ? cs.textPrimary : cs.textMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (unlocked)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (atTable ? accent : def.colorStart)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            context.l10n.unlocked,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    localizedLabel(context, def.desc),
                    style: TextStyle(color: cs.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right,
                size: 16, color: cs.textMuted.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Badge detail bottom sheet
// ---------------------------------------------------------------------------

void _showBadgeDetail(BuildContext context, BadgeDef initial,
    {required bool atTable}) {
  final theme = Theme.of(context);
  // Gather earned state from the nearest ProviderScope
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ProviderScope(
      parent: ProviderScope.containerOf(context),
      child: Theme(
          data: theme,
          child: _BadgeDetailSheet(initial: initial, atTable: atTable)),
    ),
  );
}

class _BadgeDetailSheet extends ConsumerStatefulWidget {
  const _BadgeDetailSheet({required this.initial, required this.atTable});
  final bool atTable;
  final BadgeDef initial;

  @override
  ConsumerState<_BadgeDetailSheet> createState() => _BadgeDetailSheetState();
}

class _BadgeDetailSheetState extends ConsumerState<_BadgeDetailSheet> {
  late final PageController _pageCtrl;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex =
        kBadges.indexWhere((b) => b.stringId == widget.initial.stringId);
    if (_currentIndex < 0) _currentIndex = 0;
    _pageCtrl = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _pageCtrl.animateToPage(index,
        duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) {
    final earned = ref.watch(badgesProvider).earned;
    final cs = AppColorScheme.of(context);
    final def = kBadges[_currentIndex];
    final unlocked = earned.contains(def.stringId);
    final accent =
        widget.atTable ? AtTableBadge.accentFor(def, context) : def.colorEnd;

    return Container(
      decoration: BoxDecoration(
        color: cs.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: cs.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // PageView — swipeable badges
          SizedBox(
            height: 240,
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: kBadges.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (_, i) {
                final b = kBadges[i];
                final isUnlocked = earned.contains(b.stringId);
                return _BadgePage(
                    def: b, unlocked: isUnlocked, atTable: widget.atTable);
              },
            ),
          ),

          const SizedBox(height: 16),

          // Name + category
          Text(localizedLabel(context, def.name),
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(localizedLabel(context, def.category),
              style: TextStyle(
                  fontSize: 12,
                  color: cs.textMuted,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Text(localizedLabel(context, def.desc),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: cs.textMuted, height: 1.4)),

          const SizedBox(height: 16),

          // Unlocked chip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: unlocked
                  ? (widget.atTable ? accent : def.colorStart)
                      .withValues(alpha: 0.15)
                  : cs.border.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  unlocked
                      ? Icons.lock_open_rounded
                      : Icons.lock_outline_rounded,
                  size: 13,
                  color: unlocked ? accent : cs.textMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  unlocked ? context.l10n.unlocked : context.l10n.locked,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: unlocked ? accent : cs.textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Arrow navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed:
                    _currentIndex > 0 ? () => _goTo(_currentIndex - 1) : null,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                iconSize: 20,
                color: _currentIndex > 0 ? cs.textPrimary : cs.border,
              ),
              const SizedBox(width: 8),
              Text(
                '${_currentIndex + 1} / ${kBadges.length}',
                style: TextStyle(fontSize: 12, color: cs.textMuted),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _currentIndex < kBadges.length - 1
                    ? () => _goTo(_currentIndex + 1)
                    : null,
                icon: const Icon(Icons.arrow_forward_ios_rounded),
                iconSize: 20,
                color: _currentIndex < kBadges.length - 1
                    ? cs.textPrimary
                    : cs.border,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BadgePage extends StatelessWidget {
  const _BadgePage(
      {required this.def, required this.unlocked, required this.atTable});
  final bool atTable;
  final BadgeDef def;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 160,
          height: 160,
          decoration: unlocked && !atTable
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: def.colorStart.withValues(alpha: 0.35),
                      blurRadius: 40,
                      spreadRadius: 12,
                    ),
                  ],
                )
              : null,
          child: Center(
            child: atTable
                ? AtTableBadge(def: def, size: 140, locked: !unlocked)
                : BadgeWidget(def: def, size: 140, locked: !unlocked),
          ),
        ),
      ],
    );
  }
}
