import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/core/utils/currency_parser.dart';

void main() {
  test('parses Brazilian currency with thousands and decimal separators', () {
    expect(parseCurrencyAmount('R\$ 1.234,56'), 1234.56);
  });

  test('rejects invalid and negative amounts', () {
    expect(parseCurrencyAmount(''), isNull);
    expect(parseCurrencyAmount('abc'), isNull);
    expect(parseCurrencyAmount('-10,00'), isNull);
  });
}
