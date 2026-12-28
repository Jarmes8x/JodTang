import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class JodTangStorage {
  static const String _txKey = 'jodtang_v1_transactions';
  static const String _catKey = 'jodtang_v1_custom_categories';

  Future<List<TransactionItem>> loadTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_txKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(TransactionItem.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> saveTransactions(List<TransactionItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_txKey, encoded);
  }

  Future<List<CategoryItem>> loadCustomCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_catKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(CategoryItem.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> saveCustomCategories(List<CategoryItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_catKey, encoded);
  }

  String exportBackupJson(
    List<TransactionItem> transactions,
    List<CategoryItem> customCategories,
  ) {
    final payload = {
      'app': 'jodtang',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'transactions': transactions.map((e) => e.toJson()).toList(),
      'customCategories': customCategories.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  ({List<TransactionItem> transactions, List<CategoryItem> customCategories})
      parseBackupJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic> || decoded['transactions'] is! List) {
      throw const FormatException('รูปแบบไฟล์สำรองไม่ถูกต้อง');
    }

    final txs = (decoded['transactions'] as List)
        .whereType<Map<String, dynamic>>()
        .map(TransactionItem.fromJson)
        .toList();

    final cats = <CategoryItem>[];
    final rawCats = decoded['customCategories'];
    if (rawCats is List) {
      cats.addAll(
        rawCats.whereType<Map<String, dynamic>>().map(CategoryItem.fromJson),
      );
    } else if (rawCats is Map<String, dynamic>) {
      for (final typeKey in ['expense', 'income']) {
        final list = rawCats[typeKey];
        if (list is List) {
          for (final item in list.whereType<Map<String, dynamic>>()) {
            cats.add(CategoryItem.fromJson({...item, 'type': typeKey}));
          }
        }
      }
    }

    return (transactions: txs, customCategories: cats);
  }
}
