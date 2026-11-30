String decimal(int cents) =>
    '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

String money(int cents) {
  final parts = decimal(cents.abs()).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${cents < 0 ? '−' : ''}¥$whole.${parts.last}';
}

String signedMoney(int cents) => '${cents > 0 ? '+' : ''}${money(cents)}';

int? parseBalance(String input) {
  final value = input.trim();
  if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}
