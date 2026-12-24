import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Fixed icon set. Category.icon is a key into this map.
const Map<String, IconData> categoryIcons = {
  'food': Icons.restaurant,
  'groceries': Icons.local_grocery_store_outlined,
  'travel': Icons.local_gas_station_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'bills': Icons.receipt_long_outlined,
  'entertainment': Icons.movie_outlined,
  'health': Icons.medical_services_outlined,
  'subscriptions': Icons.subscriptions_outlined,
  'other': Icons.more_horiz,
};

IconData iconForCategoryKey(String key) =>
    categoryIcons[key] ?? Icons.more_horiz;

Color colorFromHex(String hex) {
  final h = hex.replaceAll('#', '');
  if (h.length == 6) {
    return Color(int.parse('FF$h', radix: 16));
  }
  return const Color(0xFF94A3B8);
}

/// Formats an amount as Indian rupees, e.g. ₹14,350 or ₹250.50.
String formatInr(double amount, {bool decimals = false}) {
  final hasPaise = amount != amount.roundToDouble();
  final fmt = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: (decimals || hasPaise) ? 2 : 0,
  );
  return fmt.format(amount);
}

String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

String monthLabel(DateTime d) => DateFormat('MMMM yyyy').format(d);

String shortDate(DateTime d) => DateFormat('d MMM').format(d);

String relativeDay(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return shortDate(d);
}

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);

DateTime endOfMonth(DateTime d) => DateTime(d.year, d.month + 1, 1);

DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);
