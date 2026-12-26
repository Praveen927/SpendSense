import '../models/models.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:solar_icons/solar_icons.dart';

/// A CSV text cell: quoted, and a leading = + - @ is defused so a spreadsheet
/// does not run it as a formula.
String csvText(String s) {
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(s) ? "'$s" : s;
  return '"${safe.replaceAll('"', '""')}"';
}

/// Message when adding [added] to [before] crosses 80% or 100% of [limit], else null.
String? budgetAlert(String label, double before, double added, double? limit) {
  if (limit == null || limit <= 0) return null;
  final after = before + added;
  if (before < limit && after >= limit) {
    return after > limit
        ? '$label: ${formatInr(after - limit)} over the ${formatInr(limit)} budget'
        : '$label: the ${formatInr(limit)} budget is used up';
  }
  if (before < limit * 0.8 && after >= limit * 0.8) {
    return '$label: 80% of the ${formatInr(limit)} budget used';
  }
  return null;
}

/// Category.icon is a key into this map (see AppDatabase seed data).
const Map<String, IconData> categoryIcons = {
  'food': SolarIconsBold.chefHat,
  'travel': SolarIconsBold.gasStation,
  'shopping': SolarIconsBold.bagSmile,
  'bills': SolarIconsBold.billList,
  'entertainment': SolarIconsBold.clapperboardPlay,
  'health': SolarIconsBold.medicalKit,
  'other': SolarIconsBold.menuDotsCircle,
  // extra choices for custom categories
  'home': SolarIconsBold.home2,
  'gift': SolarIconsBold.gift,
  'school': SolarIconsBold.diploma,
  'pets': SolarIconsBold.paw,
  'fitness': SolarIconsBold.dumbbell,
  'work': SolarIconsBold.suitcase,
  'travel2': SolarIconsBold.globus,
  'savings': SolarIconsBold.moneyBag,
};

IconData iconForCategoryKey(String key) =>
    categoryIcons[key] ?? SolarIconsBold.menuDotsCircle;

Color colorFromHex(String hex) {
  final h = hex.replaceAll('#', '');
  return h.length == 6
      ? Color(int.parse('FF$h', radix: 16))
      : const Color(0xFF94A3B8);
}

final _inr =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inrPaise =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

/// Rupees with Indian digit grouping: ₹14,350 or ₹250.50.
String formatInr(double amount) =>
    (amount == amount.roundToDouble() ? _inr : _inrPaise).format(amount);

String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

String dayKey(DateTime d) =>
    '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

/// Short Indian-style amount for chart axes: 950, 1.2k, 3.4L, 1.1Cr.
String formatCompact(double v) {
  String f(double x, String unit) =>
      '${x.toStringAsFixed(x < 10 ? 1 : 0).replaceAll(RegExp(r'\.0$'), '')}$unit';
  if (v >= 1e7) return f(v / 1e7, 'Cr');
  if (v >= 1e5) return f(v / 1e5, 'L');
  if (v >= 1e3) return f(v / 1e3, 'k');
  return v.round().toString();
}

/// One bright colour per category, picked to match the app palette.
const _categoryShades = [
  Color(0xFFFEA86B), // Food: orange
  Color(0xFF5CC9FB), // Travel: sky blue
  Color(0xFFF473B7), // Shopping: pink
  Color(0xFFF7CC64), // Bills: yellow
  Color(0xFFA98BFA), // Entertainment: violet
  Color(0xFF32D6B9), // Health: teal
  Color(0xFFA5B4CD), // Others: grey-blue
  Color(0xFF7C8AFF), // custom categories continue here
];
Color categoryColor(Category c) =>
    _categoryShades[(c.id - 1) % _categoryShades.length];
