part of 'ledger.dart';

typedef SavingsGoal = ({int target, String start, String? achieved});

int savingDays(String start, String end) => DateTime.parse(
  '${end}T00:00:00Z',
).difference(DateTime.parse('${start}T00:00:00Z')).inDays;

List<SavingsGoal> _readGoals(Object? raw) {
  if (raw is! List) throw const FormatException('缺少攒钱目标');
  final goals = <SavingsGoal>[];
  for (final item in raw) {
    if (item
        case {
          'targetCents': int target,
          'start': String start,
          'achieved': String? achieved,
        }
        when target > 0 &&
            target <= 99999999999999 &&
            validDay(start) &&
            (achieved == null ||
                validDay(achieved) && achieved.compareTo(start) >= 0) &&
            (goals.isEmpty ||
                goals.last.achieved != null &&
                    start.compareTo(goals.last.achieved!) >= 0)) {
      goals.add((target: target, start: start, achieved: achieved));
    } else {
      throw const FormatException('攒钱目标金额或日期无效');
    }
  }
  return List.unmodifiable(goals);
}

extension Savings on Ledger {
  Ledger startGoal(int target, String day, {DateTime? savedAt}) {
    Ledger._checkAmount(target);
    if (!validDay(day) || target == 0)
      throw const FormatException('请输入有效日期和正数目标');
    final previous = goals.lastOrNull;
    if (previous != null &&
        (previous.achieved == null || day.compareTo(previous.achieved!) < 0)) {
      throw const FormatException('达成当前目标后，就能开启下一程');
    }
    final event = (
      day: day,
      savedAt: (savedAt ?? DateTime.now()).toUtc(),
      changes: List<String>.unmodifiable(['开启攒钱目标 · ${money(target)}']),
    );
    return Ledger._(
      assets,
      entries,
      sources,
      List.unmodifiable([...updates, event]),
      List.unmodifiable([
        ...goals,
        (target: target, start: day, achieved: null),
      ]),
    )._settleGoal();
  }

  // Evaluate the final daily totals only. A milestone stays earned after later withdrawals.
  Ledger _settleGoal() {
    final goal = goals.lastOrNull;
    if (goal == null || goal.achieved != null) return this;
    var totalAtStart = 0;
    String? reached;
    for (final t in dailyTotals(entries)) {
      if (t.day.compareTo(goal.start) <= 0) {
        totalAtStart = t.cents;
      } else if (t.cents >= goal.target) {
        reached = t.day;
        break;
      }
    }
    if (totalAtStart >= goal.target) reached = goal.start;
    if (reached == null) return this;
    return Ledger._(
      assets,
      entries,
      sources,
      updates,
      List.unmodifiable([
        ...goals.take(goals.length - 1),
        (target: goal.target, start: goal.start, achieved: reached),
      ]),
    );
  }
}
