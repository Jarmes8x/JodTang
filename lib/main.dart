import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JodTangApp());
}

class JodTangApp extends StatelessWidget {
  const JodTangApp({super.key});

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF0F766E);
    return MaterialApp(
      title: 'จดตังค์',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          surface: const Color(0xFFF3F6F9),
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6F9),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF3F6F9),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final JodTangStorage _storage = JodTangStorage();

  int _tabIndex = 0;
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month; // 1-12

  String _homeTypeFilter = 'all'; // all | expense | income
  String _searchQuery = '';
  String _searchTypeFilter = 'all';
  String _searchScope = 'all'; // all | month
  String _searchCategoryId = 'all';

  List<TransactionItem> _transactions = [];
  List<CategoryItem> _customCategories = [];
  bool _loading = true;

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _newCatNameController = TextEditingController();
  final TextEditingController _newCatEmojiController =
      TextEditingController(text: '🏷️');
  TransactionType _newCatType = TransactionType.expense;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _newCatNameController.dispose();
    _newCatEmojiController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final txs = await _storage.loadTransactions();
    final cats = await _storage.loadCustomCategories();
    if (!mounted) return;
    setState(() {
      _transactions = txs;
      _customCategories = cats;
      _loading = false;
    });
  }

  List<CategoryItem> _categoriesFor(TransactionType type) {
    final defaults = type == TransactionType.expense
        ? defaultExpenseCategories
        : defaultIncomeCategories;
    final customs = _customCategories.where((c) => c.type == type).toList();
    return [...defaults, ...customs];
  }

  CategoryItem _findCategory(TransactionType type, String id) {
    final list = _categoriesFor(type);
    for (final c in list) {
      if (c.id == id) return c;
    }
    return CategoryItem(
      id: id,
      name: 'อื่นๆ',
      emoji: type == TransactionType.income ? '💰' : '📦',
      type: type,
    );
  }

  String get _monthPrefix =>
      '${_selectedYear.toString().padLeft(4, '0')}-${_selectedMonth.toString().padLeft(2, '0')}';

  List<TransactionItem> get _monthTransactions {
    final list = _transactions
        .where((tx) => tx.date.startsWith(_monthPrefix))
        .toList();
    list.sort((a, b) {
      final dateCmp = b.date.compareTo(a.date);
      if (dateCmp != 0) return dateCmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _openTransactionSheet({TransactionItem? editing}) async {
    final result = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TransactionSheet(
        editing: editing,
        categoriesFor: _categoriesFor,
      ),
    );

    if (result == null) return;

    if (result.deleted && editing != null) {
      setState(() {
        _transactions.removeWhere((t) => t.id == editing.id);
      });
      await _storage.saveTransactions(_transactions);
      _showSnack('ลบรายการเรียบร้อย');
      return;
    }

    if (result.item != null) {
      final item = result.item!;
      setState(() {
        if (editing != null) {
          final idx = _transactions.indexWhere((t) => t.id == editing.id);
          if (idx != -1) _transactions[idx] = item;
        } else {
          _transactions.add(item);
          final dt = parseIsoDate(item.date);
          _selectedYear = dt.year;
          _selectedMonth = dt.month;
        }
      });
      await _storage.saveTransactions(_transactions);
      _showSnack(editing != null ? 'แก้ไขรายการแล้ว' : 'บันทึกรายการแล้ว');
    }
  }

  Future<void> _addCustomCategory() async {
    final name = _newCatNameController.text.trim();
    final emoji = _newCatEmojiController.text.trim().isEmpty
        ? '🏷️'
        : _newCatEmojiController.text.trim();
    if (name.isEmpty) return;

    final cat = CategoryItem(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      emoji: emoji,
      type: _newCatType,
      isCustom: true,
    );
    setState(() {
      _customCategories.add(cat);
      _newCatNameController.clear();
    });
    await _storage.saveCustomCategories(_customCategories);
    _showSnack('เพิ่มหมวดหมู่ "$name" แล้ว');
  }

  Future<void> _deleteCustomCategory(String id) async {
    setState(() {
      _customCategories.removeWhere((c) => c.id == id);
    });
    await _storage.saveCustomCategories(_customCategories);
    _showSnack('ลบหมวดหมู่แล้ว');
  }

  Future<void> _exportBackup() async {
    final jsonStr = _storage.exportBackupJson(_transactions, _customCategories);
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('สำรองข้อมูล (JSON)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'คัดลอกข้อมูลสำรองไปยังคลิปบอร์ดแล้ว คุณสามารถวางเก็บไว้ในแอป Notes หรือส่งเก็บไว้ในแชทส่วนตัวได้เลย',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              height: 140,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  jsonStr,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup() async {
    final controller = TextEditingController();
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('นำเข้าข้อมูล (JSON)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'วางข้อความ JSON ที่สำรองไว้ด้านล่าง',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: '{"app": "jodtang", ...}',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'merge'),
            child: const Text('นำเข้าแบบรวม'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'replace'),
            child: const Text('แทนที่ทั้งหมด'),
          ),
        ],
      ),
    );

    if (action == null) return;
    try {
      final parsed = _storage.parseBackupJson(controller.text.trim());
      setState(() {
        if (action == 'replace') {
          _transactions = parsed.transactions;
          _customCategories = parsed.customCategories;
        } else {
          final existingTxIds = _transactions.map((e) => e.id).toSet();
          for (final tx in parsed.transactions) {
            if (!existingTxIds.contains(tx.id)) _transactions.add(tx);
          }
          final existingCatIds = _customCategories.map((e) => e.id).toSet();
          for (final cat in parsed.customCategories) {
            if (!existingCatIds.contains(cat.id)) _customCategories.add(cat);
          }
        }
      });
      await _storage.saveTransactions(_transactions);
      await _storage.saveCustomCategories(_customCategories);
      _showSnack('นำเข้าข้อมูลเรียบร้อยแล้ว');
    } catch (_) {
      _showSnack('รูปแบบข้อมูล JSON ไม่ถูกต้อง');
    }
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ยืนยันการล้างข้อมูล'),
        content: const Text(
          'ต้องการล้างรายการรายรับ-รายจ่ายทั้งหมดในเครื่องใช่หรือไม่? (ไม่สามารถกู้คืนได้หากไม่ได้สำรองไว้)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE11D48)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ล้างทั้งหมด'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _transactions.clear());
    await _storage.saveTransactions(_transactions);
    _showSnack('ล้างข้อมูลทั้งหมดแล้ว');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.asset(
                'assets/icon.png',
                width: 38,
                height: 38,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'จดตังค์',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                Text(
                  'บันทึกรายรับ-รายจ่าย',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: ActionChip(
              label: const Text(
                'เดือนนี้',
                style: TextStyle(
                  color: Color(0xFF0F766E),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              shape: const StadiumBorder(),
              onPressed: () {
                final now = DateTime.now();
                setState(() {
                  _selectedYear = now.year;
                  _selectedMonth = now.month;
                  _tabIndex = 0;
                });
                _showSnack('กลับมายังเดือนปัจจุบันแล้ว');
              },
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tabIndex,
              children: [
                _buildHomeTab(),
                _buildSearchTab(),
                _buildSettingsTab(),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openTransactionSheet(),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 28),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFCCFBF1),
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: Color(0xFF0F766E)),
            label: 'หน้าหลัก',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search, color: Color(0xFF0F766E)),
            label: 'ค้นหา',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings, color: Color(0xFF0F766E)),
            label: 'ตั้งค่า',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final monthTx = _monthTransactions;
    double income = 0;
    double expense = 0;
    final catTotals = <String, double>{};

    for (final tx in monthTx) {
      if (tx.type == TransactionType.income) {
        income += tx.amount;
      } else {
        expense += tx.amount;
        catTotals[tx.categoryId] = (catTotals[tx.categoryId] ?? 0) + tx.amount;
      }
    }

    final net = income - expense;
    final ratio = income > 0
        ? (expense / income).clamp(0.0, 1.0)
        : (expense > 0 ? 1.0 : 0.0);

    final topCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top4 = topCats.take(4).toList();

    final filteredTx = _homeTypeFilter == 'all'
        ? monthTx
        : monthTx
            .where((tx) => tx.type.name == _homeTypeFilter)
            .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        // Month Selector
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _selectedMonth--;
                    if (_selectedMonth < 1) {
                      _selectedMonth = 12;
                      _selectedYear--;
                    }
                  });
                },
              ),
              Text(
                '${thaiMonths[_selectedMonth - 1]} ${_selectedYear + 543}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _selectedMonth++;
                    if (_selectedMonth > 12) {
                      _selectedMonth = 1;
                      _selectedYear++;
                    }
                  });
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Balance Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(15, 118, 110, 0.25),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'ยอดคงเหลือเดือนนี้',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color.fromRGBO(255, 255, 255, 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${monthTx.length} รายการ',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                formatBaht(net),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _StatPill(
                      title: 'รายรับ',
                      value: formatBaht(income),
                      dotColor: const Color(0xFF6EE7B7),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatPill(
                      title: 'รายจ่าย',
                      value: formatBaht(expense),
                      dotColor: const Color(0xFFFDA4AF),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: const Color.fromRGBO(255, 255, 255, 0.22),
                  valueColor: const AlwaysStoppedAnimation(Color(0xFFFDA4AF)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Category Summary
        if (expense > 0) ...[
          const Text(
            'สรุปหมวดหมู่รายจ่าย',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: top4.map((entry) {
                final cat = _findCategory(TransactionType.expense, entry.key);
                final pct = (entry.value / expense * 100).round();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${cat.emoji} ${cat.name}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${formatBaht(entry.value)} ($pct%)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: entry.value / expense,
                          minHeight: 7,
                          backgroundColor: const Color(0xFFF1F5F9),
                          valueColor: const AlwaysStoppedAnimation(Color(0xFF0F766E)),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),
        ],

        // Transaction Header & Filter
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'รายการล่าสุด',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            _TypeFilterBar(
              value: _homeTypeFilter,
              onChanged: (v) => setState(() => _homeTypeFilter = v),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildGroupedList(
          filteredTx,
          emptyTitle: 'ยังไม่มีรายการในเดือนนี้',
          emptySubtitle: 'กดปุ่ม + ด้านล่างขวาเพื่อเริ่มบันทึกรายรับ-รายจ่าย',
        ),
      ],
    );
  }

  Widget _buildSearchTab() {
    final allCats = _searchTypeFilter == 'all'
        ? [
            ..._categoriesFor(TransactionType.expense),
            ..._categoriesFor(TransactionType.income),
          ]
        : _categoriesFor(_searchTypeFilter == 'income'
            ? TransactionType.income
            : TransactionType.expense);

    final q = _searchQuery.trim().toLowerCase();
    final results = _transactions.where((tx) {
      if (_searchScope == 'month' && !tx.date.startsWith(_monthPrefix)) {
        return false;
      }
      if (_searchTypeFilter != 'all' && tx.type.name != _searchTypeFilter) {
        return false;
      }
      if (_searchCategoryId != 'all' && tx.categoryId != _searchCategoryId) {
        return false;
      }
      if (q.isNotEmpty) {
        final cat = _findCategory(tx.type, tx.categoryId);
        final hay = '${cat.name} ${tx.note} ${tx.amount} ${tx.date}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final d = b.date.compareTo(a.date);
        return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
      });

    final net = results.fold<double>(
      0,
      (sum, tx) => sum + (tx.type == TransactionType.income ? tx.amount : -tx.amount),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: InputDecoration(
            hintText: 'ค้นหาโน้ต, หมวดหมู่ หรือจำนวนเงิน...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _TypeFilterBar(
              value: _searchTypeFilter,
              onChanged: (v) => setState(() {
                _searchTypeFilter = v;
                _searchCategoryId = 'all';
              }),
            ),
            DropdownButton<String>(
              value: _searchScope,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('ทุกเดือน')),
                DropdownMenuItem(value: 'month', child: Text('เดือนที่เลือก')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _searchScope = v);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: const Text('ทุกหมวดหมู่'),
                  selected: _searchCategoryId == 'all',
                  onSelected: (_) => setState(() => _searchCategoryId = 'all'),
                ),
              ),
              ...allCats.map(
                (c) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('${c.emoji} ${c.name}'),
                    selected: _searchCategoryId == c.id,
                    onSelected: (_) => setState(() => _searchCategoryId = c.id),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ผลลัพธ์', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  Text('${results.length} รายการ', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('ยอดรวมสุทธิ', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                  Text(formatBaht(net, showSign: true), style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildGroupedList(
          results,
          emptyTitle: 'ไม่พบรายการที่ค้นหา',
          emptySubtitle: 'ลองเปลี่ยนคำค้นหาหรือตัวกรองหมวดหมู่ดูอีกครั้ง',
        ),
      ],
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        // Backup & Restore
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('สำรองและนำเข้าข้อมูล', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'ข้อมูลทั้งหมดเก็บไว้ในเครื่องแบบออฟไลน์ สามารถคัดลอก JSON เพื่อสำรองหรือกู้คืนได้ทุกเมื่อ',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                leading: const Text('💾', style: TextStyle(fontSize: 22)),
                title: const Text('สำรองข้อมูล (คัดลอก JSON)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('คัดลอกข้อมูลทั้งหมดไปเก็บไว้'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _exportBackup,
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                leading: const Text('📂', style: TextStyle(fontSize: 22)),
                title: const Text('นำเข้าข้อมูล (วาง JSON)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('กู้คืนหรือรวมข้อมูลจากสำรองเดิม'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _importBackup,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Custom Categories
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('เพิ่มหมวดหมู่ใหม่', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(value: TransactionType.expense, label: Text('รายจ่าย')),
                  ButtonSegment(value: TransactionType.income, label: Text('รายรับ')),
                ],
                selected: {_newCatType},
                onSelectionChanged: (s) => setState(() => _newCatType = s.first),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: TextField(
                      controller: _newCatEmojiController,
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _newCatNameController,
                      decoration: InputDecoration(
                        hintText: 'ชื่อหมวดหมู่ เช่น กาแฟ',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _addCustomCategory,
                    child: const Text('เพิ่ม'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_customCategories.isEmpty)
                const Text('ยังไม่มีหมวดหมู่ที่เพิ่มเอง', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _customCategories.map((c) {
                    return InputChip(
                      label: Text('${c.emoji} ${c.name} (${c.type == TransactionType.income ? 'รับ' : 'จ่าย'})'),
                      onDeleted: () => _deleteCustomCategory(c.id),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Danger Zone
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('จัดการข้อมูลในเครื่อง', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'บันทึกไว้ในเครื่องทั้งหมด ${_transactions.length} รายการ',
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFE4E6),
                    foregroundColor: const Color(0xFFE11D48),
                  ),
                  onPressed: _clearAllData,
                  child: const Text('ล้างข้อมูลทั้งหมด', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGroupedList(
    List<TransactionItem> list, {
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (list.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            const Text('📝', style: TextStyle(fontSize: 38)),
            const SizedBox(height: 8),
            Text(emptyTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              emptySubtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ],
        ),
      );
    }

    final grouped = <String, List<TransactionItem>>{};
    for (final tx in list) {
      grouped.putIfAbsent(tx.date, () => []).add(tx);
    }

    return Column(
      children: grouped.entries.map((entry) {
        final dayNet = entry.value.fold<double>(
          0,
          (sum, tx) => sum + (tx.type == TransactionType.income ? tx.amount : -tx.amount),
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                color: const Color(0xFFF8FAFC),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatThaiDateHeading(entry.key),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      formatBaht(dayNet, showSign: true),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              ...entry.value.map((tx) {
                final cat = _findCategory(tx.type, tx.categoryId);
                final isIncome = tx.type == TransactionType.income;
                return InkWell(
                  onTap: () => _openTransactionSheet(editing: tx),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isIncome
                                ? const Color(0xFFD1FAE5)
                                : const Color(0xFFFFE4E6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(cat.emoji, style: const TextStyle(fontSize: 20)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cat.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14.5,
                                ),
                              ),
                              if (tx.note.isNotEmpty)
                                Text(
                                  tx.note,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          formatBaht(isIncome ? tx.amount : -tx.amount, showSign: true),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: isIncome
                                ? const Color(0xFF059669)
                                : const Color(0xFFE11D48),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String title;
  final String value;
  final Color dotColor;

  const _StatPill({
    required this.title,
    required this.value,
    required this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeFilterBar extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _TypeFilterBar({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const items = [
      ('all', 'ทั้งหมด'),
      ('expense', 'รายจ่าย'),
      ('income', 'รายรับ'),
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: items.map((entry) {
          final active = value == entry.$1;
          return GestureDetector(
            onTap: () => onChanged(entry.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: active ? const Color(0xFF0F766E) : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                entry.$2,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : const Color(0xFF64748B),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SheetResult {
  final TransactionItem? item;
  final bool deleted;
  const _SheetResult({this.item, this.deleted = false});
}

class _TransactionSheet extends StatefulWidget {
  final TransactionItem? editing;
  final List<CategoryItem> Function(TransactionType) categoriesFor;

  const _TransactionSheet({
    required this.editing,
    required this.categoriesFor,
  });

  @override
  State<_TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends State<_TransactionSheet> {
  late TransactionType _type;
  late String _categoryId;
  late DateTime _date;
  late TextEditingController _amountCtrl;
  late TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _type = e?.type ?? TransactionType.expense;
    _categoryId = e?.categoryId ?? widget.categoriesFor(_type).first.id;
    _date = e != null ? parseIsoDate(e.date) : DateTime.now();
    _amountCtrl = TextEditingController(
      text: e != null
          ? ((e.amount * 100).round() % 100 == 0
              ? e.amount.toStringAsFixed(0)
              : e.amount.toStringAsFixed(2))
          : '',
    );
    _noteCtrl = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    final amount = double.tryParse(_amountCtrl.text.trim().replaceAll(',', ''));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณากรอกจำนวนเงินให้ถูกต้อง')),
      );
      return;
    }

    final rounded = (amount * 100).round() / 100;
    final item = widget.editing != null
        ? widget.editing!.copyWith(
            type: _type,
            amount: rounded,
            categoryId: _categoryId,
            date: toIsoDate(_date),
            note: _noteCtrl.text.trim(),
          )
        : TransactionItem(
            id: 'tx_${DateTime.now().millisecondsSinceEpoch}',
            type: _type,
            amount: rounded,
            categoryId: _categoryId,
            date: toIsoDate(_date),
            note: _noteCtrl.text.trim(),
            createdAt: DateTime.now().millisecondsSinceEpoch,
          );

    Navigator.pop(context, _SheetResult(item: item));
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.categoriesFor(_type);
    if (!cats.any((c) => c.id == _categoryId)) {
      _categoryId = cats.first.id;
    }

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(18, 10, 18, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.editing != null ? 'แก้ไขรายการ' : 'เพิ่มรายการใหม่',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(value: TransactionType.expense, label: Text('รายจ่าย')),
                ButtonSegment(value: TransactionType.income, label: Text('รายรับ')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _categoryId = widget.categoriesFor(_type).first.id;
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountCtrl,
              autofocus: widget.editing == null,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                prefixText: '฿ ',
                prefixStyle: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                ),
                hintText: '0',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'หมวดหมู่',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cats.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.05,
              ),
              itemBuilder: (_, idx) {
                final c = cats[idx];
                final selected = c.id == _categoryId;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _categoryId = c.id),
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFCCFBF1)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF0F766E)
                            : const Color(0xFFE2E8F0),
                        width: selected ? 1.6 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(c.emoji, style: const TextStyle(fontSize: 22)),
                        const SizedBox(height: 3),
                        Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? const Color(0xFF0F766E)
                                : const Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(
                      '${_date.day} ${thaiMonthsShort[_date.month - 1]} ${_date.year + 543}',
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      hintText: 'โน้ต (เช่น ข้าวมันไก่)',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.editing != null) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE11D48),
                      side: const BorderSide(color: Color(0xFFFECDD3)),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.pop(
                      context,
                      const _SheetResult(deleted: true),
                    ),
                    child: const Text('ลบ'),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _save,
                    child: const Text(
                      'บันทึก',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
