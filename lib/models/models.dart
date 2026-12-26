/// The seeded categories are ids 1..7 (the last is "Others"); custom ones come after.
const defaultCategoryCount = 7;

class Category {
  final int id;
  final String name;
  final String icon; // key into categoryIcons (utils/formatters.dart)
  final String colorHex;
  const Category(this.id, this.name, this.icon, this.colorHex);
  bool get isCustom => id > defaultCategoryCount;

  factory Category.fromMap(Map<String, Object?> m) => Category(m['id'] as int,
      m['name'] as String, m['icon'] as String, m['color_hex'] as String);
}

class Expense {
  final int? id;
  final double amount;
  final int categoryId;
  final String description;
  final String rawInput; // exactly what the user typed
  final DateTime date;
  const Expense({
    this.id,
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.rawInput,
    required this.date,
  });

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        amount: (m['amount'] as num).toDouble(),
        categoryId: m['category_id'] as int,
        description: (m['description'] as String?) ?? '',
        rawInput: (m['raw_input'] as String?) ?? '',
        date: DateTime.parse(m['transaction_date'] as String),
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'amount': amount,
        'category_id': categoryId,
        'description': description,
        'raw_input': rawInput,
        'transaction_date': date.toIso8601String(),
      };
}

/// A rule that adds the same expense every month on [day] (1-31, clamped to the month).
class Recurring {
  final int? id;
  final double amount;
  final int categoryId;
  final String description;
  final int day;
  const Recurring(
      {this.id,
      required this.amount,
      required this.categoryId,
      required this.description,
      required this.day});

  factory Recurring.fromMap(Map<String, Object?> m) => Recurring(
        id: m['id'] as int?,
        amount: (m['amount'] as num).toDouble(),
        categoryId: m['category_id'] as int,
        description: m['description'] as String,
        day: m['day'] as int,
      );
}
