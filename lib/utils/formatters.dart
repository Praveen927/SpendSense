import '../models/models.dart';
import 'currency.dart';
export 'currency.dart' show currentCurrency, formatMoney, formatCompact;

import 'package:flutter/material.dart';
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
        ? '$label: ${formatMoney(after - limit)} over the ${formatMoney(limit)} budget'
        : '$label: the ${formatMoney(limit)} budget is used up';
  }
  if (before < limit * 0.8 && after >= limit * 0.8) {
    return '$label: 80% of the ${formatMoney(limit)} budget used';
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

String monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

String dayKey(DateTime d) =>
    '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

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
