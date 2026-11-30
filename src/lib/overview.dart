import 'package:material_ui/material_ui.dart';
import 'record_editor.dart';
import 'statistics.dart';
import 'savings_panel.dart';
import 'book_date.dart';
import 'dashboard.dart';
import 'history_page.dart';
import 'ledger.dart';
import 'ledger_store.dart';
import 'exchange_page.dart';
import 'palette.dart';

enum BookPage {
  overview('资产总览', Icons.dashboard_outlined),
  statistics('统计分析', Icons.bar_chart_outlined),
  savings('攒钱成就', Icons.savings_outlined),
  history('历史记录', Icons.history);

  const BookPage(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Overview extends StatefulWidget {
  const Overview({
    super.key,
    required this.initial,
    required this.save,
    this.store,
  });
  final LedgerStore? store;
  final Ledger initial;
  final Future<void> Function(Ledger before, Ledger after) save;
  @override
  State<Overview> createState() => _OverviewState();
}

class _OverviewState extends State<Overview> {
  late Ledger ledger = widget.initial;
  String day = dayOf(DateTime.now());
  BookPage page = BookPage.overview;
  void navigate(BookPage next) => setState(() => page = next);
  void openDay(String d) => setState(() {
    day = d;
    page = BookPage.overview;
  });
  Future<void> edit() async {
    final before = ledger;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RecordEditor(
          ledger: before,
          day: day,
          onSave: (next) async {
            await widget.save(before, next);
            if (mounted) setState(() => ledger = next);
          },
        ),
      ),
    );
    if (mounted && saved == true)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已保存记录 · $day'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> startGoal() async {
    final before = ledger;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => GoalDialog(
        day: day,
        onSave: (target) async {
          final next = before.startGoal(target, day);
          await widget.save(before, next);
          if (mounted) setState(() => ledger = next);
        },
      ),
    );
  }

  Future<void> chooseDay() async {
    final days = ledger.entries.map((e) => e.day).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final value = await showDialog<String>(
      context: context,
      builder: (_) => BookDateDialog(selected: day, recent: days),
    );
    if (mounted && value != null) setState(() => day = value);
  }

  @override
  Widget build(BuildContext context) {
    final history = ledger.trend(day);
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 600;
        final expanded = box.maxWidth >= 1024;
        return Scaffold(
          bottomNavigationBar: compact
              ? NavigationBar(
                  selectedIndex: page.index,
                  onDestinationSelected: (i) => navigate(BookPage.values[i]),
                  destinations: [
                    for (final p in BookPage.values)
                      NavigationDestination(icon: Icon(p.icon), label: p.label),
                  ],
                )
              : null,
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!compact)
                  _BookSidebar(
                    page: page,
                    extended: expanded,
                    onSelect: navigate,
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    key: PageStorageKey(page),
                    padding: EdgeInsets.fromLTRB(
                      expanded ? 32 : 16,
                      expanded ? 28 : 16,
                      expanded ? 32 : 16,
                      32,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1220),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                Text(
                                  page.label,
                                  style: TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w700,
                                    fontSize: expanded ? 32 : 26,
                                  ),
                                ),
                                if (page != BookPage.history)
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: chooseDay,
                                        icon: const Icon(
                                          Icons.calendar_month_outlined,
                                          size: 17,
                                        ),
                                        label: Text(
                                          day,
                                          key: const ValueKey('book-date'),
                                        ),
                                      ),
                                      if (page == BookPage.overview)
                                        FilledButton.icon(
                                          onPressed: edit,
                                          icon: const Icon(Icons.add, size: 18),
                                          label: const Text('新增记录'),
                                        ),
                                      if (page == BookPage.overview)
                                        IconButton.outlined(
                                          tooltip: '数据管理',
                                          key: const ValueKey(
                                            'data-management',
                                          ),
                                          icon: const Icon(
                                            Icons.folder_open_outlined,
                                          ),
                                          onPressed: () => Navigator.push<void>(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => ExchangePage(
                                                store:
                                                    widget.store ??
                                                    LedgerStore.local(),
                                                book: ledger,
                                                onRestored: (value) {
                                                  if (mounted)
                                                    setState(
                                                      () => ledger = value,
                                                    );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            switch (page) {
                              BookPage.overview => Dashboard(
                                day: day,
                                history: history,
                                savings: SavingsPanel(
                                  ledger: ledger,
                                  day: day,
                                  total: history.lastOrNull?.cents ?? 0,
                                  onStart: startGoal,
                                  onDetails: () => navigate(BookPage.savings),
                                ),
                                onDay: openDay,
                                onHistory: () => navigate(BookPage.history),
                              ),
                              BookPage.statistics => StatisticsPage(
                                ledger: ledger,
                                day: day,
                              ),
                              BookPage.savings => SavingsPanel(
                                ledger: ledger,
                                day: day,
                                total: history.lastOrNull?.cents ?? 0,
                                onStart: startGoal,
                              ),
                              BookPage.history => HistoryPage(
                                ledger: ledger,
                                onDay: openDay,
                              ),
                            },
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BookSidebar extends StatelessWidget {
  const _BookSidebar({
    required this.page,
    required this.extended,
    required this.onSelect,
  });
  final BookPage page;
  final bool extended;
  final ValueChanged<BookPage> onSelect;
  @override
  Widget build(BuildContext context) => Container(
    width: extended ? 184 : 72,
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(right: BorderSide(color: line)),
    ),
    padding: EdgeInsets.symmetric(horizontal: extended ? 14 : 8, vertical: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: green,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.savings_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
            if (extended) ...[
              const SizedBox(width: 10),
              const Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '存钱罐',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: ink,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Money Pot', style: smallLabel),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 36),
        for (final p in BookPage.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Tooltip(
              message: p.label,
              child: Material(
                color: p == page ? mint : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: ValueKey('nav-${p.name}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelect(p),
                  child: Semantics(
                    selected: p == page,
                    button: true,
                    label: extended ? null : p.label,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 13,
                        horizontal: 12,
                      ),
                      child: Row(
                        mainAxisAlignment: extended
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: [
                          Icon(
                            p.icon,
                            color: p == page ? green : muted,
                            size: 21,
                          ),
                          if (extended) ...[
                            const SizedBox(width: 12),
                            Text(
                              p.label,
                              style: TextStyle(
                                color: p == page ? ink : muted,
                                fontWeight: p == page
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        const Spacer(),
        const Divider(color: line),
        Tooltip(
          message: '账本保存在本机',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.computer_outlined, size: 17, color: muted),
                if (extended) ...[
                  const SizedBox(width: 8),
                  const Text('本地账本', style: smallLabel),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
