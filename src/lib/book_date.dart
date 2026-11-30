import 'package:material_ui/material_ui.dart';
import 'ledger.dart';

class BookDateDialog extends StatefulWidget {
  const BookDateDialog({
    super.key,
    required this.selected,
    required this.recent,
  });
  final String selected;
  final List<String> recent;
  @override
  State<BookDateDialog> createState() => _BookDateDialogState();
}

class _BookDateDialogState extends State<BookDateDialog> {
  late final field = TextEditingController(text: widget.selected);
  String? error;
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void select(String value) {
    if (!validDay(value)) {
      setState(() => error = '请输入有效日期，例如 2026-11-30');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('选择账本日期'),
    scrollable: true,
    content: SizedBox(
      width: 340,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: field,
            autofocus: true,
            decoration: InputDecoration(
              labelText: '日期（YYYY-MM-DD）',
              errorText: error,
            ),
            onSubmitted: (s) => select(s.trim()),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                label: const Text('今天'),
                onPressed: () => select(dayOf(DateTime.now())),
              ),
              for (final d in widget.recent.take(4))
                ActionChip(label: Text(d), onPressed: () => select(d)),
            ],
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () => select(field.text.trim()),
        child: const Text('确定'),
      ),
    ],
  );
}
