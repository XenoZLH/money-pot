import 'package:material_ui/material_ui.dart';
import 'balance.dart';
import 'ledger.dart';
import 'palette.dart';

class RecordEditor extends StatefulWidget {
  const RecordEditor({
    super.key,
    required this.ledger,
    required this.day,
    required this.onSave,
  });
  final Ledger ledger;
  final String day;
  final Future<void> Function(Ledger next) onSave;
  @override
  State<RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends State<RecordEditor> {
  late final draft = widget.ledger.draftFor(widget.day);
  final confirmedSources = <String>{};
  String? error;
  bool saving = false;
  Future<void> addSource() async {
    final key = GlobalKey<FormState>();
    var value = '';
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) {
        void accept() {
          if (key.currentState!.validate()) Navigator.pop(ctx, value.trim());
        }

        return AlertDialog(
          title: const Text('添加新来源'),
          content: Form(
            key: key,
            child: TextFormField(
              key: const ValueKey('source-name'),
              autofocus: true,
              decoration: const InputDecoration(labelText: '来源名称'),
              onChanged: (s) => value = s,
              onFieldSubmitted: (_) => accept(),
              validator: (s) => (s ?? '').trim().isEmpty
                  ? '请填写来源名称'
                  : draft.containsKey(s!.trim())
                  ? '此来源已存在'
                  : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(onPressed: accept, child: const Text('添加')),
          ],
        );
      },
    );
    if (mounted && name != null) setState(() => draft[name] = []);
  }

  Future<void> configure(String name) async {
    final items = await Navigator.push<List<DraftItem>>(
      context,
      MaterialPageRoute(
        builder: (_) => SourceEditor(name: name, items: draft[name]!),
      ),
    );
    if (mounted && items != null)
      setState(() {
        draft[name] = items;
        confirmedSources.add(name);
        error = null;
      });
  }

  Future<void> save() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final next = widget.ledger.commitDraft(
        widget.day,
        draft,
        confirmedSources: confirmedSources,
      );
      if (!identical(next, widget.ledger)) await widget.onSave(next);
      if (mounted) Navigator.pop(context, !identical(next, widget.ledger));
    } catch (e) {
      if (mounted)
        setState(() {
          saving = false;
          error = e is FormatException ? e.message : '保存失败，请重试。$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: _EditorFrame(
      title: '新增记录',
      note: '账本日期  ${widget.day}　·　${draft.length} 个来源',
      footer: '保存后，本次修改将写入账本。',
      onSave: saving ? null : save,
      error: error,
      children: [
        for (final group in draft.entries)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: line),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 5,
              ),
              leading: const CircleAvatar(
                backgroundColor: mint,
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: green,
                  size: 19,
                ),
              ),
              title: Text(group.key, style: numberStyle),
              onTap: saving ? null : () => configure(group.key),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    money(group.value.fold<int>(0, (n, i) => n + i.cents)),
                    style: numberStyle,
                  ),
                  IconButton(
                    tooltip: '删除来源',
                    onPressed: saving
                        ? null
                        : () => setState(() => draft.remove(group.key)),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
          ),
          onPressed: saving ? null : addSource,
          icon: const Icon(Icons.add),
          label: const Text('添加新来源'),
        ),
      ],
    ),
  );
}

class _RowFields {
  _RowFields(DraftItem item)
    : id = item.id,
      kind = TextEditingController(text: item.kind),
      product = TextEditingController(text: item.product),
      amount = TextEditingController(text: decimal(item.cents));
  final String? id;
  final TextEditingController kind, product, amount;
  DraftItem get value => (
    id: id,
    kind: kind.text.trim(),
    product: product.text.trim(),
    cents: parseBalance(amount.text)!,
  );
  void dispose() {
    kind.dispose();
    product.dispose();
    amount.dispose();
  }
}

class SourceEditor extends StatefulWidget {
  const SourceEditor({super.key, required this.name, required this.items});
  final String name;
  final List<DraftItem> items;
  @override
  State<SourceEditor> createState() => _SourceEditorState();
}

class _SourceEditorState extends State<SourceEditor> {
  late final rows = widget.items.map(_RowFields.new).toList();
  final form = GlobalKey<FormState>();
  String? error;
  @override
  void dispose() {
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  void save() {
    if (!form.currentState!.validate()) return;
    final items = rows.map((r) => r.value).toList();
    if (items.map((i) => (i.kind, i.product)).toSet().length != items.length) {
      setState(() => error = '同类资产请填写不同的产品名');
      return;
    }
    Navigator.pop(context, items);
  }

  @override
  Widget build(BuildContext context) => _EditorFrame(
    title: widget.name,
    note: '来源详情　·　${rows.length} 项资产',
    footer: '先保存到来源列表，再保存整条记录。',
    onSave: save,
    error: error,
    children: [
      Form(
        key: form,
        child: Column(
          children: [
            for (final (n, r) in rows.indexed)
              Padding(
                key: ObjectKey(r),
                padding: const EdgeInsets.only(bottom: 12),
                child: BookPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.id != null
                                  ? [
                                      r.kind.text,
                                      if (r.product.text.isNotEmpty)
                                        r.product.text,
                                    ].join(' · ')
                                  : '新资产种类',
                              style: sectionTitle,
                            ),
                          ),
                          IconButton(
                            tooltip: '删除种类',
                            onPressed: () {
                              setState(() => rows.remove(r));
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                r.dispose();
                              });
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                      if (r.id == null) ...[
                        TextFormField(
                          key: ValueKey('kind-$n'),
                          controller: r.kind,
                          decoration: const InputDecoration(labelText: '资产种类'),
                          validator: (s) =>
                              (s ?? '').trim().isEmpty ? '请填写资产种类' : null,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: r.product,
                          decoration: const InputDecoration(
                            labelText: '产品名（可选）',
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextFormField(
                        key: ValueKey('balance-$n'),
                        controller: r.amount,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: '当前余额',
                          prefixText: '¥ ',
                        ),
                        validator: (s) => parseBalance(s ?? '') == null
                            ? '请输入非负金额，最多两位小数'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => setState(
                () => rows.add(
                  _RowFields((id: null, kind: '', product: '', cents: 0)),
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('添加资产种类'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _EditorFrame extends StatelessWidget {
  const _EditorFrame({
    required this.title,
    required this.note,
    required this.footer,
    required this.onSave,
    required this.children,
    this.error,
  });
  final String title, note, footer;
  final String? error;
  final VoidCallback? onSave;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      leading: BackButton(
        onPressed: onSave == null ? null : () => Navigator.maybePop(context),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(note, style: smallLabel),
                    const SizedBox(height: 16),
                    ...children,
                  ],
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(child: Text(footer, style: smallLabel)),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: onSave,
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(onSave == null ? '保存中…' : '保存'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
