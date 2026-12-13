import 'package:intl/intl.dart';

/// Indian Rupee formatting & integer-paise arithmetic utilities.
///
/// Specification Section 7 requires storing INR as integer paise (never floating
/// point) to avoid rounding drift.
class CurrencyFormatter {
  const CurrencyFormatter._();

  static final NumberFormat _inrWhole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrExact = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Formats integer [paise] (e.g. 800000 -> "₹8,000").
  static String formatPaise(int paise) {
    final rupees = paise ~/ 100;
    final rem = (paise % 100).abs();
    if (rem == 0) {
      return _inrWhole.format(rupees);
    }
    return _inrExact.format(paise / 100);
  }

  /// Parses a user-entered whole-rupee string (e.g. "8,500" -> 850000 paise).
  /// Returns null if invalid or non-positive.
  static int? parseRupeesToPaise(String input) {
    final cleaned = input.replaceAll(RegExp(r'[₹,\s]'), '');
    if (cleaned.isEmpty) return null;
    final rupees = int.tryParse(cleaned);
    if (rupees == null || rupees <= 0) return null;
    return rupees * 100;
  }

  /// Computes platform fee in integer paise from [farePaise] and [rateBps].
  /// Example: ₹10,000 (1,000,000 paise) * 500 bps / 10,000 = ₹500 (50,000 paise).
  static int calculatePlatformFeePaise(int farePaise, {int rateBps = 500}) {
    return (farePaise * rateBps) ~/ 10000;
  }

  /// Computes net driver amount in integer paise before taxes/fees.
  static int calculateDriverNetPaise(int farePaise, {int rateBps = 500}) {
    return farePaise - calculatePlatformFeePaise(farePaise, rateBps: rateBps);
  }
}

class DateFormatter {
  const DateFormatter._();

  static final DateFormat _shortDate = DateFormat('dd MMM yyyy');
  static final DateFormat _shortDateTime = DateFormat('dd MMM, hh:mm a');
  static final DateFormat _timeOnly = DateFormat('hh:mm a');

  static String shortDate(DateTime dt) => _shortDate.format(dt);
  static String shortDateTime(DateTime dt) => _shortDateTime.format(dt);
  static String timeOnly(DateTime dt) => _timeOnly.format(dt);
}
