// Plain data classes for SpendSense.

class Category {
  final int id;
  final String name;
  final String icon; // key into categoryIcons map
  final String colorHex;

  const Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorHex,
  });

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as int,
        name: m['name'] as String,
        icon: (m['icon'] as String?) ?? 'other',
        colorHex: (m['color_hex'] as String?) ?? '#94A3B8',
      );
}

class Expense {
  final int? id;
  final double amount;
  final int categoryId;
  final String description;
  final String rawInput;
  final DateTime date;
  final DateTime createdAt;

  const Expense({
    this.id,
    required this.amount,
    required this.categoryId,
    required this.description,
    required this.rawInput,
    required this.date,
    required this.createdAt,
  });

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        amount: (m['amount'] as num).toDouble(),
        categoryId: m['category_id'] as int,
        description: (m['description'] as String?) ?? '',
        rawInput: (m['raw_input'] as String?) ?? '',
        date: DateTime.parse(m['transaction_date'] as String),
        createdAt: DateTime.parse((m['created_at'] as String?) ?? m['transaction_date'] as String),
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'amount': amount,
        'category_id': categoryId,
        'description': description,
        'raw_input': rawInput,
        'transaction_date': date.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
        'is_recurring': 0,
      };
}

class Budget {
  final int id;
  final int? categoryId; // null = overall monthly budget
  final double monthlyLimit;
  final String monthYear; // e.g. 2026-12

  const Budget({
    required this.id,
    required this.categoryId,
    required this.monthlyLimit,
    required this.monthYear,
  });

  factory Budget.fromMap(Map<String, Object?> m) => Budget(
        id: m['id'] as int,
        categoryId: m['category_id'] as int?,
        monthlyLimit: (m['monthly_limit'] as num).toDouble(),
        monthYear: m['month_year'] as String,
      );
}

class KeywordRule {
  final String keyword;
  final int categoryId;
  final int usageCount;

  const KeywordRule({
    required this.keyword,
    required this.categoryId,
    required this.usageCount,
  });

  factory KeywordRule.fromMap(Map<String, Object?> m) => KeywordRule(
        keyword: m['keyword'] as String,
        categoryId: m['category_id'] as int,
        usageCount: (m['usage_count'] as int?) ?? 0,
      );
}
