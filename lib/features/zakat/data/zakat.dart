import 'package:intl/intl.dart' show NumberFormat;

/// Zakat on money, gold and trade goods held for a full year.
///
/// The threshold is the value of 85 grams of gold and the share is a fortieth,
/// as in fatwas 6203 and 6231 of Egypt's Dar al-Ifta. Which karat to price the
/// gold by is left to the fatwa the user follows.
class Zakat {
  const Zakat({
    required this.goldPrice,
    required this.owned,
    required this.owing,
  });

  static const thresholdGrams = 85;
  static const share = 1 / 40;

  /// The price of one gram of gold.
  final double goldPrice;

  /// Everything zakat is due on, in the same currency.
  final double owned;

  /// Debts to be paid from it.
  final double owing;

  double get threshold => goldPrice * thresholdGrams;
  double get net => owned > owing ? owned - owing : 0;
  bool get isDue => threshold > 0 && net >= threshold;
  double get amount => isDue ? net * share : 0;

  /// Reads an amount typed with any digits, or zero when there is none.
  static double parse(String text) {
    final digits = text
        .replaceAllMapped(
          RegExp('[٠-٩۰-۹]'),
          (match) => '${match[0]!.codeUnitAt(0) & 0xF}',
        )
        .replaceAll('٫', '.')
        .replaceAll(RegExp(r'[,،٬\s]'), '');
    final value = double.tryParse(digits) ?? 0;
    return value.isFinite && value > 0 ? value : 0;
  }

  static final _format = NumberFormat('#,##0.##', 'en');

  static String format(double amount) => _format.format(amount);
}
