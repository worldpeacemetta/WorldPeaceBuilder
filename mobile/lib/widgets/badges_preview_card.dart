import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/badge.dart';
import '../providers/badges_provider.dart';
import '../theme.dart';
import 'badge_widget.dart';

// ---------------------------------------------------------------------------
// BadgesPreviewCard
//
// Add this widget inside your ProfileScreen to show the achievements section.
// Tapping "See all" navigates to /badges.
// ---------------------------------------------------------------------------
class BadgesPreviewCard extends ConsumerWidget {
  const BadgesPreviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badgesState = ref.watch(badgesProvider);
    final recentBadges = ref.watch(recentBadgesProvider);
    final earnedCount = ref.watch(earnedBadgeCountProvider);
    final total = kBadges.length;

    final cs = AppColorScheme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: cs.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Text(
                context.l10n.achievements,
                style: TextStyle(
                  color: cs.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => context.push('/badges'),
                child: Text(
                  context.l10n.seeAll,
                  style: TextStyle(
                    color: cs.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: total > 0 ? earnedCount / total : 0,
              minHeight: 5,
              backgroundColor: cs.border,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.protein),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.valueValueUnlocked2(
                (earnedCount).toString(), (total).toString()),
            style: TextStyle(
              color: cs.textMuted,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 14),

          // Badge previews
          badgesState.loading
              ? const SizedBox(
                  height: 56,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : recentBadges.isEmpty
                  ? _EmptyState()
                  : _BadgeRow(badges: recentBadges),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _BadgeRow extends StatelessWidget {
  const _BadgeRow({required this.badges});
  final List<BadgeDef> badges;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Row(
      children: badges
          .map((b) => Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BadgeWidget(def: b, size: 48, locked: false),
                    const SizedBox(height: 5),
                    SizedBox(
                      width: 52,
                      child: Text(
                        localizedLabel(context, b.name),
                        style: TextStyle(
                          color: cs.textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ))
          .toList(),
    );
  }
}

// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Row(
      children: [
        Icon(Icons.emoji_events_outlined, color: cs.textMuted, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            context.l10n.logMealsToStartEarningBadges,
            style: TextStyle(color: cs.textMuted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
