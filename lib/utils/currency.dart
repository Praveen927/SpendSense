import 'package:intl/intl.dart';

/// One currency per install: amounts are stored as plain numbers and only shown
/// with this symbol. Changing it does not convert saved amounts.
class Currency {
  const Currency(this.code, this.symbol, this.name, this.locale,
      {this.digits = 2});
  final String code, symbol, name;
  final String locale; // number grouping: en_IN gives 12,34,567
  final int digits; // decimals when the amount is not whole (JPY has none)
}

const currencies = [
  Currency('INR', '₹', 'Indian rupee', 'en_IN'),
  Currency('USD', r'$', 'US dollar', 'en_US'),
  Currency('EUR', '€', 'Euro', 'en_IE'),
  Currency('GBP', '£', 'British pound', 'en_GB'),
  Currency('AED', 'AED', 'UAE dirham', 'en_AE'),
  Currency('SGD', r'S$', 'Singapore dollar', 'en_SG'),
  Currency('AUD', r'A$', 'Australian dollar', 'en_AU'),
  Currency('CAD', r'C$', 'Canadian dollar', 'en_CA'),
  Currency('JPY', '¥', 'Japanese yen', 'ja_JP', digits: 0),
];

/// The app-wide choice (set by `AppState`, which also saves it).
Currency currentCurrency = currencies.first;

Currency currencyByCode(String? code) => currencies
    .firstWhere((c) => c.code == code, orElse: () => currencies.first);

/// The currency of a device locale such as `en_US`, if we support it.
Currency? currencyForLocale(String locale) {
  try {
    final code = NumberFormat.simpleCurrency(locale: locale).currencyName;
    return currencies.where((c) => c.code == code).firstOrNull;
  } catch (_) {
    return null;
  }
}

final _formats = <String, NumberFormat>{};
NumberFormat _format(Currency c, int digits) => _formats.putIfAbsent(
    '${c.code}$digits',
    () => NumberFormat.currency(
        locale: c.locale, symbol: c.symbol, decimalDigits: digits));

/// ₹14,350 or ₹250.50; the symbol and grouping follow [currentCurrency].
String formatMoney(double amount) {
  final c = currentCurrency;
  final whole = c.digits == 0 || amount == amount.roundToDouble();
  return _format(c, whole ? 0 : c.digits).format(amount);
}

/// Short amount for chart labels: 950, 1.2k, 3.4L, 1.1Cr (rupees) or 1.2k, 3.4M, 1.1B.
String formatCompact(double v) {
  String f(double x, String unit) =>
      '${x.toStringAsFixed(x < 10 ? 1 : 0).replaceAll(RegExp(r'\.0$'), '')}$unit';
  if (currentCurrency.code == 'INR') {
    if (v >= 1e7) return f(v / 1e7, 'Cr');
    if (v >= 1e5) return f(v / 1e5, 'L');
  } else {
    if (v >= 1e9) return f(v / 1e9, 'B');
    if (v >= 1e6) return f(v / 1e6, 'M');
  }
  if (v >= 1e3) return f(v / 1e3, 'k');
  return v.round().toString();
}
