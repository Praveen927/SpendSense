/// Deterministic fast-path parser. No AI needed for simple sentences like
/// "Spent ₹250 on lunch" or "Paid 1200 for petrol yesterday".
class RuleParse {
  final double? amount;
  final String? categoryName;
  final String description;
  final DateTime date;

  const RuleParse({
    required this.amount,
    required this.categoryName,
    required this.description,
    required this.date,
  });

  bool get isComplete => amount != null && categoryName != null;
}

class RuleParser {
  /// Keyword -> category name. The first match wins.
  static const Map<String, String> categoryKeywords = {
    // Food & Dining
    'lunch': 'Food & Dining',
    'dinner': 'Food & Dining',
    'breakfast': 'Food & Dining',
    'coffee': 'Food & Dining',
    'tea': 'Food & Dining',
    'restaurant': 'Food & Dining',
    'cafe': 'Food & Dining',
    'pizza': 'Food & Dining',
    'burger': 'Food & Dining',
    'snack': 'Food & Dining',
    'food': 'Food & Dining',
    'swiggy': 'Food & Dining',
    'zomato': 'Food & Dining',
    'dosa': 'Food & Dining',
    'biryani': 'Food & Dining',
    // Groceries
    'grocery': 'Groceries',
    'groceries': 'Groceries',
    'vegetables': 'Groceries',
    'milk': 'Groceries',
    'fruits': 'Groceries',
    'kirana': 'Groceries',
    'supermarket': 'Groceries',
    'bigbasket': 'Groceries',
    'blinkit': 'Groceries',
    'zepto': 'Groceries',
    // Travel & Fuel
    'petrol': 'Travel & Fuel',
    'diesel': 'Travel & Fuel',
    'fuel': 'Travel & Fuel',
    'auto': 'Travel & Fuel',
    'cab': 'Travel & Fuel',
    'uber': 'Travel & Fuel',
    'ola': 'Travel & Fuel',
    'taxi': 'Travel & Fuel',
    'bus': 'Travel & Fuel',
    'train': 'Travel & Fuel',
    'metro': 'Travel & Fuel',
    'flight': 'Travel & Fuel',
    'toll': 'Travel & Fuel',
    'parking': 'Travel & Fuel',
    // Shopping
    'clothes': 'Shopping',
    'shirt': 'Shopping',
    'shoes': 'Shopping',
    'amazon': 'Shopping',
    'flipkart': 'Shopping',
    'shopping': 'Shopping',
    'myntra': 'Shopping',
    // Bills & Utilities
    'electricity': 'Bills & Utilities',
    'water bill': 'Bills & Utilities',
    'bill': 'Bills & Utilities',
    'recharge': 'Bills & Utilities',
    'internet': 'Bills & Utilities',
    'broadband': 'Bills & Utilities',
    'rent': 'Bills & Utilities',
    // Entertainment
    'movie': 'Entertainment',
    'cinema': 'Entertainment',
    'netflix': 'Entertainment',
    'game': 'Entertainment',
    'concert': 'Entertainment',
    'party': 'Entertainment',
    // Health & Medical
    'medicine': 'Health & Medical',
    'doctor': 'Health & Medical',
    'pharmacy': 'Health & Medical',
    'hospital': 'Health & Medical',
    'gym': 'Health & Medical',
    'medical': 'Health & Medical',
    // Subscriptions & EMIs
    'subscription': 'Subscriptions & EMIs',
    'emi': 'Subscriptions & EMIs',
    'insurance': 'Subscriptions & EMIs',
    'spotify': 'Subscriptions & EMIs',
    'prime': 'Subscriptions & EMIs',
  };

  static final RegExp _currencyPrefixed = RegExp(
    r'(?:₹|rs\.?|inr)\s*([0-9][0-9,]*(?:\.[0-9]+)?)\s*([kK])?',
    caseSensitive: false,
  );
  static final RegExp _plainNumber = RegExp(
    r'([0-9][0-9,]*(?:\.[0-9]+)?)\s*([kK])?(?:\s*(?:rs|rupees|inr))?',
    caseSensitive: false,
  );

