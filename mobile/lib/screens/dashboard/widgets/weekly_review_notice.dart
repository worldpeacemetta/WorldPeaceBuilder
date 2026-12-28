import '../../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../providers/weekly_report_provider.dart';
import '../../../theme.dart';
import '../../../widgets/at_table.dart';
import '../../../widgets/weekly_report_sheet.dart';

class WeeklyReviewNotice extends ConsumerStatefulWidget {
  const WeeklyReviewNotice({super.key, required this.mondayISO});

  final String mondayISO;

  @override
  ConsumerState<WeeklyReviewNotice> createState() => _WeeklyReviewNoticeState();
}

class _WeeklyReviewNoticeState extends ConsumerState<WeeklyReviewNotice> {
  static const _dismissedWeekKey = 'weekly_report_dismissed';

  SharedPreferences? _preferences;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (mounted) setState(() => _preferences = preferences);
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    await _preferences!.setString(_dismissedWeekKey, widget.mondayISO);
  }

  @override
  Widget build(BuildContext context) {
    final monday = widget.mondayISO;
    final preferences = _preferences;
    if (preferences == null ||
        _dismissed ||
        preferences.getString(_dismissedWeekKey) == monday) {
      return const SizedBox.shrink();
    }
    final report = ref.watch(weeklyReportProvider(monday)).valueOrNull;
    if (report == null) return const SizedBox.shrink();

    final colors = AppColorScheme.of(context);
    final radius = BorderRadius.circular(15);
    final notice = Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Material(
            color: colors.card,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => showWeeklyReportSheet(context, ref, monday),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 9, 3, 9),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color.alphaBlend(
                                  colors.kcalColor.withValues(alpha: .10),
                                  colors.card,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.event_note_outlined,
                                color: colors.kcalColor,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    context.l10n.weeklyReviewIsReady,
                                    style: AtTable.display(context, 23),
                                  ),
                                  Text(
                                    context.l10n.valueValue7DaysLogged(
                                        (context.weekRange(monday)).toString(),
                                        (report.daysLogged).toString()),
                                    style: TextStyle(
                                      color: colors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_outward_rounded,
                              color: colors.kcalColor,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _dismiss,
                  tooltip: context.l10n.dismissWeeklyReview,
                  color: colors.textMuted,
                  icon: const Icon(Icons.close, size: 17),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) return notice;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      child: notice,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, -6 * (1 - progress)),
          child: child,
        ),
      ),
    );
  }
}
