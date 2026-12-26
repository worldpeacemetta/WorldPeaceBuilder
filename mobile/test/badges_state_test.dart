import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/providers/badges_provider.dart';

void main() {
  const past = {'log_first', 'log_streak_7'};
  const current = {...past, 'log_streak_14'};

  test('failed startup then recovery announces only the new badge', () {
    final offline = const BadgesState().reconcile(null, null, announce: false);
    final retry = offline.reconcile(null, current, announce: true);
    expect(retry.newlyEarnedQueue, isEmpty);
    final recovered = retry.reconcile(past, current, announce: true);
    expect(recovered.newlyEarnedQueue, ['log_streak_14']);
    expect(recovered.earned, current);
  });

  test('cached and remote badges survive failed reads and repeated edits', () {
    const cached = BadgesState(earned: {'log_first'});
    final loaded = cached.reconcile({'log_streak_7'}, null, announce: false);
    expect(loaded.earned, past);
    final updated = loaded.reconcile({}, current, announce: true);
    final retry = updated.reconcile(null, null, announce: false);
    expect(retry.reconcile({}, current, announce: true).newlyEarnedQueue, [
      'log_streak_14',
    ]);
  });

  test('startup is silent and first unlock still works for a new account', () {
    final existing = const BadgesState().reconcile({}, past, announce: false);
    expect(existing.newlyEarnedQueue, isEmpty);
    final first = const BadgesState().reconcile({}, {
      'log_first',
    }, announce: true);
    expect(first.newlyEarnedQueue, ['log_first']);
  });
}
