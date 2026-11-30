import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';

Future<void> main() async {
  final driver = await FlutterDriver.connect();
  const timeout = Duration(seconds: 15);
  Future<void> tap(SerializableFinder f) => driver.tap(f, timeout: timeout);
  Future<void> click(String s) => tap(find.text(s));
  Future<void> fill(SerializableFinder f, String s) async {
    await tap(f);
    await driver.enterText(s, timeout: timeout);
  }

  Future<void> date(String s) async {
    await tap(find.byValueKey('book-date'));
    await fill(find.byType('TextField'), s);
    await click('确定');
    await driver.waitForAbsent(find.byType('AlertDialog'), timeout: timeout);
  }

  Future<void> total(String s) async {
    final actual = await driver.getText(
      find.byValueKey('book-total'),
      timeout: timeout,
    );
    if (actual != s) throw StateError('Expected $s, got $actual');
  }

  Future<void> finish() async {
    await click('保存');
    await driver.waitFor(find.text('添加新来源'), timeout: timeout);
    await click('保存');
    await driver.waitFor(find.byValueKey('book-total'), timeout: timeout);
  }

  try {
    if (Platform.environment['MONEY_POT_TEST_PHASE'] == 'write') {
      await total('¥12,345.67');
      await date('2024-10-01');
      await click('定个小目标，开始攒钱吧！');
      await fill(find.byType('TextField'), '12600');
      await click('开启目标');
      await driver.waitFor(find.text('还差 ¥254.33 · 已攒 0 天'), timeout: timeout);
      await click('新增记录');
      await click('添加新来源');
      await fill(find.byValueKey('source-name'), '测试钱包');
      await click('添加');
      await click('测试钱包');
      await click('添加资产种类');
      await fill(find.byValueKey('kind-0'), '余额');
      await fill(find.byValueKey('balance-0'), '200.10');
      await finish();
      await total('¥12,545.77');
      await date('2024-10-02');
      for (final amount in ['250.55', '260.56']) {
        await click('新增记录');
        await click('测试钱包');
        await fill(find.byValueKey('balance-0'), amount);
        await finish();
      }
    }
    await date('2024-10-02');
    await total('¥12,606.23');
    await tap(find.byValueKey('nav-savings'));
    if (Platform.environment['MONEY_POT_TEST_PHASE'] == 'write') {
      await click('用时 1 天 · 开启新目标');
      await fill(find.byType('TextField'), '20000');
      await click('开启目标');
    }
    await driver.waitFor(find.text('还差 ¥7,393.77 · 已攒 0 天'), timeout: timeout);
    await driver.waitFor(find.text('1 天'), timeout: timeout);
    await tap(find.byValueKey('nav-overview'));
    await tap(find.byValueKey('growth-range'));
    await click('本年累计');
    await click('近一年');
    await click('近6个月');
    await click('自定义');
    await fill(find.byValueKey('range-start'), '2024-10-01');
    await fill(find.byValueKey('range-end'), '2024-10-01');
    await click('应用');
    await driver.waitFor(find.text('2024-10-01　¥12,545.77'), timeout: timeout);
    await total('¥12,606.23');
    await tap(find.byValueKey('nav-statistics'));
    await driver.waitFor(find.text('97.9%'), timeout: timeout);
    final link = find.byValueKey('source-detail-测试银行');
    await driver.scrollIntoView(link);
    await tap(link);
    await driver.waitFor(find.text('活期走势'), timeout: timeout);
    await driver.scrollIntoView(find.text('自动归档'));
    await click('自动归档');
    await driver.waitFor(find.text('活期走势'), timeout: timeout);
    await tap(find.byValueKey('source-back'));
    await tap(find.byValueKey('nav-history'));
    await driver.waitFor(find.text('旧版余额 · 2024-10-01'), timeout: timeout);
    await tap(find.byValueKey('event-4'));
    await driver.waitFor(
      find.text('修改余额 · 测试钱包 · 余额　¥250.55 → ¥260.56'),
      timeout: timeout,
    );
    await click('查看当日总览');
    await date('2024-10-01');
    await total('¥12,545.77');
    await click('新增记录');
    await driver.waitFor(find.text('¥12,345.67'), timeout: timeout);
    await driver.waitFor(find.text('¥200.10'), timeout: timeout);
    stdout.writeln(
      'Verified v1 compatibility, staged edits, same-day history, statistics and restart totals.',
    );
  } finally {
    await driver.close();
  }
}
