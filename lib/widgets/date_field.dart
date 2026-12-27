import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import 'expense_tile.dart' show dateLabel;

/// A read-only "Date" field that opens the calendar picker.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.date, required this.onChanged});
  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    // Spending is in the past; keep a date that is already later (e.g. typed "tomorrow") selectable.
    final last = date.isAfter(today) ? date : today;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () async {
        final d = await showDatePicker(
            context: context,
            initialDate: date,
            firstDate: DateTime(2000),
            lastDate: last);
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: const InputDecoration(
            labelText: 'Date', suffixIcon: Icon(SolarIconsOutline.calendar)),
        child: Text(dateLabel(date)),
      ),
    );
  }
}
