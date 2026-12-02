import 'package:material_ui/material_ui.dart';

import 'overview.dart';
import 'palette.dart';
import 'ledger.dart';
import 'ledger_store.dart';
import 'exchange_page.dart';

void main() => runApp(const MoneyPotApp());

class MoneyPotApp extends StatelessWidget {
  const MoneyPotApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Money Pot',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: line),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: mint,
        height: 64,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
      ),
      fontFamilyFallback: const [
        'Microsoft YaHei UI',
        'PingFang SC',
        'sans-serif',
      ],
    ),
    home: const BookHome(),
  );
}

class BookHome extends StatefulWidget {
  const BookHome({super.key});
  @override
  State<BookHome> createState() => _BookHomeState();
}

class _BookHomeState extends State<BookHome> {
  LedgerStore? store;
  late Future<Ledger> opening = open();
  Future<Ledger> open() async {
    final local = LedgerStore.local();
    store = local;
    return local.load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Ledger>(
    future: opening,
    builder: (context, result) {
      final local = store;
      if (result.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (result.hasError) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('账本读取失败'),
                  SelectionArea(child: Text('${result.error}')),
                  TextButton(
                    onPressed: () => setState(() => opening = open()),
                    child: const Text('重新读取'),
                  ),
                  if (local != null)
                    OutlinedButton(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ExchangePage(
                            store: local,
                            book: null,
                            onRestored: (_) {
                              if (mounted) setState(() => opening = open());
                            },
                          ),
                        ),
                      ),
                      child: const Text('从备份恢复'),
                    ),
                ],
              ),
            ),
          ),
        );
      }
      return Overview(
        initial: result.requireData,
        save: local!.save,
        store: local,
      );
    },
  );
}
