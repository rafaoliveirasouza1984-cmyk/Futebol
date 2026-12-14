double? parseCurrencyAmount(String input) {
  var value = input.trim().replaceAll(RegExp(r'[^0-9,.-]'), '');
  if (value.isEmpty) return null;

  if (value.contains(',')) {
    value = value.replaceAll('.', '').replaceFirst(',', '.');
  }

  final amount = double.tryParse(value);
  if (amount == null || !amount.isFinite || amount < 0) return null;
  return amount;
}
