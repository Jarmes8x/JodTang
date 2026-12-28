enum TransactionType { expense, income }

class CategoryItem {
  final String id;
  final String name;
  final String emoji;
  final TransactionType type;
  final bool isCustom;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.emoji,
    required this.type,
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'type': type.name,
        'isCustom': isCustom,
      };

  factory CategoryItem.fromJson(Map<String, dynamic> json) {
    return CategoryItem(
      id: json['id'] as String? ?? 'custom_unknown',
      name: json['name'] as String? ?? 'อื่นๆ',
      emoji: json['emoji'] as String? ?? '🏷️',
      type: (json['type'] == 'income')
          ? TransactionType.income
          : TransactionType.expense,
      isCustom: json['isCustom'] as bool? ?? true,
    );
  }
}

class TransactionItem {
  final String id;
  final TransactionType type;
  final double amount;
  final String categoryId;
  final String date; // YYYY-MM-DD
  final String note;
  final int createdAt;

  const TransactionItem({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.date,
    required this.note,
    required this.createdAt,
  });

  TransactionItem copyWith({
    TransactionType? type,
    double? amount,
    String? categoryId,
    String? date,
    String? note,
  }) {
    return TransactionItem(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      date: date ?? this.date,
      note: note ?? this.note,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'categoryId': categoryId,
        'date': date,
        'note': note,
        'createdAt': createdAt,
      };

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: json['id'] as String? ??
          'tx_${DateTime.now().millisecondsSinceEpoch}',
      type: (json['type'] == 'income')
          ? TransactionType.income
          : TransactionType.expense,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      categoryId: json['categoryId'] as String? ?? 'exp_other',
      date: json['date'] as String? ?? todayIso(),
      note: json['note'] as String? ?? '',
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

const List<CategoryItem> defaultExpenseCategories = [
  CategoryItem(id: 'exp_food', name: 'อาหาร', emoji: '🍜', type: TransactionType.expense),
  CategoryItem(id: 'exp_drink', name: 'เครื่องดื่ม', emoji: '☕', type: TransactionType.expense),
  CategoryItem(id: 'exp_transport', name: 'เดินทาง', emoji: '🚆', type: TransactionType.expense),
  CategoryItem(id: 'exp_shopping', name: 'ช้อปปิ้ง', emoji: '🛍️', type: TransactionType.expense),
  CategoryItem(id: 'exp_bills', name: 'บิล/น้ำไฟ', emoji: '💡', type: TransactionType.expense),
  CategoryItem(id: 'exp_home', name: 'ที่อยู่อาศัย', emoji: '🏠', type: TransactionType.expense),
  CategoryItem(id: 'exp_health', name: 'สุขภาพ', emoji: '💊', type: TransactionType.expense),
  CategoryItem(id: 'exp_fun', name: 'บันเทิง', emoji: '🎬', type: TransactionType.expense),
  CategoryItem(id: 'exp_other', name: 'อื่นๆ', emoji: '📦', type: TransactionType.expense),
];

const List<CategoryItem> defaultIncomeCategories = [
  CategoryItem(id: 'inc_salary', name: 'เงินเดือน', emoji: '💼', type: TransactionType.income),
  CategoryItem(id: 'inc_bonus', name: 'โบนัส/พิเศษ', emoji: '🎁', type: TransactionType.income),
  CategoryItem(id: 'inc_business', name: 'ค้าขาย', emoji: '🏪', type: TransactionType.income),
  CategoryItem(id: 'inc_invest', name: 'ลงทุน', emoji: '📈', type: TransactionType.income),
  CategoryItem(id: 'inc_other', name: 'อื่นๆ', emoji: '💰', type: TransactionType.income),
];

const List<String> thaiMonths = [
  'มกราคม', 'กุมภาพันธ์', 'มีนาคม', 'เมษายน', 'พฤษภาคม', 'มิถุนายน',
  'กรกฎาคม', 'สิงหาคม', 'กันยายน', 'ตุลาคม', 'พฤศจิกายน', 'ธันวาคม',
];

const List<String> thaiMonthsShort = [
  'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
  'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
];

String toIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String todayIso() => toIsoDate(DateTime.now());

DateTime parseIsoDate(String iso) {
  final parts = iso.split('-');
  if (parts.length == 3) {
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = int.tryParse(parts[1]) ?? DateTime.now().month;
    final d = int.tryParse(parts[2]) ?? DateTime.now().day;
    return DateTime(y, m, d);
  }
  return DateTime.now();
}

String formatThaiDateHeading(String isoDate) {
  final now = DateTime.now();
  final today = toIsoDate(now);
  final yesterday = toIsoDate(now.subtract(const Duration(days: 1)));

  final dt = parseIsoDate(isoDate);
  final shortStr = '${dt.day} ${thaiMonthsShort[dt.month - 1]} ${dt.year + 543}';

  if (isoDate == today) return 'วันนี้ • $shortStr';
  if (isoDate == yesterday) return 'เมื่อวาน • $shortStr';
  return shortStr;
}

String formatBaht(double amount, {bool showSign = false}) {
  final abs = amount.abs();
  final hasDecimals = (abs * 100).round() % 100 != 0;
  final fixed = hasDecimals ? abs.toStringAsFixed(2) : abs.toStringAsFixed(0);
  final parts = fixed.split('.');
  final intPart = parts[0];
  final buffer = StringBuffer();
  for (int i = 0; i < intPart.length; i++) {
    final posFromRight = intPart.length - i;
    buffer.write(intPart[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  final formatted = parts.length > 1 ? '${buffer.toString()}.${parts[1]}' : buffer.toString();

  if (showSign) {
    if (amount > 0) return '+฿$formatted';
    if (amount < 0) return '-฿$formatted';
    return '฿0';
  }
  return amount < 0 ? '-฿$formatted' : '฿$formatted';
}
