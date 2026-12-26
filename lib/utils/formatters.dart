import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Category.icon is a key into this map (see AppDatabase seed data).
const Map<String, IconData> categoryIcons = {
  'food': Icons.restaurant,
  'travel': Icons.local_gas_station_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'bills': Icons.receipt_long_outlined,
  'entertainment': Icons.movie_outlined,
  'health': Icons.medical_services_outlined,
  'other': Icons.more_horiz,
};

IconData iconForCategoryKey(String key) =>
    categoryIcons[key] ?? Icons.more_horiz;

Color colorFromHex(String hex) {
  final h = hex.replaceAll('#', '');
  return h.length == 6
      ? Color(int.parse('FF$h', radix: 16))
      : const Color(0xFF94A3B8);
}

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inrPaise = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

/// Rupees with Indian digit grouping: ₹14,350 or ₹250.50.
String formatInr(double amount) =>
    (amount == amount.roundToDouble() ? _inr : _inrPaise).format(amount);

String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