  static double? _parseAmount(String text) {
    var match = _currencyPrefixed.firstMatch(text);
    if (match == null) {
      // Prefer a number that is not part of a date or a word.
      for (final m in _plainNumber.allMatches(text)) {
        match = m;
        break;
      }
    }
    if (match == null) return null;
    if (match.groupCount < 2 || match.group(1) == null) return null;
    final raw = match.group(1)!.replaceAll(',', '');
    var value = double.tryParse(raw);
    if (value == null) return null;
    final suffix = match.group(2);
    if (suffix != null && suffix.toLowerCase() == 'k') {
      value = value * 1000;
    }
    return value;
  }

  /// Whole-word check, so "tea" does not match inside "instead".
  static bool containsWord(String text, String word) {
    final pattern = RegExp('(^|[^a-z])${RegExp.escape(word)}([^a-z]|\$)');
    return pattern.hasMatch(text);
  }

  static String? _parseCategory(String lowerText) {
    for (final entry in categoryKeywords.entries) {
      if (containsWord(lowerText, entry.key)) return entry.value;
    }
    return null;
  }

  static DateTime _parseDate(String lowerText, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (lowerText.contains('day before yesterday')) {
      return today.subtract(const Duration(days: 2));
    }
    if (lowerText.contains('yesterday')) {
      return today.subtract(const Duration(days: 1));
    }
    if (lowerText.contains('tomorrow')) {
      return today.add(const Duration(days: 1));
    }
    return today;
  }

  static String _cleanDescription(String text) {
    var s = text;
    // Remove amount tokens with prefixes.
    s = s.replaceAll(_currencyPrefixed, ' ');
    s = s.replaceAll(RegExp(r'\b(rs\.?|rupees|inr)\b', caseSensitive: false), ' ');
    // Remove date words.
    s = s.replaceAll(
        RegExp(r'\b(today|yesterday|tomorrow|day before yesterday)\b',
            caseSensitive: false),
        ' ');
    // Remove common filler verbs and prepositions.
    s = s.replaceAll(
        RegExp(r'\b(spent|paid|bought|purchase[ds]?|for|on|at|the|a|an|my)\b',
            caseSensitive: false),
        ' ');
    // Remove bare numbers left over.
    s = s.replaceAll(RegExp(r'\b[0-9][0-9,]*(\.[0-9]+)?[kK]?\b'), ' ');
    s = s.replaceAll(RegExp(r'[₹.,!?]'), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (s.isEmpty) return text.trim();
    return s[0].toUpperCase() + s.substring(1);
  }

  static RuleParse parse(String input, {DateTime? now}) {
    final text = input.trim();
    final lower = text.toLowerCase();
    final n = now ?? DateTime.now();
    final amount = _parseAmount(text);
    final category = _parseCategory(lower);
    final description = _cleanDescription(text);
    return RuleParse(
      amount: amount,
      categoryName: category,
      description: description.isEmpty ? text : description,
      date: _parseDate(lower, n),
    );
  }

  /// Finds a category name mentioned in free text (used by Ask).
  static String? categoryIn(String text) {
    final lower = text.toLowerCase();
    // Direct category names first, e.g. "food & dining".
    const alias = {
      'food': 'Food & Dining',
      'grocer': 'Groceries',
      'travel': 'Travel & Fuel',
      'fuel': 'Travel & Fuel',
      'transport': 'Travel & Fuel',
      'shopping': 'Shopping',
      'bill': 'Bills & Utilities',
      'utilit': 'Bills & Utilities',
      'entertainment': 'Entertainment',
      'health': 'Health & Medical',
      'medical': 'Health & Medical',
      'subscription': 'Subscriptions & EMIs',
      'emi': 'Subscriptions & EMIs',
      'misc': 'Miscellaneous',
      'other': 'Miscellaneous',
    };
    for (final entry in alias.entries) {
      if (lower.contains(entry.key)) return entry.value;
    }
    return _parseCategory(lower);
  }
}
