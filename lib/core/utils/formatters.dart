import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final DateFormat _dateTime = DateFormat("EEE, dd/MM 'às' HH:mm", 'pt_BR');
  static final DateFormat _shortDate = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final DateFormat _timeOnly = DateFormat('HH:mm', 'pt_BR');
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$',
  );

  static String formatDataHora(DateTime dateTime) {
    final local = dateTime.toLocal();
    final formatted = _dateTime.format(local);
    if (formatted.isEmpty) return formatted;
    return formatted[0].toUpperCase() + formatted.substring(1);
  }

  static String formatData(DateTime dateTime) =>
      _shortDate.format(dateTime.toLocal());

  static String formatHora(DateTime dateTime) =>
      _timeOnly.format(dateTime.toLocal());

  static String formatValor(num valor) => _currency.format(valor);
}
