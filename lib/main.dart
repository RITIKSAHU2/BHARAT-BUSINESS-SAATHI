import 'dart:convert';
import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart' show PdfPageFormat, PdfColor;
import 'package:printing/printing.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BharatBusinessSaathiApp());
}

class BusinessDatabase {
  BusinessDatabase._();
  static final instance = BusinessDatabase._();
  Database? _database;
  Database? _registry;
  String _activeBusinessId = 'default';

  String get activeBusinessId => _activeBusinessId;

  Future<void> open() async {
    if (_database != null) return;
    final root = await getDatabasesPath();
    _registry = await openDatabase(p.join(root, 'bbs_registry.db'), version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE managed_businesses (id TEXT PRIMARY KEY, name TEXT NOT NULL, business_type TEXT, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE registry_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      });
    // Keep the original database untouched as the first business so existing records remain safe.
    final legacy = await _openBusinessFile(p.join(root, 'bharat_business_saathi.db'));
    final existing = await _registry!.query('managed_businesses', where: 'id = ?', whereArgs: ['default']);
    if (existing.isEmpty) {
      final profile = await legacy.query('business_profile', where: 'id = 1', limit: 1);
      final name = profile.isNotEmpty ? (profile.first['name']?.toString() ?? 'My Business') : 'My Business';
      await _registry!.insert('managed_businesses', {'id':'default','name':name.isEmpty?'My Business':name,'business_type':profile.isNotEmpty?profile.first['type']?.toString():'','created_at':DateTime.now().toIso8601String()});
    }
    final setting = await _registry!.query('registry_settings', where: 'key = ?', whereArgs: ['active_business_id'], limit: 1);
    _activeBusinessId = setting.isEmpty ? 'default' : (setting.first['value']?.toString() ?? 'default');
    if (_activeBusinessId == 'default') {
      _database = legacy;
    } else {
      await legacy.close();
      final row = await _registry!.query('managed_businesses', where: 'id = ?', whereArgs: [_activeBusinessId], limit: 1);
      if (row.isEmpty) {
        _activeBusinessId = 'default';
        _database = await _openBusinessFile(p.join(root, 'bharat_business_saathi.db'));
      } else {
        _database = await _openBusinessFile(p.join(root, 'bbs_business_$_activeBusinessId.db'));
      }
    }
  }

  Future<Database> _openBusinessFile(String path) => openDatabase(path, version: 16,
    onCreate: (db, version) async {
        await db.execute('CREATE TABLE businesses (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, business_type TEXT, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE customers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, balance REAL NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount REAL NOT NULL, kind TEXT NOT NULL, phone TEXT, created_at TEXT NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE transaction_audit (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER NOT NULL, action TEXT NOT NULL, old_title TEXT, new_title TEXT, old_amount REAL, new_amount REAL, old_phone TEXT, new_phone TEXT, reason TEXT, changed_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, quantity INTEGER NOT NULL DEFAULT 0, price REAL NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE stock_movements (id INTEGER PRIMARY KEY AUTOINCREMENT, product_name TEXT NOT NULL, change_qty INTEGER NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE suppliers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE purchases (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, supplier TEXT, quantity INTEGER NOT NULL DEFAULT 0, amount REAL NOT NULL, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE expenses (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, category TEXT NOT NULL, amount REAL NOT NULL, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE employees (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, role TEXT, phone TEXT, monthly_salary REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE salary_records (id INTEGER PRIMARY KEY AUTOINCREMENT, employee_id INTEGER NOT NULL, employee_name TEXT NOT NULL, amount REAL NOT NULL, month TEXT NOT NULL, paid_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE attendance (id INTEGER PRIMARY KEY AUTOINCREMENT, employee_id INTEGER NOT NULL, employee_name TEXT NOT NULL, day TEXT NOT NULL, status TEXT NOT NULL)');
        await db.execute('CREATE TABLE business_profile (id INTEGER PRIMARY KEY CHECK (id = 1), name TEXT NOT NULL, type TEXT, phone TEXT, email TEXT, address TEXT, gstin TEXT)');
        await db.execute('CREATE TABLE invoices (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_no TEXT NOT NULL, customer TEXT NOT NULL, description TEXT NOT NULL, amount REAL NOT NULL, paid REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL, discount REAL NOT NULL DEFAULT 0, tax_rate REAL NOT NULL DEFAULT 0, tax_amount REAL NOT NULL DEFAULT 0, phone TEXT)');
        await db.execute('CREATE TABLE supplier_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier TEXT NOT NULL, amount REAL NOT NULL, note TEXT, paid_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE purchase_orders (id INTEGER PRIMARY KEY AUTOINCREMENT, order_no TEXT NOT NULL, supplier TEXT NOT NULL, item_name TEXT NOT NULL, quantity INTEGER NOT NULL, received_qty INTEGER NOT NULL DEFAULT 0, rate REAL NOT NULL, status TEXT NOT NULL, notes TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE competitor_observations (id INTEGER PRIMARY KEY AUTOINCREMENT, competitor TEXT NOT NULL, item_name TEXT NOT NULL, category TEXT, market_price REAL NOT NULL, note TEXT, observed_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE ledger_accounts (code TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL)');
        await db.execute('CREATE TABLE journal_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, entry_date TEXT NOT NULL, memo TEXT NOT NULL, reference TEXT, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE journal_lines (id INTEGER PRIMARY KEY AUTOINCREMENT, entry_id INTEGER NOT NULL, account_code TEXT NOT NULL, debit REAL NOT NULL DEFAULT 0, credit REAL NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE business_records (id INTEGER PRIMARY KEY AUTOINCREMENT, record_type TEXT NOT NULL, title TEXT NOT NULL, detail TEXT, extra TEXT, status TEXT NOT NULL, created_at TEXT NOT NULL)');
    },
    onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('CREATE TABLE businesses (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, business_type TEXT, created_at TEXT NOT NULL)');
        }
        if (oldVersion < 3) {
          await db.execute('CREATE TABLE IF NOT EXISTS suppliers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, created_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE IF NOT EXISTS purchases (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, supplier TEXT, quantity INTEGER NOT NULL DEFAULT 0, amount REAL NOT NULL, created_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE IF NOT EXISTS expenses (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, category TEXT NOT NULL, amount REAL NOT NULL, created_at TEXT NOT NULL)');
        }
        if (oldVersion < 4) {
          await db.execute('CREATE TABLE IF NOT EXISTS employees (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, role TEXT, phone TEXT, monthly_salary REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE IF NOT EXISTS salary_records (id INTEGER PRIMARY KEY AUTOINCREMENT, employee_id INTEGER NOT NULL, employee_name TEXT NOT NULL, amount REAL NOT NULL, month TEXT NOT NULL, paid_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE IF NOT EXISTS attendance (id INTEGER PRIMARY KEY AUTOINCREMENT, employee_id INTEGER NOT NULL, employee_name TEXT NOT NULL, day TEXT NOT NULL, status TEXT NOT NULL)');
        }
        if (oldVersion < 5) await db.execute('CREATE TABLE IF NOT EXISTS business_profile (id INTEGER PRIMARY KEY CHECK (id = 1), name TEXT NOT NULL, type TEXT, phone TEXT, email TEXT, address TEXT, gstin TEXT)');
        if (oldVersion < 6) await db.execute('CREATE TABLE IF NOT EXISTS invoices (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_no TEXT NOT NULL, customer TEXT NOT NULL, description TEXT NOT NULL, amount REAL NOT NULL, paid REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL)');
        if (oldVersion < 7) {
          await db.execute('ALTER TABLE invoices ADD COLUMN discount REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE invoices ADD COLUMN tax_rate REAL NOT NULL DEFAULT 0');
          await db.execute('ALTER TABLE invoices ADD COLUMN tax_amount REAL NOT NULL DEFAULT 0');
        }
        if (oldVersion < 8) await db.execute('CREATE TABLE IF NOT EXISTS supplier_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier TEXT NOT NULL, amount REAL NOT NULL, note TEXT, paid_at TEXT NOT NULL)');
        if (oldVersion < 9) await db.execute('CREATE TABLE IF NOT EXISTS stock_movements (id INTEGER PRIMARY KEY AUTOINCREMENT, product_name TEXT NOT NULL, change_qty INTEGER NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL)');
        if (oldVersion < 10) await db.execute('CREATE TABLE IF NOT EXISTS purchase_orders (id INTEGER PRIMARY KEY AUTOINCREMENT, order_no TEXT NOT NULL, supplier TEXT NOT NULL, item_name TEXT NOT NULL, quantity INTEGER NOT NULL, received_qty INTEGER NOT NULL DEFAULT 0, rate REAL NOT NULL, status TEXT NOT NULL, notes TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
        if (oldVersion < 11) await db.execute('ALTER TABLE transactions ADD COLUMN phone TEXT');
        if (oldVersion < 12) { await db.execute('ALTER TABLE transactions ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0'); await db.execute('CREATE TABLE IF NOT EXISTS transaction_audit (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER NOT NULL, action TEXT NOT NULL, old_title TEXT, new_title TEXT, old_amount REAL, new_amount REAL, old_phone TEXT, new_phone TEXT, reason TEXT, changed_at TEXT NOT NULL)'); }
        if (oldVersion < 13) await db.execute('ALTER TABLE invoices ADD COLUMN phone TEXT');
        if (oldVersion < 14) await db.execute('CREATE TABLE IF NOT EXISTS competitor_observations (id INTEGER PRIMARY KEY AUTOINCREMENT, competitor TEXT NOT NULL, item_name TEXT NOT NULL, category TEXT, market_price REAL NOT NULL, note TEXT, observed_at TEXT NOT NULL)');
        if (oldVersion < 15) {
          await db.execute('CREATE TABLE IF NOT EXISTS ledger_accounts (code TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL)');
          await db.execute('CREATE TABLE IF NOT EXISTS journal_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, entry_date TEXT NOT NULL, memo TEXT NOT NULL, reference TEXT, created_at TEXT NOT NULL)');
          await db.execute('CREATE TABLE IF NOT EXISTS journal_lines (id INTEGER PRIMARY KEY AUTOINCREMENT, entry_id INTEGER NOT NULL, account_code TEXT NOT NULL, debit REAL NOT NULL DEFAULT 0, credit REAL NOT NULL DEFAULT 0)');
        }
        if (oldVersion < 16) await db.execute('CREATE TABLE IF NOT EXISTS business_records (id INTEGER PRIMARY KEY AUTOINCREMENT, record_type TEXT NOT NULL, title TEXT NOT NULL, detail TEXT, extra TEXT, status TEXT NOT NULL, created_at TEXT NOT NULL)');
    });


  Future<void> ensureAccountingAccounts() async {
    final defaults = <Map<String,String>>[
      {'code':'1000','name':'Cash','type':'Asset'},
      {'code':'1010','name':'Bank','type':'Asset'},
      {'code':'1100','name':'Accounts Receivable','type':'Asset'},
      {'code':'1200','name':'Inventory','type':'Asset'},
      {'code':'2000','name':'Accounts Payable','type':'Liability'},
      {'code':'2100','name':'Tax Payable','type':'Liability'},
      {'code':'3000','name':'Owner Capital','type':'Equity'},
      {'code':'3100','name':'Owner Drawings','type':'Equity'},
      {'code':'4000','name':'Sales Revenue','type':'Income'},
      {'code':'4100','name':'Other Income','type':'Income'},
      {'code':'5000','name':'Purchases / Cost of Goods','type':'Expense'},
      {'code':'5100','name':'Rent Expense','type':'Expense'},
      {'code':'5200','name':'Salary Expense','type':'Expense'},
      {'code':'5300','name':'Other Expense','type':'Expense'},
    ];
    for (final a in defaults) {
      await _database!.insert('ledger_accounts',a,conflictAlgorithm:ConflictAlgorithm.ignore);
    }
  }

  Future<int> addJournalEntry({required String memo,required String debitCode,required String creditCode,required double amount,String reference=''}) async {
    if (memo.trim().isEmpty || amount <= 0 || debitCode == creditCode) throw ArgumentError('Enter a description, positive amount and two different accounts.');
    await ensureAccountingAccounts();
    return _database!.transaction((txn) async {
      final id=await txn.insert('journal_entries',{'entry_date':DateTime.now().toIso8601String(),'memo':memo.trim(),'reference':reference.trim(),'created_at':DateTime.now().toIso8601String()});
      await txn.insert('journal_lines',{'entry_id':id,'account_code':debitCode,'debit':amount,'credit':0.0});
      await txn.insert('journal_lines',{'entry_id':id,'account_code':creditCode,'debit':0.0,'credit':amount});
      return id;
    });
  }

  Future<List<Map<String,Object?>>> getJournalEntries() async => _database!.rawQuery('SELECT e.id,e.entry_date,e.memo,e.reference,COALESCE(SUM(l.debit),0) AS debit_total,COALESCE(SUM(l.credit),0) AS credit_total FROM journal_entries e LEFT JOIN journal_lines l ON l.entry_id=e.id GROUP BY e.id ORDER BY e.entry_date DESC,e.id DESC');
  Future<List<Map<String,Object?>>> getTrialBalance() async {
    await ensureAccountingAccounts();
    return _database!.rawQuery('SELECT a.code,a.name,a.type,COALESCE(SUM(l.debit),0) AS debit_total,COALESCE(SUM(l.credit),0) AS credit_total FROM ledger_accounts a LEFT JOIN journal_lines l ON l.account_code=a.code GROUP BY a.code,a.name,a.type ORDER BY a.code');
  }

  Future<List<Map<String,Object?>>> getBusinessRecords(String type) => _database!.query('business_records', where:'record_type = ?', whereArgs:[type], orderBy:'created_at DESC');
  Future<int> addBusinessRecord({required String type,required String title,String detail='',String extra='',required String status}) => _database!.insert('business_records',{'record_type':type,'title':title.trim(),'detail':detail.trim(),'extra':extra.trim(),'status':status,'created_at':DateTime.now().toIso8601String()});
  Future<int> updateBusinessRecordStatus(int id,String status) => _database!.update('business_records',{'status':status},where:'id = ?',whereArgs:[id]);
  Future<int> updateBusinessRecord(int id,{required String title,String detail='',String extra=''}) => _database!.update('business_records',{'title':title.trim(),'detail':detail.trim(),'extra':extra.trim()},where:'id = ?',whereArgs:[id]);
  Future<int> deleteBusinessRecord(int id) => _database!.delete('business_records',where:'id = ?',whereArgs:[id]);

  Future<List<Map<String, Object?>>> getManagedBusinesses() async =>
      _registry!.query('managed_businesses', orderBy: 'created_at ASC');

  Future<void> createManagedBusiness(String name, String type) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Business name is required.');
    final id = 'biz_${DateTime.now().microsecondsSinceEpoch}';
    await _registry!.insert('managed_businesses', {'id':id,'name':cleanName,'business_type':type.trim(),'created_at':DateTime.now().toIso8601String()});
    final root = await getDatabasesPath();
    final db = await _openBusinessFile(p.join(root, 'bbs_business_$id.db'));
    await db.insert('business_profile', {'id':1,'name':cleanName,'type':type.trim(),'phone':'','email':'','address':'','gstin':''}, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.close();
  }

  Future<void> switchManagedBusiness(String id) async {
    if (_registry == null) throw StateError('Business registry is not ready.');
    final rows = await _registry!.query('managed_businesses', where:'id = ?', whereArgs:[id], limit:1);
    if (rows.isEmpty) throw ArgumentError('Business not found.');
    if (_activeBusinessId == id && _database != null) return;
    await _database?.close();
    final root = await getDatabasesPath();
    _database = id == 'default'
      ? await _openBusinessFile(p.join(root, 'bharat_business_saathi.db'))
      : await _openBusinessFile(p.join(root, 'bbs_business_$id.db'));
    _activeBusinessId = id;
    await _registry!.insert('registry_settings', {'key':'active_business_id','value':id}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> addCustomer(String name, String phone) async {
    return _database!.insert('customers', {'name': name.trim(), 'phone': phone.trim(), 'balance': 0});
  }

  Future<List<Map<String, Object?>>> getCustomers() async {
    return _database!.query('customers', orderBy: 'name COLLATE NOCASE ASC');
  }

  Future<int> addTransaction(String title, double amount, String kind, {String phone = ''}) async => _database!.insert('transactions', {'title': title.trim(), 'amount': amount, 'kind': kind, 'phone': phone.trim(), 'created_at': DateTime.now().toIso8601String(), 'is_deleted': 0});
  Future<List<Map<String, Object?>>> getTransactions({String? kind}) async => kind == null ? _database!.query('transactions', where: 'is_deleted = 0', orderBy: 'created_at DESC') : _database!.query('transactions', where: 'kind = ? AND is_deleted = 0', whereArgs: [kind], orderBy: 'created_at DESC');
  Future<int> updateTransaction(int id, String title, double amount, String phone) async => _database!.transaction((txn) async { final rows = await txn.query('transactions', where: 'id = ? AND is_deleted = 0', whereArgs: [id], limit: 1); if (rows.isEmpty) return 0; final old = rows.first; await txn.insert('transaction_audit', {'transaction_id': id, 'action': 'EDIT', 'old_title': old['title'], 'new_title': title.trim(), 'old_amount': old['amount'], 'new_amount': amount, 'old_phone': old['phone'], 'new_phone': phone.trim(), 'reason': 'Record edited', 'changed_at': DateTime.now().toIso8601String()}); return txn.update('transactions', {'title': title.trim(), 'amount': amount, 'phone': phone.trim()}, where: 'id = ?', whereArgs: [id]); });
  Future<int> softDeleteTransaction(int id, String reason) async => _database!.transaction((txn) async { final rows = await txn.query('transactions', where: 'id = ? AND is_deleted = 0', whereArgs: [id], limit: 1); if (rows.isEmpty) return 0; final old = rows.first; await txn.insert('transaction_audit', {'transaction_id': id, 'action': 'DELETE', 'old_title': old['title'], 'old_amount': old['amount'], 'old_phone': old['phone'], 'reason': reason.trim(), 'changed_at': DateTime.now().toIso8601String()}); return txn.update('transactions', {'is_deleted': 1}, where: 'id = ?', whereArgs: [id]); });
  Future<List<Map<String, Object?>>> getTransactionAudit(int id) => _database!.query('transaction_audit', where: 'transaction_id = ?', whereArgs: [id], orderBy: 'changed_at DESC');

  Future<List<Map<String, Object?>>> getProducts() => _database!.query('products', orderBy: 'name COLLATE NOCASE ASC');
  Future<int> addProduct(String name, int quantity, double price) async {
    return _database!.transaction((txn) async {
      final id = await txn.insert('products', {'name': name.trim(), 'quantity': quantity, 'price': price});
      if (quantity != 0) await txn.insert('stock_movements', {'product_name': name.trim(), 'change_qty': quantity, 'reason': 'Opening stock', 'created_at': DateTime.now().toIso8601String()});
      return id;
    });
  }
  Future<int> updateProduct(int id, String name, int quantity, double price) async {
    return _database!.transaction((txn) async {
      final rows = await txn.query('products', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final oldQty = (rows.first['quantity'] as num?)?.toInt() ?? 0;
      final count = await txn.update('products', {'name': name.trim(), 'quantity': quantity, 'price': price}, where: 'id = ?', whereArgs: [id]);
      if (quantity != oldQty) await txn.insert('stock_movements', {'product_name': name.trim(), 'change_qty': quantity - oldQty, 'reason': 'Manual stock adjustment', 'created_at': DateTime.now().toIso8601String()});
      return count;
    });
  }
  Future<List<Map<String, Object?>>> getStockMovements() => _database!.query('stock_movements', orderBy: 'created_at DESC');
  Future<int> deleteProduct(int id) => _database!.delete('products', where: 'id = ?', whereArgs: [id]);

  Future<List<Map<String, Object?>>> getSuppliers() => _database!.query('suppliers', orderBy: 'name COLLATE NOCASE ASC');
  Future<int> addSupplier(String name, String phone) => _database!.insert('suppliers', {'name': name.trim(), 'phone': phone.trim(), 'created_at': DateTime.now().toIso8601String()});

  Future<List<Map<String, Object?>>> getPurchases() => _database!.query('purchases', orderBy: 'created_at DESC');
  Future<int> addPurchase(String title, String supplier, int quantity, double amount) async {
    return _database!.transaction((txn) async {
      final id = await txn.insert('purchases', {'title': title.trim(), 'supplier': supplier.trim(), 'quantity': quantity, 'amount': amount, 'created_at': DateTime.now().toIso8601String()});
      if (title.trim().isNotEmpty && quantity > 0) {
        final found = await txn.query('products', where: 'name = ?', whereArgs: [title.trim()], limit: 1);
        if (found.isNotEmpty) {
          final current = (found.first['quantity'] as num?)?.toInt() ?? 0;
          await txn.update('products', {'quantity': current + quantity}, where: 'id = ?', whereArgs: [found.first['id']]);
          await txn.insert('stock_movements', {'product_name': title.trim(), 'change_qty': quantity, 'reason': 'Purchase received', 'created_at': DateTime.now().toIso8601String()});
        }
      }
      return id;
    });
  }

  Future<List<Map<String, Object?>>> getPurchaseOrders() => _database!.query('purchase_orders', orderBy: 'created_at DESC');
  Future<int> addPurchaseOrder(String orderNo, String supplier, String itemName, int quantity, double rate, String notes) async {
    final now = DateTime.now().toIso8601String();
    return _database!.insert('purchase_orders', {'order_no': orderNo.trim(), 'supplier': supplier.trim(), 'item_name': itemName.trim(), 'quantity': quantity, 'received_qty': 0, 'rate': rate, 'status': 'Pending', 'notes': notes.trim(), 'created_at': now, 'updated_at': now});
  }
  Future<void> updatePurchaseOrderProgress(int id, String status, int receivedQty) async {
    await _database!.transaction((txn) async {
      final rows = await txn.query('purchase_orders', where: 'id = ?', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return;
      final order = rows.first;
      final totalQty = (order['quantity'] as num).toInt();
      final oldReceived = (order['received_qty'] as num).toInt();
      if (receivedQty < 0 || receivedQty > totalQty) throw ArgumentError('Received quantity must be between 0 and ordered quantity.');
      if (status == 'Received' && receivedQty != totalQty) throw ArgumentError('Received status requires the full quantity.');
      if (status == 'Partially Received' && (receivedQty <= 0 || receivedQty >= totalQty)) throw ArgumentError('Partial receipt must be between zero and full quantity.');
      if ((status == 'Pending' || status == 'Ordered') && receivedQty != oldReceived) throw ArgumentError('Keep received quantity unchanged for this status.');
      final delta = receivedQty - oldReceived;
      final item = (order['item_name'] as String).trim();
      if (delta != 0 && item.isNotEmpty) {
        final found = await txn.query('products', where: 'name = ?', whereArgs: [item], limit: 1);
        if (found.isNotEmpty) {
          final current = (found.first['quantity'] as num).toInt();
          await txn.update('products', {'quantity': current + delta}, where: 'id = ?', whereArgs: [found.first['id']]);
          await txn.insert('stock_movements', {'product_name': item, 'change_qty': delta, 'reason': 'Purchase order ${order['order_no']} receipt update', 'created_at': DateTime.now().toIso8601String()});
        }
      }
      await txn.update('purchase_orders', {'status': status, 'received_qty': receivedQty, 'updated_at': DateTime.now().toIso8601String()}, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<Map<String, Object?>>> getExpenses() => _database!.query('expenses', orderBy: 'created_at DESC');
  Future<int> addExpense(String title, String category, double amount) => _database!.insert('expenses', {'title': title.trim(), 'category': category.trim(), 'amount': amount, 'created_at': DateTime.now().toIso8601String()});

  Future<Map<String, Object?>?> getBusinessProfile() async {
    final rows = await _database!.query('business_profile', where: 'id = 1', limit: 1);
    return rows.isEmpty ? null : rows.first;
  }
  Future<void> saveBusinessProfile({required String name, required String type, required String phone, required String email, required String address, required String gstin}) async {
    await _database!.insert('business_profile', {'id': 1, 'name': name.trim(), 'type': type.trim(), 'phone': phone.trim(), 'email': email.trim(), 'address': address.trim(), 'gstin': gstin.trim()}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  Future<int> addInvoice(String invoiceNo, String customer, String description, double amount, double paid, {String phone = '', double discount = 0, double taxRate = 0, double taxAmount = 0}) async {
    final id = await _database!.insert('invoices', {'invoice_no': invoiceNo.trim(), 'customer': customer.trim(), 'description': description.trim(), 'amount': amount, 'paid': paid, 'phone': phone.trim(), 'discount': discount, 'tax_rate': taxRate, 'tax_amount': taxAmount, 'created_at': DateTime.now().toIso8601String()});
    await _syncCustomerBalance(customer.trim());
    return id;
  }
  Future<void> _syncCustomerBalance(String customer) async {
    await _database!.rawUpdate('UPDATE customers SET balance = (SELECT COALESCE(SUM(amount - paid), 0) FROM invoices WHERE customer = ?) WHERE name = ?', [customer, customer]);
  }
  Future<List<Map<String, Object?>>> getInvoices({String? customer}) async {
    if (customer == null || customer.isEmpty) return _database!.query('invoices', orderBy: 'created_at DESC');
    return _database!.query('invoices', where: 'customer = ?', whereArgs: [customer], orderBy: 'created_at DESC');
  }
  Future<int> updateInvoicePaid(int id, double paid) async {
    final rows = await _database!.query('invoices', columns: ['customer'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return 0;
    final count = await _database!.update('invoices', {'paid': paid}, where: 'id = ?', whereArgs: [id]);
    await _syncCustomerBalance(rows.first['customer'] as String);
    return count;
  }
  Future<List<Map<String, Object?>>> getSupplierPayments(String supplier) => _database!.query('supplier_payments', where: 'supplier = ?', whereArgs: [supplier], orderBy: 'paid_at DESC');
  Future<int> addSupplierPayment(String supplier, double amount, String note) => _database!.insert('supplier_payments', {'supplier': supplier.trim(), 'amount': amount, 'note': note.trim(), 'paid_at': DateTime.now().toIso8601String()});
  Future<List<Map<String, Object?>>> getAllSupplierPayments() => _database!.query('supplier_payments', orderBy: 'paid_at DESC');
  Future<List<Map<String, Object?>>> getBusinessActivity() => _database!.rawQuery("""
    SELECT 'Payment' AS kind, title AS title, amount AS amount, created_at AS activity_at FROM transactions WHERE is_deleted = 0
    UNION ALL SELECT 'Invoice', invoice_no || ' • ' || customer, amount, created_at FROM invoices
    UNION ALL SELECT 'Purchase', title || ' • ' || COALESCE(supplier,''), amount, created_at FROM purchases
    UNION ALL SELECT 'Expense', title || ' • ' || category, amount, created_at FROM expenses
    UNION ALL SELECT 'Supplier payment', supplier, amount, paid_at FROM supplier_payments
    UNION ALL SELECT 'Salary', employee_name || ' • ' || month, amount, paid_at FROM salary_records
    UNION ALL SELECT 'Purchase order', order_no || ' • ' || item_name, quantity * rate, created_at FROM purchase_orders
    UNION ALL SELECT 'Stock movement', product_name || ' • ' || reason, change_qty, created_at FROM stock_movements
    ORDER BY activity_at DESC LIMIT 100
  """);

  Future<int> addCompetitorObservation(String competitor, String itemName, String category, double marketPrice, String note) => _database!.insert('competitor_observations', {'competitor': competitor.trim(), 'item_name': itemName.trim(), 'category': category.trim(), 'market_price': marketPrice, 'note': note.trim(), 'observed_at': DateTime.now().toIso8601String()});
  Future<List<Map<String, Object?>>> getCompetitorObservations() => _database!.query('competitor_observations', orderBy: 'observed_at DESC');
  Future<int> deleteCompetitorObservation(int id) => _database!.delete('competitor_observations', where: 'id = ?', whereArgs: [id]);

  Future<List<Map<String, Object?>>> getEmployees() => _database!.query('employees', orderBy: 'name COLLATE NOCASE ASC');
  Future<int> addEmployee(String name, String role, String phone, double salary) => _database!.insert('employees', {'name': name.trim(), 'role': role.trim(), 'phone': phone.trim(), 'monthly_salary': salary, 'created_at': DateTime.now().toIso8601String()});
  Future<int> recordSalary(int id, String name, double amount, String month) => _database!.insert('salary_records', {'employee_id': id, 'employee_name': name, 'amount': amount, 'month': month, 'paid_at': DateTime.now().toIso8601String()});
  Future<List<Map<String, Object?>>> getSalaryRecords() => _database!.query('salary_records', orderBy: 'paid_at DESC');
  Future<int> markAttendance(int id, String name, String day, String status) async {
    await _database!.delete('attendance', where: 'employee_id = ? AND day = ?', whereArgs: [id, day]);
    return _database!.insert('attendance', {'employee_id': id, 'employee_name': name, 'day': day, 'status': status});
  }
  Future<int> updateEmployee(int id, String name, String role, String phone, double salary) => _database!.update('employees', {'name': name.trim(), 'role': role.trim(), 'phone': phone.trim(), 'monthly_salary': salary}, where: 'id = ?', whereArgs: [id]);
  Future<int> deleteEmployee(int id) => _database!.delete('employees', where: 'id = ?', whereArgs: [id]);
  Future<List<Map<String, Object?>>> getAttendance() => _database!.query('attendance', orderBy: 'day DESC');
  static const List<String> backupTables = ['businesses','customers','transactions','transaction_audit','products','stock_movements','suppliers','purchases','expenses','employees','salary_records','attendance','business_profile','invoices','supplier_payments','purchase_orders','competitor_observations','ledger_accounts','journal_entries','journal_lines','business_records'];
  Future<String> exportBackupJson() async {
    final data = <String, dynamic>{'app':'Bharat Business Saathi','format_version':1,'created_at':DateTime.now().toIso8601String(),'tables':<String,dynamic>{}};
    final tables = data['tables'] as Map<String,dynamic>;
    for (final table in backupTables) {
      tables[table] = await _database!.query(table);
    }
    return const JsonEncoder.withIndent('  ').convert(data);
  }
  Future<int> importBackupJson(String raw) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['app'] != 'Bharat Business Saathi' || decoded['tables'] is! Map) {
      throw const FormatException('Invalid Bharat Business Saathi backup.');
    }
    final tables = decoded['tables'] as Map;
    for (final entry in tables.entries) {
      if (!backupTables.contains(entry.key) || entry.value is! List) throw const FormatException('Backup structure is not valid.');
      for (final row in entry.value) { if (row is! Map) throw const FormatException('Backup row is not valid.'); }
    }
    await _database!.transaction((txn) async {
      for (final table in backupTables.reversed) { await txn.delete(table); }
      for (final table in backupTables) {
        final rows = tables[table];
        if (rows is List) {
          for (final row in rows) {
            await txn.insert(table, Map<String,Object?>.from(row as Map), conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      }
    });
    return tables.values.whereType<List>().fold<int>(0,(sum,rows)=>sum+rows.length);
  }

}



class StockValuationScreen extends StatelessWidget {
  final bool hindi;
  const StockValuationScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'स्टॉक वैल्यूएशन' : 'Stock Valuation')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: BusinessDatabase.instance.getProducts(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(hindi ? 'स्टॉक डेटा लोड नहीं हुआ।' : 'Could not load stock data.'));
        final rows = snap.data!;
        final total = rows.fold<double>(0, (sum, r) => sum + (((r['quantity'] as num?)?.toDouble() ?? 0) * ((r['price'] as num?)?.toDouble() ?? 0)));
        final units = rows.fold<int>(0, (sum, r) => sum + ((r['quantity'] as num?)?.toInt() ?? 0));
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: ListTile(leading: const Icon(Icons.inventory_2_outlined, color: Color(0xFF1769C2)), title: Text(hindi ? 'कुल अनुमानित स्टॉक वैल्यू' : 'Estimated stock value'), subtitle: Text(hindi ? 'मौजूदा मात्रा × सेव की गई प्रति यूनिट कीमत' : 'Current quantity × saved unit price'), trailing: Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900)))),
          const SizedBox(height: 8),
          Row(children: [Expanded(child: Card(child: ListTile(title: Text('${rows.length}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)), subtitle: Text(hindi ? 'प्रोडक्ट' : 'Products')))), Expanded(child: Card(child: ListTile(title: Text('$units', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)), subtitle: Text(hindi ? 'कुल यूनिट' : 'Total units'))))]),
          const SizedBox(height: 8),
          ...rows.map((r) { final q=(r['quantity'] as num?)?.toInt() ?? 0; final p=(r['price'] as num?)?.toDouble() ?? 0; return Card(child: ListTile(title: Text(r['name']?.toString() ?? ''), subtitle: Text('${hindi ? 'मात्रा' : 'Qty'}: $q  •  ${hindi ? 'कीमत' : 'Price'}: ₹${p.toStringAsFixed(2)}'), trailing: Text('₹${(q*p).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)))); }),
          if (rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(hindi ? 'अभी कोई प्रोडक्ट दर्ज नहीं है।' : 'No products added yet.'))),
          Padding(padding: const EdgeInsets.all(8), child: Text(hindi ? 'नोट: यह अनुमान सेव की गई कीमत पर आधारित है; वास्तविक बाजार मूल्य या लाभ नहीं।' : 'Note: This estimate uses saved unit prices; it is not market value or profit.', style: const TextStyle(fontSize: 11, color: Colors.grey))),
        ]);
      },
    ),
  );
}

class SalesTrendScreen extends StatelessWidget {
  final bool hindi;
  const SalesTrendScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? '7 दिन की बिक्री ट्रेंड' : '7-Day Sales Trend')),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: BusinessDatabase.instance.getInvoices(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(hindi ? 'बिक्री डेटा लोड नहीं हुआ।' : 'Could not load sales data.'));
        final now=DateTime.now(); final start=DateTime(now.year,now.month,now.day).subtract(const Duration(days:6));
        final days=List<DateTime>.generate(7,(i)=>start.add(Duration(days:i)));
        final values=days.map((d) { final total=snap.data!.where((r) { final dt=DateTime.tryParse(r['created_at']?.toString() ?? ''); return dt!=null && dt.year==d.year && dt.month==d.month && dt.day==d.day; }).fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble() ?? 0)); return MapEntry(d,total); }).toList();
        final maxValue=values.fold<double>(0,(v,e)=>e.value>v?e.value:v);
        final total=values.fold<double>(0,(v,e)=>v+e.value);
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: ListTile(title: Text(hindi ? 'पिछले 7 दिनों के इनवॉइस' : 'Invoices in the last 7 days'), subtitle: Text(hindi ? 'दर्ज इनवॉइस राशि का कुल' : 'Total recorded invoice amount'), trailing: Text('₹${total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w900)))),
          const SizedBox(height: 10),
          ...values.map((e) { final ratio=maxValue<=0?0.0:e.value/maxValue; return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${e.key.day.toString().padLeft(2,'0')}/${e.key.month.toString().padLeft(2,'0')}/${e.key.year}')), Text('₹${e.value.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold))]),
            const SizedBox(height: 8), LinearProgressIndicator(value: ratio, minHeight: 8),
          ]))); }),
          Padding(padding: const EdgeInsets.all(8), child: Text(hindi ? 'नोट: यह इनवॉइस की दर्ज राशि है, जरूरी नहीं कि पूरी रकम प्राप्त हो चुकी हो।' : 'Note: These are billed invoice amounts, not necessarily payments received.', style: const TextStyle(fontSize: 11,color: Colors.grey))),
        ]);
      },
    ),
  );
}

class BusinessDataCheckScreen extends StatelessWidget {
  final bool hindi;
  const BusinessDataCheckScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'बिजनेस डेटा चेक' : 'Business Data Check')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getCustomers(),BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getSuppliers(),BusinessDatabase.instance.getInvoices()]),
      builder: (context,snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ।':'Could not load records.'));
        final customers=snap.data![0] as List<Map<String,Object?>>; final products=snap.data![1] as List<Map<String,Object?>>; final suppliers=snap.data![2] as List<Map<String,Object?>>; final invoices=snap.data![3] as List<Map<String,Object?>>;
        final noCustomerPhone=customers.where((r)=>(r['phone']?.toString().trim()??'').isEmpty).length;
        final noSupplierPhone=suppliers.where((r)=>(r['phone']?.toString().trim()??'').isEmpty).length;
        final zeroPrice=products.where((r)=>((r['price'] as num?)?.toDouble()??0)<=0).length;
        final noInvoiceCustomer=invoices.where((r)=>(r['customer']?.toString().trim()??'').isEmpty).length;
        Widget item(String title,int count,String desc,IconData icon)=>Card(child:ListTile(leading:Icon(icon,color:count>0?const Color(0xFFD18A18):const Color(0xFF16865A)),title:Text(title),subtitle:Text(desc),trailing:Text('$count',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900))));
        return ListView(padding:const EdgeInsets.all(16),children:[
          Text(hindi?'रिकॉर्ड की गुणवत्ता बेहतर रखें':'Keep your business records complete',style:const TextStyle(fontSize:16,fontWeight:FontWeight.bold)),
          const SizedBox(height:10),
          item(hindi?'ग्राहक मोबाइल नंबर खाली':'Customers missing phone',noCustomerPhone,hindi?'मोबाइल नंबर जोड़ने से संपर्क आसान होगा':'Add phone numbers where available',Icons.people_outline),
          item(hindi?'सप्लायर मोबाइल नंबर खाली':'Suppliers missing phone',noSupplierPhone,hindi?'सप्लायर संपर्क जानकारी पूरी करें':'Complete supplier contact details',Icons.local_shipping_outlined),
          item(hindi?'प्रोडक्ट कीमत शून्य या खाली':'Products with zero price',zeroPrice,hindi?'सही यूनिट कीमत सेव करें':'Enter the correct unit price',Icons.inventory_2_outlined),
          item(hindi?'इनवॉइस में ग्राहक नाम खाली':'Invoices missing customer',noInvoiceCustomer,hindi?'इनवॉइस में ग्राहक का नाम जाँचें':'Review customer names on invoices',Icons.receipt_long_outlined),
          Padding(padding:const EdgeInsets.all(8),child:Text(hindi?'यह केवल खाली या शून्य फ़ील्ड दिखाता है; रिकॉर्ड अपने आप नहीं बदलता।':'This only flags blank or zero fields; it does not modify any records.',style:const TextStyle(fontSize:11,color:Colors.grey))),
        ]);
      },
    ),
  );
}

class BusinessBackupScreen extends StatefulWidget {
  final bool hindi;
  const BusinessBackupScreen({super.key,required this.hindi});
  @override State<BusinessBackupScreen> createState()=>_BusinessBackupScreenState();
}
class _BusinessBackupScreenState extends State<BusinessBackupScreen> {
  final controller=TextEditingController();
  bool busy=false;
  @override void dispose(){controller.dispose();super.dispose();}
  Future<void> _create() async {
    setState(()=>busy=true);
    try { final data=await BusinessDatabase.instance.exportBackupJson(); controller.text=data; await Clipboard.setData(ClipboardData(text:data)); if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'बैकअप तैयार है और कॉपी हो गया। इसे सुरक्षित नोट्स में सेव करें।':'Backup created and copied. Save it in a secure note.'))); }
    catch(e){if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Backup error: $e')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _restore() async {
    if(controller.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'पहले बैकअप JSON पेस्ट करें।':'Paste backup JSON first.')));return;}
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(widget.hindi?'डेटा रीस्टोर करें?':'Restore data?'),content:Text(widget.hindi?'यह इस फोन के मौजूदा लोकल बिजनेस डेटा को बैकअप से बदल देगा। पहले मौजूदा डेटा का बैकअप लें।':'This replaces the current local business data on this phone with the backup. Back up current data first.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(widget.hindi?'रीस्टोर करें':'Restore'))]));
    if(ok!=true)return;
    setState(()=>busy=true);
    try{final count=await BusinessDatabase.instance.importBackupJson(controller.text);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'रीस्टोर पूरा: $count रिकॉर्ड':'Restore complete: $count records')));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Restore failed: $e')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.hindi?'बैकअप और रीस्टोर':'Backup & Restore')),body:ListView(padding:const EdgeInsets.all(16),children:[
    Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.cloud_upload_outlined,size:38,color:Color(0xFF2563A6)),const SizedBox(height:10),Text(widget.hindi?'लोकल डेटा का बैकअप बनाएं':'Create a local data backup',style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:6),Text(widget.hindi?'ग्राहक, इनवॉइस, पेमेंट, स्टॉक, खरीद, खर्च और अन्य रिकॉर्ड JSON में कॉपी होंगे।':'Customers, invoices, payments, stock, purchases, expenses and other records are copied as JSON.'),const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:_create,icon:const Icon(Icons.copy),label:Text(widget.hindi?'बैकअप बनाएं और कॉपी करें':'Create & Copy Backup'))] ))),
    const SizedBox(height:12),Text(widget.hindi?'रीस्टोर के लिए बैकअप JSON यहां पेस्ट करें':'Paste backup JSON here to restore',style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:8),TextField(controller:controller,minLines:5,maxLines:10,decoration:InputDecoration(border:const OutlineInputBorder(),hintText:widget.hindi?'कॉपी किया हुआ बैकअप यहां पेस्ट करें':'Paste copied backup here')),const SizedBox(height:10),OutlinedButton.icon(onPressed:busy?null:()async{final data=await Clipboard.getData('text/plain');if(data?.text!=null)setState(()=>controller.text=data!.text!);},icon:const Icon(Icons.content_paste),label:Text(widget.hindi?'क्लिपबोर्ड से पेस्ट करें':'Paste from clipboard')),const SizedBox(height:8),FilledButton.icon(onPressed:busy?null:_restore,icon:const Icon(Icons.restore),label:Text(widget.hindi?'डेटा रीस्टोर करें':'Restore Data')),if(busy)const Padding(padding:EdgeInsets.all(16),child:Center(child:CircularProgressIndicator())),const SizedBox(height:12),Text(widget.hindi?'महत्वपूर्ण: बैकअप को सुरक्षित जगह सेव करें। रीस्टोर करने पर मौजूदा लोकल डेटा बदल जाएगा।':'Important: Keep the backup somewhere safe. Restoring replaces current local data.',style:const TextStyle(color:Colors.deepOrange,fontSize:12))
  ]));
}


class CustomerLedgerScreen extends StatelessWidget {
  final bool hindi;
  const CustomerLedgerScreen({super.key, required this.hindi});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(hindi ? 'ग्राहक लेजर' : 'Customer Ledger')),
      body: FutureBuilder<List<dynamic>>(
        future: Future.wait([
          BusinessDatabase.instance.getCustomers(),
          BusinessDatabase.instance.getInvoices(),
        ]),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return Center(child: Text('Error: ${snapshot.error}'));
          final customers = snapshot.data![0] as List<Map<String, Object?>>;
          final invoices = snapshot.data![1] as List<Map<String, Object?>>;
          if (customers.isEmpty) {
            return Center(child: Text(hindi ? 'अभी कोई ग्राहक नहीं है।' : 'No customers yet.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: customers.length,
            itemBuilder: (context, index) {
              final customer = customers[index];
              final name = (customer['name'] ?? '').toString();
              final rows = invoices.where((row) => (row['customer'] ?? '').toString() == name).toList();
              final billed = rows.fold<double>(0, (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0));
              final paid = rows.fold<double>(0, (sum, row) => sum + ((row['paid'] as num?)?.toDouble() ?? 0));
              final due = billed - paid;
              return Card(
                child: ExpansionTile(
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${hindi ? 'बिल' : 'Bills'}: ${rows.length} • ${hindi ? 'बकाया' : 'Due'}: ₹${due.toStringAsFixed(2)}'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${hindi ? 'कुल बिल' : 'Billed'}: ₹${billed.toStringAsFixed(2)}'),
                          Text('${hindi ? 'प्राप्त' : 'Received'}: ₹${paid.toStringAsFixed(2)}'),
                          Text('${hindi ? 'बाकी' : 'Outstanding'}: ₹${due.toStringAsFixed(2)}'),
                          const Divider(),
                          ...rows.map((row) => ListTile(
                            dense: true,
                            title: Text('${row['invoice_no']} • ${row['description']}'),
                            subtitle: Text('${row['created_at']}'),
                            trailing: Text('₹${((row['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}'),
                          )),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class SupplierLedgerScreen extends StatelessWidget {
  final bool hindi;
  const SupplierLedgerScreen({super.key, required this.hindi});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(hindi ? 'सप्लायर लेजर' : 'Supplier Ledger')),
      body: FutureBuilder<List<dynamic>>(
        future: Future.wait([
          BusinessDatabase.instance.getSuppliers(),
          BusinessDatabase.instance.getPurchases(),
        ]),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return Center(child: Text('Error: ${snapshot.error}'));
          final suppliers = snapshot.data![0] as List<Map<String, Object?>>;
          final purchases = snapshot.data![1] as List<Map<String, Object?>>;
          if (suppliers.isEmpty) {
            return Center(child: Text(hindi ? 'अभी कोई सप्लायर नहीं है।' : 'No suppliers yet.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: suppliers.length,
            itemBuilder: (context, index) {
              final supplier = suppliers[index];
              final name = (supplier['name'] ?? '').toString();
              final rows = purchases.where((row) => (row['supplier'] ?? '').toString() == name).toList();
              final total = rows.fold<double>(0, (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0));
              return Card(
                child: ExpansionTile(
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${hindi ? 'खरीद रिकॉर्ड' : 'Purchase records'}: ${rows.length} • ${hindi ? 'कुल खरीद' : 'Purchases'}: ₹${total.toStringAsFixed(2)}'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${hindi ? 'कुल दर्ज खरीद' : 'Total recorded purchases'}: ₹${total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          const Divider(),
                          ...rows.map((row) => ListTile(
                            dense: true,
                            title: Text((row['title'] ?? '').toString()),
                            subtitle: Text('${row['created_at']} • Qty: ${row['quantity']}'),
                            trailing: Text('₹${((row['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}'),
                          )),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}


class CloudSyncScreen extends StatefulWidget {
  final bool hindi;
  const CloudSyncScreen({super.key, required this.hindi});
  @override State<CloudSyncScreen> createState() => _CloudSyncScreenState();
}
class _CloudSyncScreenState extends State<CloudSyncScreen> {
  late final TextEditingController cloudId;
  bool busy = false;
  String status = '';
  @override void initState() { super.initState(); cloudId = TextEditingController(text: BusinessDatabase.instance.activeBusinessId); }
  @override void dispose() { cloudId.dispose(); super.dispose(); }
  CollectionReference<Map<String,dynamic>> _rows(String uid,String id,String table) => FirebaseFirestore.instance.collection('users').doc(uid).collection('businesses').doc(id).collection('tables').doc(table).collection('rows');
  Future<bool> _confirm(String title,String body) async => await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(title),content:Text(body),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(widget.hindi?'आगे बढ़ें':'Continue'))])) ?? false;
  Future<void> _upload() async {
    final user=FirebaseAuth.instance.currentUser; final id=cloudId.text.trim();
    if(user==null||id.isEmpty)return;
    if(!await _confirm(widget.hindi?'क्लाउड पर अपलोड करें?':'Upload to cloud?',widget.hindi?'यह इस Cloud ID के पुराने क्लाउड रिकॉर्ड को इस बिजनेस के लोकल रिकॉर्ड से बदल देगा।':'This replaces cloud records for this Cloud ID with local records.'))return;
    setState(()=>busy=true); setState(()=>status=widget.hindi?'अपलोड हो रहा है…':'Uploading…');
    try {
      final decoded=jsonDecode(await BusinessDatabase.instance.exportBackupJson()) as Map<String,dynamic>;
      final tables=decoded['tables'] as Map<String,dynamic>;
      for(final table in BusinessDatabase.backupTables){
        final ref=_rows(user.uid,id,table); final existing=await ref.get();
        final rows=(tables[table] as List).cast<Map>();
        final keep=rows.map((r)=>r['id'].toString()).toSet();
        final actions=<void Function(WriteBatch)>[];
        for(final doc in existing.docs){if(!keep.contains(doc.id))actions.add((b)=>b.delete(doc.reference));}
        for(final row in rows){final data=Map<String,dynamic>.from(row);final rid=data['id']?.toString();if(rid==null||rid.isEmpty)throw StateError('Record ID missing');actions.add((b)=>b.set(ref.doc(rid),data));}
        for(var start=0;start<actions.length;start+=400){final batch=FirebaseFirestore.instance.batch();for(final action in actions.skip(start).take(400)){action(batch);}await batch.commit();}
      }
      await FirebaseFirestore.instance.collection('users').doc(user.uid).collection('businesses').doc(id).set({'cloud_id':id,'app':'Bharat Business Saathi','format_version':1,'updated_at':FieldValue.serverTimestamp()});
      if(mounted)setState(()=>status=widget.hindi?'क्लाउड बैकअप सफल।':'Cloud backup completed.');
    }catch(e){if(mounted)setState(()=>status='Error: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _restore() async {
    final user=FirebaseAuth.instance.currentUser; final id=cloudId.text.trim();
    if(user==null||id.isEmpty)return;
    if(!await _confirm(widget.hindi?'क्लाउड से रीस्टोर करें?':'Restore from cloud?',widget.hindi?'यह चालू लोकल बिजनेस के सभी रिकॉर्ड को क्लाउड डेटा से बदल देगा। पहले लोकल बैकअप रखें।':'This replaces all records in the active local business. Create a local backup first.'))return;
    setState(()=>busy=true);setState(()=>status=widget.hindi?'डाउनलोड हो रहा है…':'Downloading…');
    try{
      final meta=await FirebaseFirestore.instance.collection('users').doc(user.uid).collection('businesses').doc(id).get();
      if(!meta.exists)throw StateError(widget.hindi?'इस Cloud ID का बैकअप नहीं मिला।':'No backup found for this Cloud ID.');
      final tables=<String,dynamic>{};
      for(final table in BusinessDatabase.backupTables){final snap=await _rows(user.uid,id,table).get();tables[table]=snap.docs.map((d)=>d.data()).toList();}
      final raw=jsonEncode({'app':'Bharat Business Saathi','format_version':1,'created_at':DateTime.now().toIso8601String(),'tables':tables});
      final count=await BusinessDatabase.instance.importBackupJson(raw);
      if(mounted)setState(()=>status=widget.hindi?'रीस्टोर पूरा: $count रिकॉर्ड।':'Restore complete: $count records.');
    }catch(e){if(mounted)setState(()=>status='Error: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.hindi?'क्लाउड सिंक':'Cloud Sync')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Icon(Icons.cloud_sync_outlined,size:38,color:Color(0xFF1769C2)),const SizedBox(height:8),
        Text(widget.hindi?'अपने बिजनेस डेटा का क्लाउड बैकअप रखें।':'Keep a cloud backup of your business data.',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
        const SizedBox(height:6),Text(widget.hindi?'डेटा आपके लॉगिन Firebase खाते में सुरक्षित रहेगा। दूसरे फोन पर उसी खाते से लॉगिन करके यही Cloud ID डालें।':'Data is stored under your signed-in Firebase account. Sign in with the same account on another phone and enter this Cloud ID.'),
        const SizedBox(height:14),TextField(controller:cloudId,decoration:InputDecoration(labelText:'Cloud ID',helperText:widget.hindi?'डिफ़ॉल्ट: चालू बिजनेस ID':'Default: active business ID',border:const OutlineInputBorder())),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy?null:_upload,icon:const Icon(Icons.cloud_upload_outlined),label:Text(widget.hindi?'क्लाउड बैकअप अपलोड करें':'Upload Cloud Backup'))),
        const SizedBox(height:8),SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:busy?null:_restore,icon:const Icon(Icons.cloud_download_outlined),label:Text(widget.hindi?'क्लाउड से डेटा रीस्टोर करें':'Restore Data from Cloud'))),
        if(busy)const Padding(padding:EdgeInsets.only(top:14),child:LinearProgressIndicator()),
        if(status.isNotEmpty)Padding(padding:const EdgeInsets.only(top:12),child:Text(status,style:const TextStyle(fontWeight:FontWeight.w600))),
      ]))),
      const SizedBox(height:8),Text(widget.hindi?'ध्यान दें: अपलोड चुनी हुई Cloud ID का पुराना क्लाउड डेटा बदलता है। रीस्टोर चालू लोकल बिजनेस का डेटा बदलता है। पहले बैकअप लें। यह मैनुअल सिंक है, अपने आप नहीं चलता।':'Important: Upload replaces existing cloud data for this Cloud ID. Restore replaces the active local business. Back up first. Sync is manual, not automatic.',style:const TextStyle(fontSize:12,color:Colors.deepOrange)),
    ]),
  );
}

class BusinessManagerScreen extends StatefulWidget {
  final bool hindi;
  const BusinessManagerScreen({super.key, required this.hindi});
  @override State<BusinessManagerScreen> createState() => _BusinessManagerScreenState();
}

class _BusinessManagerScreenState extends State<BusinessManagerScreen> {
  bool busy = false;
  List<Map<String,Object?>> businesses = [];
  @override void initState(){super.initState();_load();}
  Future<void> _load() async {
    try { final rows=await BusinessDatabase.instance.getManagedBusinesses(); if(mounted)setState(()=>businesses=rows); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Load failed: $e')));}
  }
  Future<void> _add() async {
    final name=TextEditingController(); final type=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:Text(widget.hindi?'नया बिजनेस जोड़ें':'Add a business'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:InputDecoration(labelText:widget.hindi?'बिजनेस का नाम':'Business name')),
        const SizedBox(height:10),
        TextField(controller:type,decoration:InputDecoration(labelText:widget.hindi?'बिजनेस का प्रकार':'Business type')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(widget.hindi?'जोड़ें':'Add'))],
    ));
    if(ok!=true)return;
    setState(()=>busy=true);
    try { await BusinessDatabase.instance.createManagedBusiness(name.text,type.text); await _load(); if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'अलग डेटा वाला नया बिजनेस बन गया।':'New business created with separate data.'))); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Create failed: $e')));}
    finally{name.dispose();type.dispose();if(mounted)setState(()=>busy=false);}
  }
  Future<void> _switch(String id) async {
    if(id==BusinessDatabase.instance.activeBusinessId){Navigator.pop(context,false);return;}
    setState(()=>busy=true);
    try { await BusinessDatabase.instance.switchManagedBusiness(id); if(mounted)Navigator.pop(context,true); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Switch failed: $e')));}
    finally{if(mounted&&Navigator.canPop(context))setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.hindi?'मेरे बिजनेस':'My Businesses'),actions:[IconButton(onPressed:busy?null:_add,icon:const Icon(Icons.add_business))]),
    body:busy?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(16),children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Text(widget.hindi?'हर बिजनेस का ग्राहक, बिल, पेमेंट, स्टॉक और रिपोर्ट डेटा अलग रहेगा।':'Each business keeps separate customers, invoices, payments, stock and reports.',style:const TextStyle(fontSize:13)))),
      const SizedBox(height:10),
      ...businesses.map((b){final id=b['id'].toString();final active=id==BusinessDatabase.instance.activeBusinessId;return Card(child:ListTile(
        leading:CircleAvatar(child:Icon(active?Icons.store:Icons.storefront_outlined)),
        title:Text(b['name']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.bold)),
        subtitle:Text((b['business_type']?.toString().isNotEmpty??false)?b['business_type'].toString():(widget.hindi?'बिजनेस':'Business')),
        trailing:active?Chip(label:Text(widget.hindi?'चालू':'Active')):TextButton(onPressed:busy?null:()=>_switch(id),child:Text(widget.hindi?'चुनें':'Switch')),
        onTap:active?null:()=>_switch(id),
      ));}),
      const SizedBox(height:8),
      FilledButton.icon(onPressed:busy?null:_add,icon:const Icon(Icons.add),label:Text(widget.hindi?'नया बिजनेस जोड़ें':'Add New Business')),
    ]),
  );
}

class BharatBusinessSaathiApp extends StatefulWidget {
  const BharatBusinessSaathiApp({super.key});
  @override
  State<BharatBusinessSaathiApp> createState() => _BharatBusinessSaathiAppState();
}

class _BharatBusinessSaathiAppState extends State<BharatBusinessSaathiApp> {
  bool hindi = true;
  ThemeMode themeMode = ThemeMode.light;
  late Future<void> _startup;
  final DateTime _startupStartedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _startup = _initializeApp();
  }

  Future<void> _initializeApp() async {
    await Firebase.initializeApp();
    await BusinessDatabase.instance.open();
    final elapsed = DateTime.now().difference(_startupStartedAt);
    if (elapsed < const Duration(seconds: 4)) {
      await Future<void>.delayed(const Duration(seconds: 4) - elapsed);
    }
  }

  void _retryStartup() {
    setState(() {
      _startup = _initializeApp();
    });
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF1769C2);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BHARAT BUSINESS SAATHI',
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF5F8FC),
        appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: Color(0xFF142B4A), elevation: 0),
        cardTheme: CardThemeData(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2457D6),
            foregroundColor: Colors.white,
            elevation: 3,
            shadowColor: const Color(0x552457D6),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF087F8C),
            foregroundColor: Colors.white,
            elevation: 2,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF2457D6),
            side: const BorderSide(color: Color(0xFF9BB7F4), width: 1.3),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF2457D6),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark),
        cardTheme: CardThemeData(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4779F5),
            foregroundColor: Colors.white,
            elevation: 3,
            shadowColor: const Color(0x554779F5),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF16A6A0),
            foregroundColor: Colors.white,
            elevation: 2,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF9DBAFF),
            side: const BorderSide(color: Color(0xFF526FA8), width: 1.3),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF9DBAFF),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      home: FutureBuilder<void>(
        future: _startup,
        builder: (context, startupSnapshot) {
          if (startupSnapshot.connectionState != ConnectionState.done) {
            return const SplashLoadingScreen();
          }
          if (startupSnapshot.hasError) {
            return SplashLoadingScreen(
              error: 'ऐप शुरू नहीं हो पाया। कृपया दोबारा कोशिश करें।',
              onRetry: _retryStartup,
            );
          }
          return StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SplashLoadingScreen();
              }
              if (snapshot.data != null) {
                return DashboardScreen(hindi: hindi);
              }
              return LoginScreen(
                hindi: hindi,
                onLanguageChanged: (value) => setState(() => hindi = value),
                onThemeChanged: (value) => setState(() => themeMode = value),
              );
            },
          );
        },
      ),
    );
  }
}


class SplashLoadingScreen extends StatelessWidget {
  final String? error;
  final VoidCallback? onRetry;

  const SplashLoadingScreen({super.key, this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/branding/bbs_splash_screen.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 95,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (error == null)
                      const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1769C2)),
                        ),
                      )
                    else ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          'ऐप शुरू करने में समस्या आई।',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF17365D), fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(onPressed: onRetry, child: const Text('दोबारा कोशिश करें')),
                    ],
                    if (error == null) ...[
                      const SizedBox(height: 9),
                      const Text(
                        'Loading...',
                        style: TextStyle(
                          color: Color(0xFF1769C2),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  final bool hindi;
  final ValueChanged<bool> onLanguageChanged;
  final ValueChanged<ThemeMode> onThemeChanged;
  const LoginScreen({super.key, required this.hindi, required this.onLanguageChanged, required this.onThemeChanged});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool useEmail = false;
  bool createAccount = true;
  bool codeSent = false;
  bool busy = false;
  String? verificationId;
  String? errorText;
  int? resendToken;
  final input = TextEditingController();
  final password = TextEditingController();
  final otp = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    password.dispose();
    otp.dispose();
    super.dispose();
  }

  Future<void> _recordLoginActivity(String method) async {
    final user=FirebaseAuth.instance.currentUser;
    if(user==null)return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).collection('login_activity').add({'method':method,'created_at':FieldValue.serverTimestamp(),'platform':'Android app'});
    } catch (_) {}
  }

  Future<void> _emailAction() async {
    final email = input.text.trim();
    if (email.isEmpty || password.text.length < 6) {
      setState(() => errorText = widget.hindi ? 'ईमेल और कम से कम 6 अक्षर का पासवर्ड भरें।' : 'Enter your email and a password of at least 6 characters.');
      return;
    }
    setState(() { busy = true; errorText = null; });
    try {
      final credential = createAccount
          ? await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password.text)
          : await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password.text);
      await _recordLoginActivity(createAccount ? 'Email account created' : 'Email sign-in');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DashboardScreen(hindi: widget.hindi)));
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => errorText = e.message ?? e.code);
    } catch (e) {
      if (!mounted) return;
      setState(() => errorText = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _phoneErrorMessage(FirebaseAuthException e) {
    final hi = widget.hindi;
    switch (e.code) {
      case 'invalid-phone-number':
        return hi ? 'मोबाइल नंबर सही नहीं है। 10 अंकों का भारतीय नंबर डालें।' : 'Invalid mobile number. Enter a valid 10-digit Indian number.';
      case 'too-many-requests':
        return hi ? 'बहुत बार OTP माँगा गया है। कुछ समय बाद दोबारा कोशिश करें।' : 'Too many OTP requests. Please try again later.';
      case 'quota-exceeded':
        return hi ? 'Firebase की SMS सीमा पूरी हो गई है। बाद में कोशिश करें।' : 'Firebase SMS quota has been exceeded. Try again later.';
      case 'operation-not-allowed':
        return hi ? 'Firebase में Phone Sign-in चालू नहीं है। Firebase Console में Phone provider enable करना होगा।' : 'Phone sign-in is disabled in Firebase. Enable the Phone provider in Firebase Console.';
      case 'app-not-authorized':
      case 'invalid-app-credential':
        return hi ? 'यह Android ऐप Firebase में verify नहीं हुआ। SHA fingerprints और App verification सेटिंग जाँचनी होंगी।' : 'This Android app is not verified by Firebase. Check SHA fingerprints and app verification settings.';
      case 'captcha-check-failed':
      case 'missing-client-identifier':
        return hi ? 'ऐप verification पूरा नहीं हुआ। इंटरनेट और Firebase App verification सेटिंग जाँचें।' : 'App verification failed. Check internet and Firebase app verification settings.';
      case 'network-request-failed':
        return hi ? 'इंटरनेट कनेक्शन जाँचकर फिर कोशिश करें।' : 'Check your internet connection and try again.';
      default:
        return e.message ?? e.code;
    }
  }

  Future<void> _sendOtp() async {
    final raw = input.text.trim().replaceAll(RegExp(r'[\\s-()]'), '');
    final digits = raw.startsWith('+91') ? raw.substring(3) : raw.startsWith('91') && raw.length == 12 ? raw.substring(2) : raw;
    if (!RegExp(r'^[6-9][0-9]{9}  Future<void> _verifyOtp() async {
    if (verificationId == null || otp.text.trim().length < 6) {
      setState(() => errorText = widget.hindi ? '6 अंकों का OTP भरें।' : 'Enter the 6-digit OTP.');
      return;
    }
    setState(() { busy = true; errorText = null; });
    try {
      final credential = PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: otp.text.trim());
      await FirebaseAuth.instance.signInWithCredential(credential);
      await _recordLoginActivity('Phone OTP sign-in');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DashboardScreen(hindi: widget.hindi)));
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => errorText = e.message ?? e.code);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: true, label: Text('हिंदी')), ButtonSegment(value: false, label: Text('English'))],
                selected: {hi},
                onSelectionChanged: (v) => widget.onLanguageChanged(v.first),
              ),
              const SizedBox(width: 8),
              IconButton(tooltip: hi ? 'डार्क थीम' : 'Dark theme', onPressed: () => widget.onThemeChanged(Theme.of(context).brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark), icon: const Icon(Icons.dark_mode_outlined)),
            ]),
            const SizedBox(height: 26),
            Center(child: Container(
              width: 88, height: 88,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1769C2), Color(0xFF0D3D78)]), borderRadius: BorderRadius.circular(26)),
              child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 48),
            )),
            const SizedBox(height: 18),
            Text('BHARAT BUSINESS SAATHI', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: const Color(0xFF1769C2), letterSpacing: .35)),
            const SizedBox(height: 7),
            Text(hi ? 'आपके कारोबार का डिजिटल साथी' : 'Your business, better organized', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B), fontSize: 14)),
            const SizedBox(height: 30),
            Text(hi ? 'अकाउंट बनाएँ या लॉगिन करें' : 'Create account or sign in', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: [ButtonSegment(value: false, label: Text(hi ? 'मोबाइल OTP' : 'Mobile OTP'), icon: const Icon(Icons.phone_android)), ButtonSegment(value: true, label: Text(hi ? 'ईमेल' : 'Email'), icon: const Icon(Icons.email_outlined))],
              selected: {useEmail},
              onSelectionChanged: (v) => setState(() { useEmail = v.first; codeSent = false; errorText = null; }),
            ),
            const SizedBox(height: 16),
            if (useEmail) ...[
              TextField(controller: input, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: hi ? 'ईमेल पता' : 'Email address', prefixIcon: const Icon(Icons.alternate_email), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
              const SizedBox(height: 12),
              TextField(controller: password, obscureText: true, decoration: InputDecoration(labelText: hi ? 'पासवर्ड (कम से कम 6 अक्षर)' : 'Password (at least 6 characters)', prefixIcon: const Icon(Icons.lock_outline), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => createAccount = !createAccount), child: Text(createAccount ? (hi ? 'पहले से अकाउंट है? लॉगिन करें' : 'Already have an account? Sign in') : (hi ? 'नया अकाउंट बनाएँ' : 'Create a new account')))),
              const SizedBox(height: 8),
              FilledButton(onPressed: busy ? null : _emailAction, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1769C2), minimumSize: const Size.fromHeight(54)), child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(createAccount ? (hi ? 'अकाउंट बनाएँ' : 'Create account') : (hi ? 'लॉगिन करें' : 'Sign in'))),
            ] else ...[
              TextField(controller: input, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (+91 सहित या 10 अंक)' : 'Mobile number (with country code or 10 digits)', prefixIcon: const Icon(Icons.phone), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
              if (codeSent) ...[
                const SizedBox(height: 12),
                TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 6, decoration: InputDecoration(labelText: hi ? 'SMS से मिला OTP' : 'OTP from SMS', prefixIcon: const Icon(Icons.password), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
                FilledButton(onPressed: busy ? null : _verifyOtp, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1769C2), minimumSize: const Size.fromHeight(54)), child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(hi ? 'OTP सत्यापित करें' : 'Verify OTP')),
                TextButton(onPressed: busy ? null : _sendOtp, child: Text(hi ? 'OTP दोबारा भेजें' : 'Resend OTP')),
              ] else ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: busy ? null : _sendOtp, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1769C2), minimumSize: const Size.fromHeight(54)), child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(hi ? 'OTP भेजें' : 'Send OTP')),
              ],
            ],
            if (errorText != null) ...[
              const SizedBox(height: 12),
              Text(errorText!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 18),
            Text(hi ? 'सुरक्षित लॉगिन Firebase Authentication से होगा।' : 'Secure sign-in is powered by Firebase Authentication.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF7B8794), fontSize: 12)),
            const SizedBox(height: 18),
            const Center(child: Text('RITIK APP STUDIO', style: TextStyle(color: Color(0xFF8291A5), fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700))),
          ],
        ),
      ),
    );
  }
}


class CustomerManagerScreen extends StatefulWidget {
  final bool hindi;
  const CustomerManagerScreen({super.key, required this.hindi});
  @override
  State<CustomerManagerScreen> createState() => _CustomerManagerScreenState();
}

class _CustomerManagerScreenState extends State<CustomerManagerScreen> {
  late Future<List<Map<String, Object?>>> customers;
  @override
  void initState() {
    super.initState();
    customers = BusinessDatabase.instance.getCustomers();
  }

  void reload() => setState(() => customers = BusinessDatabase.instance.getCustomers());

  Future<void> addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(hi ? 'नया ग्राहक जोड़ें' : 'Add customer'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: hi ? 'ग्राहक का नाम' : 'Customer name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          if (name.text.trim().isEmpty) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true && name.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addCustomer(name.text, phone.text);
      reload();
    }
    name.dispose();
    phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: customers,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text(hi ? 'ग्राहक लोड नहीं हुए: ${snapshot.error}' : 'Could not load customers: ${snapshot.error}'));
          final rows = snapshot.data ?? [];
          return Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Row(children: [
              Expanded(child: Text(hi ? 'कुल ग्राहक: ${rows.length}' : 'Total customers: ${rows.length}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
              FilledButton.icon(onPressed: addCustomer, icon: const Icon(Icons.person_add_alt_1), label: Text(hi ? 'जोड़ें' : 'Add')),
            ])),
            Expanded(child: rows.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.people_outline, size: 54, color: Color(0xFF8AA0B8)),
                  const SizedBox(height: 10),
                  Text(hi ? 'अभी कोई ग्राहक नहीं है' : 'No customers yet'),
                  const SizedBox(height: 4),
                  Text(hi ? 'पहला ग्राहक जोड़ने के लिए ऊपर बटन दबाएँ।' : 'Tap Add to create your first customer.', style: const TextStyle(color: Color(0xFF718096))),
                ]))
              : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, index) {
                  final row = rows[index];
                  return Card(child: ListTile(
                    leading: CircleAvatar(child: Text((row['name'] as String).trim().isEmpty ? '?' : (row['name'] as String).trim()[0].toUpperCase())),
                    title: Text(row['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text((row['phone'] as String?)?.isNotEmpty == true ? row['phone'] as String : (hi ? 'मोबाइल नंबर नहीं जोड़ा' : 'No mobile number')),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi, customer: row['name'] as String))),
                    trailing: const Icon(Icons.chevron_right),
                  ));
                })),
          ]);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: addCustomer, icon: const Icon(Icons.add), label: Text(hi ? 'नया ग्राहक' : 'Add customer')),
    );
  }
}

class TransactionManagerScreen extends StatefulWidget {
  final bool hindi;
  final String mode;
  const TransactionManagerScreen({super.key, required this.hindi, required this.mode});
  @override
  State<TransactionManagerScreen> createState() => _TransactionManagerScreenState();
}

class _TransactionManagerScreenState extends State<TransactionManagerScreen> {
  late Future<List<Map<String, Object?>>> entries;
  @override
  void initState() {
    super.initState();
    entries = BusinessDatabase.instance.getTransactions(kind: widget.mode == 'sale' ? 'sale' : null);
  }

  void reload() => setState(() => entries = BusinessDatabase.instance.getTransactions(kind: widget.mode == 'sale' ? 'sale' : null));

  Future<void> addEntry(String kind) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    final phone = TextEditingController();
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(kind == 'sale' ? (hi ? 'नई बिक्री जोड़ें' : 'Add sale') : kind == 'payment_in' ? (hi ? 'पैसे प्राप्त हुए' : 'Money received') : (hi ? 'पेमेंट किया' : 'Payment made')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: hi ? 'व्यक्ति का नाम / विवरण' : 'Person / description')),
        if (kind != 'sale') TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'रकम (₹)' : 'Amount (₹)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final digits = phone.text.trim();
          if (title.text.trim().isEmpty || (double.tryParse(amount.text.trim()) ?? 0) <= 0 || (digits.isNotEmpty && (digits.length != 10 || int.tryParse(digits) == null))) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    final value = double.tryParse(amount.text.trim()) ?? 0;
    if (saved == true && value > 0 && title.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addTransaction(title.text, value, kind, phone: phone.text);
      reload();
    }
    title.dispose();
    amount.dispose();
    phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    final saleMode = widget.mode == 'sale';
    return Scaffold(
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: entries,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text(hi ? 'रिकॉर्ड लोड नहीं हुए: ${snapshot.error}' : 'Could not load records: ${snapshot.error}'));
          final rows = snapshot.data ?? [];
          final total = rows.fold<double>(0, (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0));
          return Column(children: [
            Card(margin: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
              Icon(saleMode ? Icons.point_of_sale : Icons.account_balance_wallet_outlined, size: 34, color: const Color(0xFF1769C2)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(saleMode ? (hi ? 'कुल बिक्री एंट्री' : 'Recorded sales') : (hi ? 'कुल पेमेंट एंट्री' : 'Payment entries'), style: const TextStyle(color: Color(0xFF718096))),
                Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
              ])),
            ]))),
            if (!saleMode) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => addEntry('payment_in'), icon: const Icon(Icons.call_received), label: Text(hi ? 'पैसे मिले' : 'Received'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: () => addEntry('payment_out'), icon: const Icon(Icons.call_made), label: Text(hi ? 'पेमेंट किया' : 'Paid'))),
            ])),
            Expanded(child: rows.isEmpty
              ? Center(child: Text(saleMode ? (hi ? 'अभी बिक्री की एंट्री नहीं है।' : 'No sales recorded yet.') : (hi ? 'अभी पेमेंट की एंट्री नहीं है।' : 'No payments recorded yet.')))
              : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, index) {
                  final row = rows[index];
                  final kind = row['kind'] as String;
                  final amount = (row['amount'] as num).toDouble();
                  final outgoing = kind == 'payment_out';
                  return Card(child: ListTile(
                    leading: CircleAvatar(child: Icon(kind == 'sale' ? Icons.shopping_cart : outgoing ? Icons.call_made : Icons.call_received)),
                    title: Text(row['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([if ((row['phone'] as String?)?.isNotEmpty == true) '📞 ${row['phone']}', (row['created_at'] as String).replaceFirst('T', ' ').split('.').first].join('  •  ')),
                    onTap: saleMode ? null : () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentDetailScreen(hindi: hi, entry: row))); reload(); },
                    trailing: Text('${outgoing ? '−' : '+'}₹${amount.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: outgoing ? Colors.red : Colors.green)),
                  ));
                })),
          ]);
        },
      ),
      floatingActionButton: saleMode ? FloatingActionButton.extended(onPressed: () => addEntry('sale'), icon: const Icon(Icons.add), label: Text(hi ? 'बिक्री जोड़ें' : 'Add sale')) : null,
    );
  }
}


class PaymentDetailScreen extends StatefulWidget {
 final bool hindi; final Map<String,Object?> entry;
 const PaymentDetailScreen({super.key,required this.hindi,required this.entry});
 @override State<PaymentDetailScreen> createState()=>_PaymentDetailScreenState();
}
class _PaymentDetailScreenState extends State<PaymentDetailScreen>{
 late Map<String,Object?> entry; late Future<List<Map<String,Object?>>> audit;
 @override void initState(){super.initState();entry=Map<String,Object?>.from(widget.entry);audit=BusinessDatabase.instance.getTransactionAudit((entry['id'] as num).toInt());}
 Future<void> editPayment() async{
  final title=TextEditingController(text:entry['title'] as String? ?? '');
  final phone=TextEditingController(text:entry['phone'] as String? ?? '');
  final amount=TextEditingController(text:(entry['amount'] as num).toString()); final hi=widget.hindi;
  final saved=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
   title:Text(hi?'पेमेंट बदलें':'Edit payment'),
   content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:title,decoration:InputDecoration(labelText:hi?'व्यक्ति का नाम':'Person name')),
    TextField(controller:phone,keyboardType:TextInputType.phone,maxLength:10,decoration:InputDecoration(labelText:hi?'मोबाइल नंबर':'Mobile number')),
    TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:hi?'रकम (₹)':'Amount (₹)')),
   ])),
   actions:[
    TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(hi?'रद्द करें':'Cancel')),
    FilledButton(onPressed:(){final digits=phone.text.trim();if(title.text.trim().isNotEmpty&&(double.tryParse(amount.text.trim())??0)>0&&(digits.isEmpty||(digits.length==10&&int.tryParse(digits)!=null)))Navigator.pop(dialogContext,true);},child:Text(hi?'सेव करें':'Save')),
   ],
  ));
  if(saved==true){final value=double.parse(amount.text.trim());await BusinessDatabase.instance.updateTransaction((entry['id'] as num).toInt(),title.text,value,phone.text);if(mounted)setState((){entry['title']=title.text.trim();entry['amount']=value;entry['phone']=phone.text.trim();audit=BusinessDatabase.instance.getTransactionAudit((entry['id'] as num).toInt());});}
  title.dispose();phone.dispose();amount.dispose();
 }
 Future<void> deletePayment() async{
  final reason=TextEditingController();final hi=widget.hindi;
  final confirmed=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
   title:Text(hi?'पेमेंट हटाएँ?':'Delete payment?'),
   content:Column(mainAxisSize:MainAxisSize.min,children:[Text(hi?'रिकॉर्ड सामान्य हिस्ट्री से हटेगा, लेकिन बदलाव की हिस्ट्री में रहेगा।':'The record will be hidden from the list but retained in its audit history.'),const SizedBox(height:12),TextField(controller:reason,decoration:InputDecoration(labelText:hi?'हटाने का कारण':'Reason for deletion'))]),
   actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(hi?'रद्द करें':'Cancel')),FilledButton(onPressed:(){if(reason.text.trim().isNotEmpty)Navigator.pop(dialogContext,true);},style:FilledButton.styleFrom(backgroundColor:Colors.red),child:Text(hi?'हटाएँ':'Delete'))],
  ));
  if(confirmed==true){await BusinessDatabase.instance.softDeleteTransaction((entry['id'] as num).toInt(),reason.text);if(mounted)Navigator.pop(context);}reason.dispose();
 }
 @override Widget build(BuildContext context){
  final hi=widget.hindi;final outgoing=entry['kind']=='payment_out';final created=(entry['created_at'] as String).replaceFirst('T',' ').split('.').first;
  return Scaffold(appBar:AppBar(title:Text(hi?'पेमेंट विवरण':'Payment details')),body:ListView(padding:const EdgeInsets.all(16),children:[
   Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(entry['title'] as String,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
    const SizedBox(height:8),
    Text('${outgoing?'−':'+'}₹${(entry['amount'] as num).toStringAsFixed(2)}',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:outgoing?Colors.red:Colors.green)),
    if((entry['phone'] as String?)?.isNotEmpty==true)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.phone_outlined),title:Text(entry['phone'] as String)),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:Text(created)),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.swap_horiz),title:Text(outgoing?(hi?'पेमेंट किया':'Payment made'):(hi?'पैसे मिले':'Money received'))),
   ]))),
   const SizedBox(height:12),
   Row(children:[Expanded(child:FilledButton.icon(onPressed:editPayment,icon:const Icon(Icons.edit_outlined),label:Text(hi?'Edit':'Edit'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:deletePayment,icon:const Icon(Icons.delete_outline,color:Colors.red),label:Text(hi?'Delete':'Delete',style:const TextStyle(color:Colors.red))))]),
   const SizedBox(height:22),Text(hi?'बदलाव की हिस्ट्री':'Change history',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   FutureBuilder<List<Map<String,Object?>>>(future:audit,builder:(context,snapshot){if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());final logs=snapshot.data??[];if(logs.isEmpty)return Text(hi?'अभी तक कोई बदलाव नहीं हुआ।':'No changes recorded yet.');return Column(children:logs.map((log){final action=log['action'] as String;final when=(log['changed_at'] as String).replaceFirst('T',' ').split('.').first;return Card(child:ListTile(leading:Icon(action=='DELETE'?Icons.delete_outline:Icons.edit_outlined),title:Text(action=='DELETE'?(hi?'रिकॉर्ड हटाया गया':'Record deleted'):(hi?'रिकॉर्ड बदला गया':'Record edited')),subtitle:Text('₹${log['old_amount']} → ${log['new_amount']??'—'}\\n${log['reason']??''}\\n$when')));}).toList());}),
  ]));
 }
}


class SmartPaymentDashboardScreen extends StatefulWidget {
  final bool hindi;
  const SmartPaymentDashboardScreen({super.key, required this.hindi});
  @override
  State<SmartPaymentDashboardScreen> createState() => _SmartPaymentDashboardScreenState();
}

class _SmartPaymentDashboardScreenState extends State<SmartPaymentDashboardScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); data = load(); }
  Future<List<dynamic>> load() => Future.wait([
    BusinessDatabase.instance.getTransactions(),
    BusinessDatabase.instance.getInvoices(),
  ]);
  Future<void> refresh() async { setState(() => data = load()); await data; }
  double total(List<Map<String,Object?>> rows, String kind) =>
    rows.where((r) => r['kind'] == kind).fold<double>(0, (v,r) => v + ((r['amount'] as num?)?.toDouble() ?? 0));
  String money(double v) => '₹${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'स्मार्ट पेमेंट डैशबोर्ड' : 'Smart Payment Dashboard')),
      body: FutureBuilder<List<dynamic>>(
        future: data,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError || !snap.hasData) return Center(child: Text(hi ? 'पेमेंट डेटा लोड नहीं हुआ।' : 'Could not load payment data.'));
          final tx = snap.data![0] as List<Map<String,Object?>>;
          final invoices = snap.data![1] as List<Map<String,Object?>>;
          final received = total(tx, 'payment_in');
          final paid = total(tx, 'payment_out');
          final dueInvoices = invoices.where((r) {
            final amount = (r['amount'] as num?)?.toDouble() ?? 0;
            final got = (r['paid'] as num?)?.toDouble() ?? 0;
            return amount - got > 0.009;
          }).toList();
          final due = dueInvoices.fold<double>(0, (v,r) => v + (((r['amount'] as num?)?.toDouble() ?? 0) - ((r['paid'] as num?)?.toDouble() ?? 0)).clamp(0, double.infinity).toDouble());
          final now = DateTime.now();
          final weekStart = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
          final recentIn = tx.where((r) {
            final d = DateTime.tryParse(r['created_at']?.toString() ?? '');
            return r['kind'] == 'payment_in' && d != null && !d.isBefore(weekStart) && !d.isAfter(now);
          }).fold<double>(0, (v,r) => v + ((r['amount'] as num?)?.toDouble() ?? 0));
          final recentOut = tx.where((r) {
            final d = DateTime.tryParse(r['created_at']?.toString() ?? '');
            return r['kind'] == 'payment_out' && d != null && !d.isBefore(weekStart) && !d.isAfter(now);
          }).fold<double>(0, (v,r) => v + ((r['amount'] as num?)?.toDouble() ?? 0));
          final alerts = <String>[
            if (due > 0) hi ? 'ग्राहकों से ${money(due)} इनवॉइस बकाया है। बकाया सूची देखकर फॉलो-अप करें।' : '${money(due)} is pending on customer invoices. Review the due list and follow up.',
            if (recentOut > recentIn && recentOut > 0) hi ? 'पिछले 7 दिनों में दर्ज भुगतान, प्राप्त पेमेंट से ${money(recentOut-recentIn)} अधिक है। रिकॉर्ड जाँचें।' : 'Recorded outgoing payments exceeded receipts by ${money(recentOut-recentIn)} over the last 7 days. Review the entries.',
            if (recentIn == 0 && recentOut == 0) hi ? 'पिछले 7 दिनों में कोई पेमेंट एंट्री नहीं मिली। जरूरत हो तो रिकॉर्ड अपडेट करें।' : 'No payment entries were found in the last 7 days. Update records if needed.',
            if (due <= 0 && recentOut <= recentIn && (recentIn > 0 || recentOut > 0)) hi ? 'मौजूदा पेमेंट रिकॉर्ड में कोई बड़ी चेतावनी नहीं मिली।' : 'No major payment warning was found in the current records.',
          ];
          final recent = [...tx]..sort((a,b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1769C2), Color(0xFF0B3B73)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(hi ? 'पेमेंट की स्थिति' : 'Payment position', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 7),
                  Text(money(received-paid), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                  Text(hi ? 'प्राप्त पेमेंट − किए गए पेमेंट' : 'Received payments − outgoing payments', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _paymentMetric(hi ? 'प्राप्त पेमेंट' : 'Received', money(received), Icons.call_received, const Color(0xFF16865A))),
                const SizedBox(width: 9),
                Expanded(child: _paymentMetric(hi ? 'किए गए पेमेंट' : 'Paid out', money(paid), Icons.call_made, const Color(0xFFDC654D))),
              ]),
              const SizedBox(height: 9),
              Row(children: [
                Expanded(child: _paymentMetric(hi ? 'इनवॉइस बकाया' : 'Invoice due', money(due), Icons.pending_actions, const Color(0xFFD18A18))),
                const SizedBox(width: 9),
                Expanded(child: _paymentMetric(hi ? 'बकाया इनवॉइस' : 'Unpaid invoices', '${dueInvoices.length}', Icons.receipt_long_outlined, const Color(0xFF7655B5))),
              ]),
              const SizedBox(height: 18),
              Text(hi ? 'स्मार्ट पेमेंट अलर्ट' : 'Smart payment alerts', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              ...alerts.map((a) => Card(child: ListTile(
                dense: true,
                leading: const Icon(Icons.lightbulb_outline, color: Color(0xFFB7791F)),
                title: Text(a, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ))),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text(hi ? 'बकाया इनवॉइस' : 'Outstanding invoices', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                Text('${dueInvoices.length}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1769C2))),
              ]),
              if (dueInvoices.isEmpty)
                Padding(padding: const EdgeInsets.all(14), child: Text(hi ? 'कोई बकाया इनवॉइस नहीं है।' : 'No outstanding invoices.'))
              else ...dueInvoices.take(8).map((r) {
                final amount = (r['amount'] as num?)?.toDouble() ?? 0;
                final got = (r['paid'] as num?)?.toDouble() ?? 0;
                return Card(child: ListTile(
                  leading: const Icon(Icons.receipt_long_outlined, color: Color(0xFFD18A18)),
                  title: Text('${r['customer']}'),
                  subtitle: Text('${r['invoice_no']} • ${hi ? 'कुल' : 'Total'} ${money(amount)} • ${hi ? 'जमा' : 'Paid'} ${money(got)}'),
                  trailing: Text(money((amount-got).clamp(0,double.infinity).toDouble()), style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w800)),
                ));
              }),
              const SizedBox(height: 14),
              Text(hi ? 'हाल की पेमेंट एंट्री' : 'Recent payment entries', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              if (recent.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(hi ? 'अभी पेमेंट एंट्री नहीं है।' : 'No payment entries yet.'))
              else ...recent.take(8).map((r) {
                final outgoing = r['kind'] == 'payment_out';
                final amount = (r['amount'] as num?)?.toDouble() ?? 0;
                return Card(child: ListTile(
                  leading: Icon(outgoing ? Icons.call_made : Icons.call_received, color: outgoing ? Colors.red : Colors.green),
                  title: Text('${r['title']}'),
                  subtitle: Text((r['created_at'] as String).replaceFirst('T',' ').split('.').first),
                  trailing: Text('${outgoing ? '−' : '+'}${money(amount)}', style: TextStyle(fontWeight: FontWeight.bold, color: outgoing ? Colors.red : Colors.green)),
                ));
              }),
            ]),
          );
        },
      ),
    );
  }

  Widget _paymentMetric(String label, String value, IconData icon, Color color) => Card(
    margin: EdgeInsets.zero,
    child: Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color),
      const SizedBox(height: 9),
      Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
    ])),
  );
}



class SmartBusinessSearchScreen extends StatefulWidget {
  final bool hindi;
  const SmartBusinessSearchScreen({super.key, required this.hindi});
  @override
  State<SmartBusinessSearchScreen> createState() => _SmartBusinessSearchScreenState();
}
class _SmartBusinessSearchScreenState extends State<SmartBusinessSearchScreen> {
  final controller = TextEditingController();
  late Future<List<dynamic>> records;
  @override
  void initState() { super.initState(); records = _load(); }
  Future<List<dynamic>> _load() => Future.wait([
    BusinessDatabase.instance.getCustomers(), BusinessDatabase.instance.getProducts(),
    BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getInvoices(),
    BusinessDatabase.instance.getSuppliers(),
  ]);
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'स्मार्ट बिजनेस सर्च' : 'Smart Business Search')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(14), child: TextField(controller: controller,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: hi ? 'नाम, मोबाइल, प्रोडक्ट या इनवॉइस खोजें' : 'Search name, phone, product or invoice', border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)), suffixIcon: IconButton(onPressed: () { controller.clear(); setState(() {}); }, icon: const Icon(Icons.close))))),
        Expanded(child: FutureBuilder<List<dynamic>>(future: records, builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError || !snap.hasData) return Center(child: Text(hi ? 'डेटा लोड नहीं हुआ।' : 'Could not load records.'));
          final q = controller.text.trim().toLowerCase();
          if (q.isEmpty) return Center(child: Text(hi ? 'खोजने के लिए ऊपर लिखें।' : 'Type above to search your business records.'));
          final groups = <(String, IconData, List<Map<String,Object?>>)>[
            (hi ? 'ग्राहक' : 'Customers', Icons.people_outline, (snap.data![0] as List<Map<String,Object?>>).where((r) => '${r['name']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'प्रोडक्ट' : 'Products', Icons.inventory_2_outlined, (snap.data![1] as List<Map<String,Object?>>).where((r) => '${r['name']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'पेमेंट' : 'Payments', Icons.payments_outlined, (snap.data![2] as List<Map<String,Object?>>).where((r) => '${r['title']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'इनवॉइस' : 'Invoices', Icons.receipt_long_outlined, (snap.data![3] as List<Map<String,Object?>>).where((r) => '${r['invoice_no']} ${r['customer']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'सप्लायर' : 'Suppliers', Icons.local_shipping_outlined, (snap.data![4] as List<Map<String,Object?>>).where((r) => '${r['name']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
          ];
          final count = groups.fold<int>(0, (v,g) => v + g.$3.length);
          if (count == 0) return Center(child: Text(hi ? 'कोई मिलान वाला रिकॉर्ड नहीं मिला।' : 'No matching records found.'));
          return ListView(padding: const EdgeInsets.fromLTRB(12,0,12,16), children: groups.where((g)=>g.$3.isNotEmpty).expand((g) => [
            Padding(padding: const EdgeInsets.fromLTRB(4,12,4,4), child: Text('${g.$1} (${g.$3.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            ...g.$3.take(30).map((r) => Card(child: ListTile(leading: Icon(g.$2, color: const Color(0xFF1769C2)), title: Text((r['name'] ?? r['title'] ?? r['customer'] ?? '—').toString()), subtitle: Text((r['phone'] ?? r['invoice_no'] ?? (r['quantity'] != null ? 'Stock: ${r['quantity']}' : '')).toString()), trailing: Text(r['amount'] is num ? '₹${(r['amount'] as num).toStringAsFixed(0)}' : '')))),
          ]).toList());
        })),
      ]));
  }
}

class CustomerFollowUpScreen extends StatefulWidget {
  final bool hindi;
  const CustomerFollowUpScreen({super.key, required this.hindi});
  @override
  State<CustomerFollowUpScreen> createState() => _CustomerFollowUpScreenState();
}
class _CustomerFollowUpScreenState extends State<CustomerFollowUpScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); data = Future.wait([BusinessDatabase.instance.getCustomers(), BusinessDatabase.instance.getInvoices()]); }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'ग्राहक फॉलो-अप' : 'Customer Follow-up Manager')),
      body: FutureBuilder<List<dynamic>>(future: data, builder: (context,snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child:Text(hi?'डेटा लोड नहीं हुआ।':'Could not load records.'));
        final customers = snap.data![0] as List<Map<String,Object?>>;
        final invoices = snap.data![1] as List<Map<String,Object?>>;
        final dueByName = <String,double>{};
        for (final inv in invoices) {
          final due = (((inv['amount'] as num?)?.toDouble() ?? 0) - ((inv['paid'] as num?)?.toDouble() ?? 0)).clamp(0,double.infinity).toDouble();
          if (due > 0.009) dueByName[inv['customer'] as String] = (dueByName[inv['customer'] as String] ?? 0) + due;
        }
        final dueCustomers = customers.where((c)=>(dueByName[c['name'] as String] ?? 0)>0).toList()
          ..sort((a,b)=>(dueByName[b['name'] as String]??0).compareTo(dueByName[a['name'] as String]??0));
        final totalDue = dueByName.values.fold<double>(0,(v,a)=>v+a);
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(hi?'फॉलो-अप सारांश':'Follow-up summary',style:const TextStyle(fontWeight:FontWeight.w800)),
            const SizedBox(height:8),
            Text('₹${totalDue.toStringAsFixed(2)}',style:const TextStyle(fontSize:26,fontWeight:FontWeight.w900,color:Color(0xFFB7791F))),
            Text(hi?'${dueCustomers.length} ग्राहकों से इनवॉइस पेमेंट बाकी':'Invoice payments pending from ${dueCustomers.length} customers'),
          ]))),
          const SizedBox(height:12),
          Text(hi?'फॉलो-अप सूची':'Customers to follow up',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
          if(dueCustomers.isEmpty) Padding(padding:const EdgeInsets.all(18),child:Text(hi?'अभी किसी ग्राहक का इनवॉइस बकाया नहीं है।':'No customer invoice dues at the moment.')),
          ...dueCustomers.map((c) {
            final phone = (c['phone'] as String?) ?? '';
            final due = dueByName[c['name'] as String] ?? 0;
            return Card(child:ListTile(
              leading:const CircleAvatar(child:Icon(Icons.person_outline)),
              title:Text(c['name'] as String,style:const TextStyle(fontWeight:FontWeight.w700)),
              subtitle:Text(phone.isEmpty?(hi?'मोबाइल नंबर उपलब्ध नहीं':'No mobile number saved'):phone),
              isThreeLine:true,
              trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
                Text('₹${due.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFB7791F))),
                Text(hi?'बकाया':'Due',style:const TextStyle(fontSize:10)),
              ]),
              onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>InvoiceCenterScreen(hindi:hi,customer:c['name'] as String))),
            ));
          }),
          const SizedBox(height:8),
          Text(hi?'नोट: सूची इनवॉइस के वास्तविक बकाया से बनी है; यह भुगतान की देरी या तारीख का दावा नहीं करती।':'Note: This list uses actual unpaid invoice balances; it does not infer payment delays or due dates.',style:const TextStyle(fontSize:11,color:Color(0xFF718096))),
        ]);
      }));
  }
}

class BusinessHealthScoreScreen extends StatelessWidget {
  final bool hindi;
  const BusinessHealthScoreScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    return Scaffold(appBar:AppBar(title:Text(hi?'बिजनेस हेल्थ स्कोर':'Business Health Score')),
      body:FutureBuilder<List<dynamic>>(future:Future.wait([
        BusinessDatabase.instance.getTransactions(),BusinessDatabase.instance.getInvoices(),
        BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getCustomers(),
        BusinessDatabase.instance.getExpenses(),
      ]),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'डेटा लोड नहीं हुआ।':'Could not load business data.'));
        final tx=snap.data![0] as List<Map<String,Object?>>;
        final invoices=snap.data![1] as List<Map<String,Object?>>;
        final products=snap.data![2] as List<Map<String,Object?>>;
        final customers=snap.data![3] as List<Map<String,Object?>>;
        final expenses=snap.data![4] as List<Map<String,Object?>>;
        final received=tx.where((r)=>r['kind']=='payment_in').fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final paid=tx.where((r)=>r['kind']=='payment_out').fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final due=invoices.fold<double>(0,(v,r)=>v+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)).clamp(0,double.infinity).toDouble());
        final low=products.where((r)=>((r['quantity'] as num?)?.toInt()??0)<=5).length;
        final populated=customers.isNotEmpty&&products.isNotEmpty&&tx.isNotEmpty;
        final collectionRate=invoices.fold<double>(0,(v,r)=>v+((r['paid'] as num?)?.toDouble()??0));
        final invoiceTotal=invoices.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final collectionPct=invoiceTotal<=0?0:(collectionRate/invoiceTotal).clamp(0,1).toDouble();
        final score=(populated?20:0)+(customers.isNotEmpty?10:0)+(products.isNotEmpty?10:0)+(tx.isNotEmpty?10:0)+(due==0?15:due<5000?10:due<20000?5:0)+(low==0?10:low<=3?5:0)+(received>=paid?10:5)+(collectionPct*15).round();
        final metrics=< (String,String,int,Color)>[
          (hi?'ग्राहक रिकॉर्ड':'Customer records','${customers.length}',customers.isNotEmpty?10:0,const Color(0xFF1769C2)),
          (hi?'प्रोडक्ट रिकॉर्ड':'Product records','${products.length}',products.isNotEmpty?10:0,const Color(0xFF0F8294)),
          (hi?'पेमेंट एंट्री':'Payment entries','${tx.length}',tx.isNotEmpty?10:0,const Color(0xFF16865A)),
          (hi?'इनवॉइस कलेक्शन':'Invoice collection','${(collectionPct*100).round()}%',(collectionPct*15).round(),const Color(0xFF7C3AED)),
          (hi?'कम स्टॉक वाले प्रोडक्ट':'Low-stock products','$low',low==0?10:low<=3?5:0,const Color(0xFFD18A18)),
        ];
        return ListView(padding:const EdgeInsets.all(16),children:[
          Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
            Text(hi?'रिकॉर्ड-आधारित संकेतक':'Record-based indicator',style:const TextStyle(color:Color(0xFF718096))),
            const SizedBox(height:8),
            Text('$score / 100',style:const TextStyle(fontSize:36,fontWeight:FontWeight.w900,color:Color(0xFF1769C2))),
            Text(hi?'यह वित्तीय सलाह या प्रमाणित रेटिंग नहीं है।':'This is not financial advice or a certified rating.',style:const TextStyle(fontSize:11,color:Color(0xFF718096))),
          ]))),
          const SizedBox(height:12),
          ...metrics.map((m)=>Card(child:ListTile(leading:Icon(Icons.insights,color:m.$4),title:Text(m.$1),subtitle:Text(hi?'स्कोर योगदान: ${m.$3}':'Score contribution: ${m.$3}'),trailing:Text(m.$2,style:const TextStyle(fontWeight:FontWeight.w800))))),
          Card(child:ListTile(leading:const Icon(Icons.account_balance_wallet_outlined),title:Text(hi?'इनवॉइस बकाया':'Outstanding invoice balance'),trailing:Text('₹${due.toStringAsFixed(0)}'))),
          Card(child:ListTile(leading:const Icon(Icons.receipt_long_outlined),title:Text(hi?'कुल दर्ज खर्च':'Recorded expenses'),trailing:Text('₹${expenses.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0)).toStringAsFixed(0)}'))),
          Card(child:ListTile(leading:const Icon(Icons.payments_outlined),title:Text(hi?'प्राप्त − किए गए पेमेंट':'Received − outgoing payments'),trailing:Text('₹${(received-paid).toStringAsFixed(0)}'))),
          Padding(padding:const EdgeInsets.all(8),child:Text(hi?'स्कोर केवल रिकॉर्ड की उपलब्धता, इनवॉइस कलेक्शन और स्टॉक संकेतों का सरल सार है। इसे अकेले बिजनेस की सफलता या लाभ का माप न मानें।':'The score is a simple summary of record completeness, invoice collection and stock signals. Do not treat it alone as a measure of business success or profitability.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))),
        ]);
      }));
  }
}


class ProductsScreen extends StatefulWidget {
  final bool hindi;
  const ProductsScreen({super.key, required this.hindi});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late Future<List<Map<String, Object?>>> products;
  @override
  void initState() { super.initState(); products = BusinessDatabase.instance.getProducts(); }
  void reload() => setState(() => products = BusinessDatabase.instance.getProducts());

  Future<void> editProduct([Map<String, Object?>? row]) async {
    final name = TextEditingController(text: row?['name'] as String? ?? '');
    final qty = TextEditingController(text: row?['quantity']?.toString() ?? '0');
    final price = TextEditingController(text: row?['price']?.toString() ?? '0');
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(row == null ? (hi ? 'नया प्रोडक्ट' : 'Add product') : (hi ? 'प्रोडक्ट बदलें' : 'Edit product')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'प्रोडक्ट का नाम' : 'Product name')),
        TextField(controller: qty, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'मात्रा' : 'Quantity')),
        TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'कीमत (₹)' : 'Price (₹)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          if (name.text.trim().isEmpty || (int.tryParse(qty.text) ?? -1) < 0 || (double.tryParse(price.text) ?? -1) < 0) return;
          Navigator.pop(ctx, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) {
      final q = int.parse(qty.text.trim()); final p = double.parse(price.text.trim());
      if (row == null) { await BusinessDatabase.instance.addProduct(name.text, q, p); }
      else { await BusinessDatabase.instance.updateProduct(row['id'] as int, name.text, q, p); }
      reload();
    }
    name.dispose(); qty.dispose(); price.dispose();
  }

  Future<void> removeProduct(int id) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(widget.hindi ? 'प्रोडक्ट हटाएँ?' : 'Delete product?'),
      content: Text(widget.hindi ? 'यह प्रोडक्ट सूची से हट जाएगा।' : 'This product will be removed from the list.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.hindi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(widget.hindi ? 'हटाएँ' : 'Delete')),
      ],
    ));
    if (yes == true) { await BusinessDatabase.instance.deleteProduct(id); reload(); }
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'प्रोडक्ट और स्टॉक' : 'Products & Stock')),
      body: FutureBuilder<List<Map<String, Object?>>>(future: products, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        final low = rows.where((r) => ((r['quantity'] as num?)?.toInt() ?? 0) <= 5).length;
        return Column(children: [
          Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            Expanded(child: _stockSummary(hi ? 'कुल प्रोडक्ट' : 'Products', rows.length.toString(), Icons.inventory_2_outlined, const Color(0xFF1769C2))),
            const SizedBox(width: 10),
            Expanded(child: _stockSummary(hi ? 'कम स्टॉक' : 'Low stock', low.toString(), Icons.warning_amber_rounded, const Color(0xFFD97706))),
          ])),
          Expanded(child: rows.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.inventory_2_outlined, size: 54, color: Color(0xFF8AA0B8)),
            const SizedBox(height: 10),
            Text(hi ? 'अभी कोई प्रोडक्ट नहीं है' : 'No products yet'),
            Text(hi ? 'अपना पहला प्रोडक्ट जोड़ें।' : 'Add your first product.', style: const TextStyle(color: Color(0xFF718096))),
          ])) : ListView.builder(padding: const EdgeInsets.fromLTRB(12, 0, 12, 80), itemCount: rows.length, itemBuilder: (context, i) {
            final row = rows[i]; final q = (row['quantity'] as num).toInt();
            return Card(child: ListTile(
              leading: CircleAvatar(backgroundColor: const Color(0xFFEAF2FF), child: const Icon(Icons.inventory_2_outlined, color: Color(0xFF1769C2))),
              title: Text(row['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${hi ? 'मात्रा' : 'Qty'}: $q  •  ₹${(row['price'] as num).toStringAsFixed(2)}'),
              trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') editProduct(row); else removeProduct(row['id'] as int); }, itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(hi ? 'बदलें' : 'Edit')),
                PopupMenuItem(value: 'delete', child: Text(hi ? 'हटाएँ' : 'Delete')),
              ]),
            ));
          })),
        ]);
      }),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => editProduct(), icon: const Icon(Icons.add), label: Text(hi ? 'प्रोडक्ट जोड़ें' : 'Add product')),
    );
  }

  Widget _stockSummary(String label, String value, IconData icon, Color color) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color), const SizedBox(height: 8),
      Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
    ])),
  );
}

class PurchaseOrdersScreen extends StatefulWidget {
  final bool hindi;
  const PurchaseOrdersScreen({super.key, required this.hindi});
  @override
  State<PurchaseOrdersScreen> createState() => _PurchaseOrdersScreenState();
}
class _PurchaseOrdersScreenState extends State<PurchaseOrdersScreen> {
  late Future<List<Map<String, Object?>>> orders;
  @override
  void initState() { super.initState(); reload(); }
  void reload() => orders = BusinessDatabase.instance.getPurchaseOrders();

  Future<void> addOrder() async {
    final supplier = TextEditingController();
    final item = TextEditingController();
    final quantity = TextEditingController();
    final rate = TextEditingController();
    final notes = TextEditingController();
    final hi = widget.hindi;
    final orderNo = 'PO-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(hi ? 'नया खरीद ऑर्डर' : 'New purchase order'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(orderNo, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1769C2))),
        TextField(controller: supplier, decoration: InputDecoration(labelText: hi ? 'सप्लायर का नाम' : 'Supplier name')),
        TextField(controller: item, decoration: InputDecoration(labelText: hi ? 'प्रोडक्ट का नाम' : 'Product name')),
        TextField(controller: quantity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'ऑर्डर मात्रा' : 'Order quantity')),
        TextField(controller: rate, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'प्रति यूनिट रेट ₹' : 'Rate per unit ₹')),
        TextField(controller: notes, decoration: InputDecoration(labelText: hi ? 'नोट (वैकल्पिक)' : 'Notes (optional)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final q = int.tryParse(quantity.text) ?? 0, r = double.tryParse(rate.text) ?? -1;
          if (supplier.text.trim().isNotEmpty && item.text.trim().isNotEmpty && q > 0 && r >= 0) Navigator.pop(d, true);
        }, child: Text(hi ? 'ऑर्डर सेव करें' : 'Save order')),
      ],
    ));
    if (ok == true) {
      await BusinessDatabase.instance.addPurchaseOrder(orderNo, supplier.text, item.text, int.parse(quantity.text), double.parse(rate.text), notes.text);
    }
    supplier.dispose(); item.dispose(); quantity.dispose(); rate.dispose(); notes.dispose();
    if (mounted) setState(reload);
  }

  Future<void> updateOrder(Map<String, Object?> row) async {
    final total = (row['quantity'] as num).toInt();
    final oldReceived = (row['received_qty'] as num).toInt();
    String status = row['status'] as String;
    final received = TextEditingController(text: oldReceived.toString());
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, refresh) => AlertDialog(
      title: Text(hi ? 'ऑर्डर स्टेटस अपडेट' : 'Update order status'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: status,
          decoration: InputDecoration(labelText: hi ? 'स्टेटस' : 'Status'),
          items: [
            DropdownMenuItem(value: 'Pending', child: Text(hi ? 'पेंडिंग' : 'Pending')),
            DropdownMenuItem(value: 'Ordered', child: Text(hi ? 'ऑर्डर किया' : 'Ordered')),
            DropdownMenuItem(value: 'Partially Received', child: Text(hi ? 'कुछ सामान मिला' : 'Partially Received')),
            DropdownMenuItem(value: 'Received', child: Text(hi ? 'पूरा सामान मिला' : 'Received')),
          ],
          onChanged: (v) { if (v != null) refresh(() { status = v; if (v == 'Received') received.text = total.toString(); if (v == 'Pending' || v == 'Ordered') received.text = oldReceived.toString(); }); },
        ),
        const SizedBox(height: 10),
        TextField(controller: received, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'अब तक प्राप्त मात्रा (कुल $total में से)' : 'Total received quantity (of $total)')),
        const SizedBox(height: 6),
        Text(hi ? 'स्टॉक में केवल नई प्राप्त मात्रा का अंतर जोड़ा जाएगा।' : 'Only the newly received quantity difference will be added to stock.', style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द' : 'Cancel')),
        FilledButton(onPressed: () {
          final q = int.tryParse(received.text) ?? -1;
          final valid = q >= 0 && q <= total && (status != 'Received' || q == total) && (status != 'Partially Received' || (q > 0 && q < total)) && ((status != 'Pending' && status != 'Ordered') || q == oldReceived);
          if (valid) Navigator.pop(d, true);
        }, child: Text(hi ? 'अपडेट करें' : 'Update')),
      ],
    )));
    if (ok == true) {
      try {
        await BusinessDatabase.instance.updatePurchaseOrderProgress(row['id'] as int, status, int.parse(received.text));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    received.dispose();
    if (mounted) setState(reload);
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'खरीद ऑर्डर' : 'Purchase Orders')),
      floatingActionButton: FloatingActionButton.extended(onPressed: addOrder, icon: const Icon(Icons.add), label: Text(hi ? 'नया ऑर्डर' : 'New order')),
      body: FutureBuilder<List<Map<String, Object?>>>(future: orders, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        if (rows.isEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी कोई खरीद ऑर्डर नहीं है। नया ऑर्डर बनाने के लिए + दबाएँ।' : 'No purchase orders yet. Tap + to create one.')));
        final pending = rows.where((r) => r['status'] != 'Received').length;
        final received = rows.where((r) => r['status'] == 'Received').length;
        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            Expanded(child: _orderMetric(hi ? 'कुल ऑर्डर' : 'Orders', rows.length.toString(), Icons.assignment_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _orderMetric(hi ? 'बाकी' : 'Open', pending.toString(), Icons.pending_actions_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _orderMetric(hi ? 'पूरे मिले' : 'Received', received.toString(), Icons.task_alt)),
          ]),
          const SizedBox(height: 10),
          ...rows.map((r) {
            final qty = (r['quantity'] as num).toInt(), got = (r['received_qty'] as num).toInt();
            final status = r['status'] as String;
            final color = status == 'Received' ? Colors.green : status == 'Partially Received' ? Colors.orange : const Color(0xFF1769C2);
            return Card(child: ListTile(
              leading: CircleAvatar(backgroundColor: color.withOpacity(.10), child: Icon(Icons.inventory_2_outlined, color: color)),
              title: Text('${r['order_no']} • ${r['item_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${r['supplier']}\n${hi ? 'प्राप्त' : 'Received'}: $got/$qty • ${status == 'Pending' ? (hi ? 'पेंडिंग' : 'Pending') : status == 'Ordered' ? (hi ? 'ऑर्डर किया' : 'Ordered') : status == 'Partially Received' ? (hi ? 'कुछ सामान मिला' : 'Partially Received') : (hi ? 'पूरा मिला' : 'Received')}'),
              isThreeLine: true,
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('₹${((r['rate'] as num).toDouble() * qty).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Icon(Icons.edit_outlined, size: 18, color: color),
              ]),
              onTap: () => updateOrder(r),
            ));
          }),
        ]);
      }),
    );
  }

  Widget _orderMetric(String label, String value, IconData icon) => Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
    Icon(icon, color: const Color(0xFF1769C2)), const SizedBox(height: 5),
    Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
    Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
  ])));
}

class StockMovementScreen extends StatefulWidget {
  final bool hindi;
  const StockMovementScreen({super.key, required this.hindi});
  @override
  State<StockMovementScreen> createState() => _StockMovementScreenState();
}
class _StockMovementScreenState extends State<StockMovementScreen> {
  late Future<List<Map<String, Object?>>> movements;
  @override
  void initState() { super.initState(); movements = BusinessDatabase.instance.getStockMovements(); }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'स्टॉक मूवमेंट हिस्ट्री' : 'Stock Movement History')),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: movements,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final rows = snap.data ?? [];
          if (rows.isEmpty) return Center(child: Text(hi ? 'अभी कोई स्टॉक बदलाव दर्ज नहीं है।' : 'No stock movements recorded yet.'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final qty = (row['change_qty'] as num?)?.toInt() ?? 0;
              final date = DateTime.tryParse(row['created_at'] as String? ?? '');
              return Card(child: ListTile(
                leading: CircleAvatar(backgroundColor: (qty >= 0 ? Colors.green : Colors.red).withOpacity(.10), child: Icon(qty >= 0 ? Icons.add : Icons.remove, color: qty >= 0 ? Colors.green : Colors.red)),
                title: Text(row['product_name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${row['reason']} • ${date == null ? '' : date.toLocal().toString().substring(0, 16)}'),
                trailing: Text('${qty > 0 ? '+' : ''}$qty', style: TextStyle(fontWeight: FontWeight.w900, color: qty >= 0 ? Colors.green : Colors.red, fontSize: 16)),
              ));
            },
          );
        },
      ),
    );
  }
}

class SmartInventoryAlertsScreen extends StatelessWidget {
  final bool hindi;
  const SmartInventoryAlertsScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'स्मार्ट स्टॉक अलर्ट' : 'Smart Inventory Alerts')),
      body: FutureBuilder<List<Map<String,Object?>>>(
        future: BusinessDatabase.instance.getProducts(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
          if (snap.hasError) return Center(child:Text('${snap.error}'));
          final products = snap.data ?? [];
          final out = products.where((p) => ((p['quantity'] as num?)?.toInt() ?? 0) <= 0).toList();
          final low = products.where((p) { final q=(p['quantity'] as num?)?.toInt() ?? 0; return q > 0 && q <= 5; }).toList();
          return ListView(padding:const EdgeInsets.all(16), children:[
            Row(children:[
              Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                const Icon(Icons.warning_amber_rounded,color:Colors.red), const SizedBox(height:8),
                Text('${out.length}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),
                Text(hi?'स्टॉक खत्म':'Out of stock'),
              ])))),
              const SizedBox(width:10),
              Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                const Icon(Icons.inventory_2_outlined,color:Color(0xFFD18A18)), const SizedBox(height:8),
                Text('${low.length}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),
                Text(hi?'कम स्टॉक (1–5)':'Low stock (1–5)'),
              ])))),
            ]),
            const SizedBox(height:12),
            Text(hi?'तुरंत ध्यान देने वाले प्रोडक्ट':'Products needing attention',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
            if(out.isEmpty && low.isEmpty) Padding(padding:const EdgeInsets.all(20),child:Text(hi?'अभी कोई कम स्टॉक अलर्ट नहीं है।':'No low-stock alerts right now.')),
            ...[...out,...low].map((p) {
              final q=(p['quantity'] as num?)?.toInt() ?? 0;
              final zero=q<=0;
              return Card(child:ListTile(
                leading:Icon(zero?Icons.error_outline:Icons.warning_amber_rounded,color:zero?Colors.red:Colors.orange),
                title:Text(p['name'] as String? ?? ''),
                subtitle:Text(zero?(hi?'स्टॉक उपलब्ध नहीं':'Out of stock'):(hi?'स्टॉक कम है — रीऑर्डर की जाँच करें':'Low stock — review reorder need')),
                trailing:Text('$q',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:zero?Colors.red:Colors.orange)),
              ));
            }),
            Padding(padding:const EdgeInsets.all(8),child:Text(hi?'अलर्ट की सीमा फिलहाल 5 या उससे कम यूनिट है।':'Alert threshold is currently 5 units or fewer.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))),
          ]);
        },
      ),
    );
  }
}

class CustomerPurchaseHistoryScreen extends StatefulWidget {
  final bool hindi;
  const CustomerPurchaseHistoryScreen({super.key, required this.hindi});
  @override
  State<CustomerPurchaseHistoryScreen> createState() => _CustomerPurchaseHistoryScreenState();
}
class _CustomerPurchaseHistoryScreenState extends State<CustomerPurchaseHistoryScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); data=Future.wait([BusinessDatabase.instance.getCustomers(),BusinessDatabase.instance.getInvoices()]); }
  @override
  Widget build(BuildContext context) {
    final hi=widget.hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'ग्राहक खरीद इतिहास':'Customer Purchase History')),
      body:FutureBuilder<List<dynamic>>(future:data,builder:(context,snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'रिकॉर्ड लोड नहीं हुए।':'Could not load records.'));
        final customers=snap.data![0] as List<Map<String,Object?>>;
        final invoices=snap.data![1] as List<Map<String,Object?>>;
        if(customers.isEmpty && invoices.isEmpty)return Center(child:Text(hi?'अभी कोई ग्राहक रिकॉर्ड नहीं है।':'No customer records yet.'));
        return ListView(padding:const EdgeInsets.all(12),children:[
          ...customers.map((c) {
            final name=c['name'] as String? ?? '';
            final rows=invoices.where((i)=>(i['customer'] as String? ?? '')==name).toList();
            final total=rows.fold<double>(0,(v,i)=>v+((i['amount'] as num?)?.toDouble()??0));
            final paid=rows.fold<double>(0,(v,i)=>v+((i['paid'] as num?)?.toDouble()??0));
            return Card(child:ExpansionTile(
              leading:const CircleAvatar(child:Icon(Icons.person_outline)),
              title:Text(name,style:const TextStyle(fontWeight:FontWeight.w800)),
              subtitle:Text('${rows.length} ${hi?'इनवॉइस':'invoices'} • ₹${total.toStringAsFixed(0)} ${hi?'कुल बिल':'billed'}'),
              children:[
                if(rows.isEmpty) Padding(padding:const EdgeInsets.all(12),child:Text(hi?'कोई इनवॉइस नहीं':'No invoices recorded')),
                ...rows.map((i) {
                  final amount=(i['amount'] as num?)?.toDouble()??0;
                  final received=(i['paid'] as num?)?.toDouble()??0;
                  final date=DateTime.tryParse(i['created_at'] as String? ?? '');
                  return ListTile(
                    dense:true,
                    title:Text('${i['invoice_no']} • ${i['description']}'),
                    subtitle:Text(date==null?'':date.toLocal().toString().substring(0,10)),
                    trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
                      Text('₹${amount.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w800)),
                      Text('${hi?'बाकी':'Due'} ₹${(amount-received).clamp(0,double.infinity).toStringAsFixed(0)}',style:const TextStyle(fontSize:10,color:Color(0xFFB7791F))),
                    ]),
                  );
                }),
                if(rows.isNotEmpty) Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:Align(alignment:Alignment.centerRight,child:Text('${hi?'प्राप्त':'Received'} ₹${paid.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w700,color:Color(0xFF16865A))))),
              ],
            ));
          }),
        ]);
      }),
    );
  }
}

class ProfitAnalysisScreen extends StatelessWidget {
  final bool hindi;
  const ProfitAnalysisScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'कमाई और खर्च विश्लेषण':'Profit & Expense Analysis')),
      body:FutureBuilder<List<dynamic>>(future:Future.wait([
        BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getExpenses(),
      ]),builder:(context,snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'डेटा लोड नहीं हुआ।':'Could not load business data.'));
        final invoices=snap.data![0] as List<Map<String,Object?>>;
        final purchases=snap.data![1] as List<Map<String,Object?>>;
        final expenses=snap.data![2] as List<Map<String,Object?>>;
        final billed=invoices.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final received=invoices.fold<double>(0,(v,r)=>v+((r['paid'] as num?)?.toDouble()??0));
        final purchaseCost=purchases.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final expenseCost=expenses.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final outflow=purchaseCost+expenseCost;
        final estimate=billed-outflow;
        Widget metric(String label,double value,{Color color=const Color(0xFF1769C2)})=>Card(child:ListTile(title:Text(label),trailing:Text('₹${value.toStringAsFixed(0)}',style:TextStyle(fontWeight:FontWeight.w900,color:color))));
        return ListView(padding:const EdgeInsets.all(16),children:[
          Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(hi?'दर्ज बिल − खरीद − खर्च':'Recorded bills − purchases − expenses',style:const TextStyle(color:Color(0xFF718096))),
            const SizedBox(height:8),
            Text('₹${estimate.toStringAsFixed(2)}',style:TextStyle(fontSize:30,fontWeight:FontWeight.w900,color:estimate>=0?const Color(0xFF16865A):Colors.red)),
            Text(hi?'सरल अनुमान (प्रमाणित शुद्ध लाभ नहीं)':'Simple estimate (not certified net profit)',style:const TextStyle(fontSize:11,color:Color(0xFF718096))),
          ]))),
          const SizedBox(height:10),
          metric(hi?'कुल इनवॉइस बिल':'Total invoiced',billed),
          metric(hi?'इनवॉइस से प्राप्त':'Received against invoices',received,color:const Color(0xFF16865A)),
          metric(hi?'कुल खरीद':'Recorded purchases',purchaseCost,color:const Color(0xFFD18A18)),
          metric(hi?'अन्य दर्ज खर्च':'Other recorded expenses',expenseCost,color:Colors.red),
          metric(hi?'कुल दर्ज आउटफ्लो':'Total recorded outflow',outflow,color:Colors.red),
          Padding(padding:const EdgeInsets.all(8),child:Text(hi?'महत्वपूर्ण: यह केवल दर्ज इनवॉइस, खरीद और खर्च का सरल अंतर है। इसमें स्टॉक की वास्तविक लागत, बकाया वसूली, वेतन, टैक्स, रिटर्न और अन्य लागतें पूरी तरह शामिल नहीं हो सकतीं। इसे वास्तविक शुद्ध लाभ न मानें।':'Important: This is only the difference between recorded invoices, purchases and expenses. It may not fully include actual cost of goods sold, unpaid collections, salaries, taxes, returns or other costs. Do not treat it as actual net profit.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))),
        ]);
      }),
    );
  }
}


class InvoiceDueAgingScreen extends StatelessWidget {
  final bool hindi;
  const InvoiceDueAgingScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'इनवॉइस बकाया अवधि':'Invoice Due Aging')),
      body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load invoices'));
        final now=DateTime.now();
        final groups=<String,List<Map<String,Object?>>>{'0-7 days':[],'8-30 days':[],'31-60 days':[],'60+ days':[]};
        for(final row in snap.data??[]){
          final amount=(row['amount'] as num?)?.toDouble()??0;
          final paid=(row['paid'] as num?)?.toDouble()??0;
          final due=(amount-paid).clamp(0,double.infinity).toDouble();
          if(due<=0)continue;
          final date=DateTime.tryParse(row['created_at'] as String? ?? '');
          final age=date==null?0:now.difference(date).inDays.clamp(0,99999);
          final key=age<=7?'0-7 days':age<=30?'8-30 days':age<=60?'31-60 days':'60+ days';
          groups[key]!.add(row);
        }
        String label(String key)=>hi?({'0-7 days':'0–7 दिन','8-30 days':'8–30 दिन','31-60 days':'31–60 दिन','60+ days':'60+ दिन'}[key]??key):key;
        return ListView(padding:const EdgeInsets.all(12),children:[
          Card(child:Padding(padding:const EdgeInsets.all(14),child:Text(hi?'इनवॉइस की उम्र के आधार पर बकाया देखें। तारीख उपलब्ध न होने पर रिकॉर्ड 0–7 दिन समूह में दिखेगा।':'Review outstanding invoices by age. Records without a valid date are placed in the 0–7 day group.',style:const TextStyle(fontSize:12,color:Color(0xFF718096))))),
          ...groups.entries.map((entry){
            final rows=entry.value;
            final total=rows.fold<double>(0,(sum,r)=>sum+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)).clamp(0,double.infinity).toDouble());
            return Card(child:ExpansionTile(
              leading:const Icon(Icons.schedule,color:Color(0xFF1769C2)),
              title:Text(label(entry.key),style:const TextStyle(fontWeight:FontWeight.w800)),
              subtitle:Text('${rows.length} ${hi?'इनवॉइस':'invoices'}'),
              trailing:Text('₹${total.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFB7791F))),
              children:rows.map((r){
                final amount=(r['amount'] as num?)?.toDouble()??0;
                final paid=(r['paid'] as num?)?.toDouble()??0;
                return ListTile(title:Text('${r['customer']} • ${r['invoice_no']}'),subtitle:Text(r['created_at'] as String? ?? ''),trailing:Text('₹${(amount-paid).clamp(0,double.infinity).toStringAsFixed(0)}'));
              }).toList(),
            ));
          }),
        ]);
      }),
    );
  }
}

class SupplierPurchaseHistoryScreen extends StatelessWidget {
  final bool hindi;
  const SupplierPurchaseHistoryScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'सप्लायर खरीद इतिहास':'Supplier Purchase History')),
      body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getSuppliers(),BusinessDatabase.instance.getPurchases()]),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load supplier history'));
        final suppliers=snap.data![0] as List<Map<String,Object?>>;
        final purchases=snap.data![1] as List<Map<String,Object?>>;
        final names=<String>{...suppliers.map((r)=>(r['name'] as String? ?? '').trim()),...purchases.map((r)=>(r['supplier'] as String? ?? '').trim())}..removeWhere((v)=>v.isEmpty);
        if(names.isEmpty)return Center(child:Text(hi?'अभी सप्लायर खरीद रिकॉर्ड नहीं हैं':'No supplier purchase records yet'));
        final sortedNames=names.toList()..sort((a,b)=>a.toLowerCase().compareTo(b.toLowerCase()));
        return ListView(padding:const EdgeInsets.all(12),children:sortedNames.map((name){
          final rows=purchases.where((r)=>(r['supplier'] as String? ?? '').trim()==name).toList();
          final total=rows.fold<double>(0,(sum,r)=>sum+((r['amount'] as num?)?.toDouble()??0));
          return Card(child:ExpansionTile(leading:const Icon(Icons.local_shipping_outlined),title:Text(name,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${rows.length} ${hi?'खरीद रिकॉर्ड':'purchase records'}'),trailing:Text('₹${total.toStringAsFixed(0)}'),children:rows.map((r)=>ListTile(title:Text(r['title'] as String? ?? ''),subtitle:Text('${r['quantity']} • ${r['created_at']}'),trailing:Text('₹${((r['amount'] as num?)?.toDouble()??0).toStringAsFixed(0)}'))).toList()));
        }).toList());
      }),
    );
  }
}

class ExpenseCategorySummaryScreen extends StatelessWidget {
  final bool hindi;
  const ExpenseCategorySummaryScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'खर्च कैटेगरी सारांश':'Expense Category Summary')),
      body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getExpenses(),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load expenses'));
        final rows=snap.data??[];
        final totals=<String,double>{};
        for(final r in rows){final category=(r['category'] as String? ?? '').trim();final key=category.isEmpty?(hi?'अन्य':'Other'):category;totals[key]=(totals[key]??0)+((r['amount'] as num?)?.toDouble()??0);}
        final sorted=totals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
        final grand=sorted.fold<double>(0,(sum,e)=>sum+e.value);
        if(sorted.isEmpty)return Center(child:Text(hi?'अभी खर्च रिकॉर्ड नहीं हैं':'No expenses recorded yet'));
        return ListView(padding:const EdgeInsets.all(12),children:[
          Card(child:ListTile(title:Text(hi?'कुल दर्ज खर्च':'Total recorded expenses'),trailing:Text('₹${grand.toStringAsFixed(2)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900)))),
          ...sorted.map((e){final pct=grand<=0?0.0:e.value/grand;return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(e.key,style:const TextStyle(fontWeight:FontWeight.w800))),Text('₹${e.value.toStringAsFixed(2)}')]),const SizedBox(height:8),LinearProgressIndicator(value:pct),const SizedBox(height:4),Text('${(pct*100).toStringAsFixed(1)}% • ${rows.where((r)=>(r['category'] as String? ?? '').trim()==e.key).length} ${hi?'रिकॉर्ड':'records'}',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))])));}),
        ]);
      }),
    );
  }
}

class SuppliersScreen extends StatefulWidget {
  final bool hindi;
  const SuppliersScreen({super.key, required this.hindi});
  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  late Future<List<Map<String, Object?>>> suppliers;
  @override
  void initState() { super.initState(); suppliers = BusinessDatabase.instance.getSuppliers(); }
  void reload() => setState(() => suppliers = BusinessDatabase.instance.getSuppliers());

  Future<void> addSupplier() async {
    final name = TextEditingController(); final phone = TextEditingController(); final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'सप्लायर जोड़ें' : 'Add supplier'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'सप्लायर का नाम' : 'Supplier name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर' : 'Phone number')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () { if (name.text.trim().isNotEmpty) Navigator.pop(ctx, true); }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) { await BusinessDatabase.instance.addSupplier(name.text, phone.text); reload(); }
    name.dispose(); phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'सप्लायर' : 'Suppliers')),
      body: FutureBuilder<List<Map<String, Object?>>>(future: suppliers, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        return rows.isEmpty ? Center(child: Text(hi ? 'अभी कोई सप्लायर नहीं है।' : 'No suppliers yet.')) : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, i) {
          final r = rows[i];
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.local_shipping_outlined)),
            title: Text(r['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text((r['phone'] as String?)?.isNotEmpty == true ? r['phone'] as String : (hi ? 'फोन नंबर नहीं जोड़ा' : 'No phone added')),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierStatementScreen(hindi: hi, supplier: r['name'] as String))),
            trailing: const Icon(Icons.chevron_right),
          ));
        });
      }),
      floatingActionButton: FloatingActionButton.extended(onPressed: addSupplier, icon: const Icon(Icons.add), label: Text(hi ? 'सप्लायर जोड़ें' : 'Add supplier')),
    );
  }
}

class LedgerScreen extends StatefulWidget {
  final bool hindi;
  final String mode;
  const LedgerScreen({super.key, required this.hindi, required this.mode});
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  late Future<List<Map<String, Object?>>> records;
  bool get purchase => widget.mode == 'purchase';
  @override
  void initState() { super.initState(); reload(); }
  void reload() => setState(() => records = purchase ? BusinessDatabase.instance.getPurchases() : BusinessDatabase.instance.getExpenses());

  Future<void> addRecord() async {
    final title = TextEditingController(); final category = TextEditingController(); final supplier = TextEditingController();
    final quantity = TextEditingController(text: '1'); final amount = TextEditingController();
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(purchase ? (hi ? 'खरीद दर्ज करें' : 'Record purchase') : (hi ? 'खर्च दर्ज करें' : 'Add expense')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: InputDecoration(labelText: purchase ? (hi ? 'प्रोडक्ट/विवरण' : 'Product/description') : (hi ? 'खर्च का विवरण' : 'Expense description'))),
        if (purchase) ...[
          TextField(controller: supplier, decoration: InputDecoration(labelText: hi ? 'सप्लायर' : 'Supplier')),
          TextField(controller: quantity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'मात्रा' : 'Quantity')),
        ] else TextField(controller: category, decoration: InputDecoration(labelText: hi ? 'कैटेगरी' : 'Category')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'कुल रकम (₹)' : 'Total amount (₹)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final a = double.tryParse(amount.text.trim()) ?? 0;
          final q = int.tryParse(quantity.text.trim()) ?? 0;
          if (title.text.trim().isNotEmpty && a > 0 && (!purchase || q > 0)) Navigator.pop(ctx, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) {
      final a = double.parse(amount.text.trim());
      if (purchase) {
        await BusinessDatabase.instance.addPurchase(title.text, supplier.text, int.parse(quantity.text.trim()), a);
      } else {
        await BusinessDatabase.instance.addExpense(title.text, category.text.trim().isEmpty ? (hi ? 'अन्य' : 'Other') : category.text, a);
      }
      reload();
    }
    title.dispose(); category.dispose(); supplier.dispose(); quantity.dispose(); amount.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(purchase ? (hi ? 'खरीदारी' : 'Purchases') : (hi ? 'खर्च' : 'Expenses'))),
      body: FutureBuilder<List<Map<String, Object?>>>(future: records, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        final total = rows.fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
        return Column(children: [
          Card(margin: const EdgeInsets.all(14), child: ListTile(
            leading: Icon(purchase ? Icons.shopping_bag_outlined : Icons.money_off_csred_outlined, color: const Color(0xFF1769C2), size: 30),
            title: Text(hi ? 'कुल रकम' : 'Total amount'),
            subtitle: Text('${rows.length} ${hi ? 'रिकॉर्ड' : 'records'}'),
            trailing: Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF1769C2))),
          )),
          Expanded(child: rows.isEmpty ? Center(child: Text(purchase ? (hi ? 'अभी खरीद रिकॉर्ड नहीं है।' : 'No purchases yet.') : (hi ? 'अभी खर्च रिकॉर्ड नहीं है।' : 'No expenses yet.'))) : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, i) {
            final r = rows[i];
            final detail = purchase ? '${r['supplier'] ?? ''} • Qty: ${r['quantity']}' : (r['category'] as String);
            return Card(child: ListTile(
              leading: CircleAvatar(child: Icon(purchase ? Icons.shopping_bag_outlined : Icons.receipt_long_outlined)),
              title: Text(r['title'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(detail),
              trailing: Text('₹${(r['amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            ));
          })),
        ]);
      }),
      floatingActionButton: FloatingActionButton.extended(onPressed: addRecord, icon: const Icon(Icons.add), label: Text(purchase ? (hi ? 'खरीद जोड़ें' : 'Add purchase') : (hi ? 'खर्च जोड़ें' : 'Add expense'))),
    );
  }
}



class BusinessProfileScreen extends StatefulWidget {
  final bool hindi;
  const BusinessProfileScreen({super.key, required this.hindi});
  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}
class _BusinessProfileScreenState extends State<BusinessProfileScreen> {
  final name = TextEditingController(), type = TextEditingController(), phone = TextEditingController(), email = TextEditingController(), address = TextEditingController(), gstin = TextEditingController();
  bool loading = true, saving = false;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final row = await BusinessDatabase.instance.getBusinessProfile();
    if (row != null) {
      name.text = row['name'] as String? ?? ''; type.text = row['type'] as String? ?? '';
      phone.text = row['phone'] as String? ?? ''; email.text = row['email'] as String? ?? '';
      address.text = row['address'] as String? ?? ''; gstin.text = row['gstin'] as String? ?? '';
    }
    if (mounted) setState(() => loading = false);
  }
  @override
  void dispose() { name.dispose(); type.dispose(); phone.dispose(); email.dispose(); address.dispose(); gstin.dispose(); super.dispose(); }
  Future<void> _save() async {
    if (name.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.hindi ? 'बिजनेस का नाम लिखें।' : 'Enter your business name.'))); return; }
    setState(() => saving = true);
    await BusinessDatabase.instance.saveBusinessProfile(name: name.text, type: type.text, phone: phone.text, email: email.text, address: address.text, gstin: gstin.text);
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.hindi ? 'बिजनेस प्रोफाइल सेव हो गई।' : 'Business profile saved.')));
  }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'बिजनेस प्रोफाइल' : 'Business Profile')),
      body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(18), children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFF1769C2).withOpacity(.08), borderRadius: BorderRadius.circular(20)), child: Column(children: [
          const Icon(Icons.storefront_rounded, size: 42, color: Color(0xFF1769C2)), const SizedBox(height: 8),
          Text(hi ? 'अपने कारोबार की जानकारी भरें' : 'Add your business details', style: const TextStyle(fontWeight: FontWeight.w800)),
          Text(hi ? 'यह जानकारी आपके बिजनेस रिकॉर्ड के लिए सेव होगी।' : 'These details are saved locally for your business records.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF718096))),
        ])),
        const SizedBox(height: 16),
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'बिजनेस का नाम *' : 'Business name *', prefixIcon: const Icon(Icons.store))),
        const SizedBox(height: 10), DropdownButtonFormField<String>(
          value: type.text.isEmpty ? null : (['Retail / दुकान','Wholesale / थोक','Manufacturing / निर्माण','Service / सेवा','Restaurant / Food','E-commerce / Online','Freelancer / Professional','Distributor / सप्लायर','Other / अन्य'].contains(type.text) ? type.text : 'Other / अन्य'),
          decoration: InputDecoration(labelText: hi ? 'बिजनेस का प्रकार' : 'Business type', prefixIcon: const Icon(Icons.category_outlined)),
          items: ['Retail / दुकान','Wholesale / थोक','Manufacturing / निर्माण','Service / सेवा','Restaurant / Food','E-commerce / Online','Freelancer / Professional','Distributor / सप्लायर','Other / अन्य'].map((v)=>DropdownMenuItem<String>(value:v,child:Text(v))).toList(),
          onChanged: (v) { type.text = v == 'Other / अन्य' ? '' : (v ?? ''); },
        ),
        const SizedBox(height: 8),
        TextField(controller: type, decoration: InputDecoration(labelText: hi ? 'कस्टम प्रकार (यदि Other चुना है)' : 'Custom type (if Other selected)', prefixIcon: const Icon(Icons.edit_outlined))),
        const SizedBox(height: 10), TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'बिजनेस मोबाइल' : 'Business phone', prefixIcon: const Icon(Icons.phone_outlined))),
        const SizedBox(height: 10), TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
        const SizedBox(height: 10), TextField(controller: address, maxLines: 2, decoration: InputDecoration(labelText: hi ? 'पता' : 'Address', prefixIcon: const Icon(Icons.location_on_outlined))),
        const SizedBox(height: 10), TextField(controller: gstin, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'GSTIN (optional)', prefixIcon: Icon(Icons.receipt_long_outlined))),
        const SizedBox(height: 18),
        FilledButton.icon(onPressed: saving ? null : _save, icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined), label: Text(hi ? 'प्रोफाइल सेव करें' : 'Save profile')),
      ]));
  }
}

class EmployeeManagementScreen extends StatefulWidget {
  final bool hindi;
  const EmployeeManagementScreen({super.key, required this.hindi});
  @override
  State<EmployeeManagementScreen> createState() => _EmployeeManagementScreenState();
}
class _EmployeeManagementScreenState extends State<EmployeeManagementScreen> {
  late Future<List<Map<String, Object?>>> employees;
  late Future<List<Map<String, Object?>>> salaries;
  late Future<List<Map<String, Object?>>> attendance;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() {
    employees = BusinessDatabase.instance.getEmployees();
    salaries = BusinessDatabase.instance.getSalaryRecords();
    attendance = BusinessDatabase.instance.getAttendance();
  }
  Future<void> _addEmployee() async {
    final name = TextEditingController(), role = TextEditingController(), phone = TextEditingController(), pay = TextEditingController(text: '0');
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'कर्मचारी जोड़ें' : 'Add employee'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'नाम' : 'Name')),
        TextField(controller: role, decoration: InputDecoration(labelText: hi ? 'पद / काम' : 'Role')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल (वैकल्पिक)' : 'Phone (optional)')),
        TextField(controller: pay, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'मासिक वेतन ₹' : 'Monthly salary ₹')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final v = double.tryParse(pay.text.trim());
        if (name.text.trim().isNotEmpty && v != null && v >= 0) Navigator.pop(ctx, true);
      }, child: Text(hi ? 'सेव करें' : 'Save'))],
    ));
    if (ok == true) await BusinessDatabase.instance.addEmployee(name.text, role.text, phone.text, double.parse(pay.text.trim()));
    name.dispose(); role.dispose(); phone.dispose(); pay.dispose();
    if (mounted) setState(_reload);
  }

  Future<void> _editEmployee(Map<String, Object?> e) async {
    final name = TextEditingController(text: e['name'] as String? ?? '');
    final role = TextEditingController(text: e['role'] as String? ?? '');
    final phone = TextEditingController(text: e['phone'] as String? ?? '');
    final pay = TextEditingController(text: (e['monthly_salary'] as num? ?? 0).toString());
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'कर्मचारी जानकारी बदलें' : 'Edit employee'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'नाम' : 'Name')),
        TextField(controller: role, decoration: InputDecoration(labelText: hi ? 'पद / काम' : 'Role')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल' : 'Phone')),
        TextField(controller: pay, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'मासिक वेतन ₹' : 'Monthly salary ₹')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () { final v=double.tryParse(pay.text); if(name.text.trim().isNotEmpty && v!=null && v>=0) Navigator.pop(ctx,true); }, child: Text(hi ? 'सेव' : 'Save'))],
    ));
    if (ok == true) await BusinessDatabase.instance.updateEmployee(e['id'] as int,name.text,role.text,phone.text,double.parse(pay.text));
    name.dispose(); role.dispose(); phone.dispose(); pay.dispose();
    if (mounted) setState(_reload);
  }
  Future<void> _deleteEmployee(Map<String, Object?> e) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(widget.hindi ? 'कर्मचारी हटाएँ?' : 'Delete employee?'),
      content: Text(widget.hindi ? 'पुराने सैलरी और उपस्थिति रिकॉर्ड बने रहेंगे।' : 'Existing salary and attendance history will be kept.'),
      actions: [TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(widget.hindi?'रद्द':'Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(widget.hindi?'हटाएँ':'Delete'))],
    ));
    if (ok == true) await BusinessDatabase.instance.deleteEmployee(e['id'] as int);
    if (mounted) setState(_reload);
  }
  Future<void> _recordSalary(Map<String, Object?> e) async {
    final amount = TextEditingController(text: (e['monthly_salary'] as num? ?? 0).toString());
    final month = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 7));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(widget.hindi ? 'सैलरी पेमेंट दर्ज करें' : 'Record salary payment'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: widget.hindi ? 'भुगतान रकम ₹' : 'Paid amount ₹')),
        TextField(controller: month, decoration: InputDecoration(labelText: widget.hindi ? 'महीना (YYYY-MM)' : 'Month (YYYY-MM)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.hindi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final v = double.tryParse(amount.text.trim());
        if (v != null && v > 0 && RegExp(r'^\d{4}-\d{2}$').hasMatch(month.text.trim())) Navigator.pop(ctx, true);
      }, child: Text(widget.hindi ? 'सेव करें' : 'Save'))],
    ));
    if (ok == true) await BusinessDatabase.instance.recordSalary(e['id'] as int, e['name'] as String, double.parse(amount.text.trim()), month.text.trim());
    amount.dispose(); month.dispose();
    if (mounted) setState(_reload);
  }
  Future<void> _markAttendance(Map<String, Object?> e) async {
    String status = 'Present';
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
      title: Text(hi ? 'आज की उपस्थिति' : 'Mark attendance'),
      content: DropdownButtonFormField<String>(
        value: status,
        items: [DropdownMenuItem(value: 'Present', child: Text(hi ? 'उपस्थित' : 'Present')), DropdownMenuItem(value: 'Absent', child: Text(hi ? 'अनुपस्थित' : 'Absent')), DropdownMenuItem(value: 'Leave', child: Text(hi ? 'छुट्टी' : 'Leave'))],
        onChanged: (v) => update(() => status = v ?? 'Present'),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(hi ? 'सेव करें' : 'Save'))],
    )));
    if (ok == true) await BusinessDatabase.instance.markAttendance(e['id'] as int, e['name'] as String, DateTime.now().toIso8601String().substring(0, 10), status);
    if (mounted) setState(_reload);
  }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return DefaultTabController(length: 3, child: Scaffold(
      appBar: AppBar(title: Text(hi ? 'कर्मचारी प्रबंधन' : 'Employee Management'), bottom: TabBar(tabs: [
        Tab(text: hi ? 'कर्मचारी' : 'Staff'), Tab(text: hi ? 'सैलरी' : 'Salary'), Tab(text: hi ? 'उपस्थिति' : 'Attendance'),
      ])),
      body: TabBarView(children: [
        FutureBuilder<List<Map<String, Object?>>>(future: employees, builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(12), child: FilledButton.icon(onPressed: _addEmployee, icon: const Icon(Icons.person_add_alt_1), label: Text(hi ? 'कर्मचारी जोड़ें' : 'Add employee'))),
            if (rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी कर्मचारी नहीं जोड़े गए।' : 'No employees added yet.'))),
            ...rows.map((e) => Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
              title: Text(e['name'] as String),
              subtitle: Text('${e['role'] ?? ''} • ₹${(e['monthly_salary'] as num).toStringAsFixed(0)} / month'),
              trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'salary') _recordSalary(e); if (v == 'attendance') _markAttendance(e); if (v == 'edit') _editEmployee(e); if (v == 'delete') _deleteEmployee(e); }, itemBuilder: (_) => [
                PopupMenuItem(value: 'salary', child: Text(hi ? 'सैलरी दर्ज करें' : 'Record salary')),
                PopupMenuItem(value: 'attendance', child: Text(hi ? 'उपस्थिति दर्ज करें' : 'Mark attendance')),
                PopupMenuItem(value: 'edit', child: Text(hi ? 'कर्मचारी एडिट करें' : 'Edit employee')),
                PopupMenuItem(value: 'delete', child: Text(hi ? 'कर्मचारी हटाएँ' : 'Delete employee')),
              ]),
            ))),
          ]);
        }),
        FutureBuilder<List<Map<String, Object?>>>(future: salaries, builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(padding: const EdgeInsets.all(12), children: [
            if (rows.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी सैलरी रिकॉर्ड नहीं है। कर्मचारी टैब से दर्ज करें।' : 'No salary records yet. Add one from the Staff tab.')),
            ...rows.map((r) => Card(child: ListTile(leading: const Icon(Icons.payments_outlined), title: Text(r['employee_name'] as String), subtitle: Text('${r['month']} • ${r['paid_at']}'), trailing: Text('₹${(r['amount'] as num).toStringAsFixed(2)}')))),
          ]);
        }),
        FutureBuilder<List<Map<String, Object?>>>(future: attendance, builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(padding: const EdgeInsets.all(12), children: [
            if (rows.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी उपस्थिति रिकॉर्ड नहीं है। कर्मचारी टैब से दर्ज करें।' : 'No attendance records yet. Mark one from the Staff tab.')),
            ...rows.map((r) => Card(child: ListTile(leading: Icon(r['status'] == 'Present' ? Icons.check_circle_outline : Icons.event_busy_outlined), title: Text(r['employee_name'] as String), subtitle: Text(r['day'] as String), trailing: Text(r['status'] as String)))),
          ]);
        }),
      ]),
    ));
  }
}



class SupplierStatementScreen extends StatefulWidget {
  final bool hindi;
  final String supplier;
  const SupplierStatementScreen({super.key, required this.hindi, required this.supplier});
  @override
  State<SupplierStatementScreen> createState() => _SupplierStatementScreenState();
}
class _SupplierStatementScreenState extends State<SupplierStatementScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState(){super.initState();reload();}
  void reload(){data=Future.wait([BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getSupplierPayments(widget.supplier)]);}
  Future<void> addPayment() async {
    final amount=TextEditingController(),note=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(
      title:Text(widget.hindi?'सप्लायर भुगतान दर्ज करें':'Record supplier payment'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:widget.hindi?'भुगतान राशि ₹':'Payment amount ₹')),
        TextField(controller:note,decoration:InputDecoration(labelText:widget.hindi?'नोट (वैकल्पिक)':'Note (optional)')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:Text(widget.hindi?'रद्द':'Cancel')),FilledButton(onPressed:(){final v=double.tryParse(amount.text);if(v!=null&&v>0)Navigator.pop(d,true);},child:Text(widget.hindi?'सेव':'Save'))],
    ));
    if(ok==true) await BusinessDatabase.instance.addSupplierPayment(widget.supplier,double.parse(amount.text),note.text);
    amount.dispose();note.dispose();if(mounted)setState(reload);
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.hindi?'सप्लायर स्टेटमेंट':'Supplier statement')),
    floatingActionButton:FloatingActionButton.extended(onPressed:addPayment,icon:const Icon(Icons.payments_outlined),label:Text(widget.hindi?'भुगतान जोड़ें':'Add payment')),
    body:FutureBuilder<List<dynamic>>(future:data,builder:(context,snap){
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      final allPurchases=snap.data![0] as List<Map<String,Object?>>, payments=snap.data![1] as List<Map<String,Object?>>;
      final purchases=allPurchases.where((r)=>(r['supplier'] as String? ?? '').trim().toLowerCase()==widget.supplier.trim().toLowerCase()).toList();
      final bought=purchases.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
      final paid=payments.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
      return ListView(padding:const EdgeInsets.all(14),children:[
        Card(child:Padding(padding:const EdgeInsets.all(16),child:Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[
          _supplierSum(widget.hindi?'खरीद':'Purchases',bought),_supplierSum(widget.hindi?'भुगतान':'Paid',paid),_supplierSum(widget.hindi?'बाकी':'Payable',bought-paid),
        ]))),
        const SizedBox(height:10),
        Text(widget.hindi?'खरीद रिकॉर्ड':'Purchase records',style:const TextStyle(fontWeight:FontWeight.bold)),
        ...purchases.map((r)=>Card(child:ListTile(title:Text(r['title'] as String),subtitle:Text(r['created_at'] as String),trailing:Text('₹${(r['amount'] as num).toStringAsFixed(2)}')))),
        Text(widget.hindi?'भुगतान इतिहास':'Payment history',style:const TextStyle(fontWeight:FontWeight.bold)),
        ...payments.map((r)=>Card(child:ListTile(leading:const Icon(Icons.payments_outlined),title:Text('₹${(r['amount'] as num).toStringAsFixed(2)}'),subtitle:Text('${r['paid_at']} • ${r['note'] ?? ''}')))),
      ]);
    }),
  );
  Widget _supplierSum(String label,double value)=>Column(children:[Text(label,style:const TextStyle(color:Colors.grey,fontSize:11)),Text('₹${value.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15))]);
}

class InvoiceCenterScreen extends StatefulWidget {
  final bool hindi;
  final String? customer;
  final bool dueOnly;
  const InvoiceCenterScreen({super.key, required this.hindi, this.customer, this.dueOnly = false});
  @override
  State<InvoiceCenterScreen> createState() => _InvoiceCenterScreenState();
}

class _InvoiceCenterScreenState extends State<InvoiceCenterScreen> {
  late Future<List<Map<String, Object?>>> invoices;
  @override
  void initState() { super.initState(); reload(); }
  void reload() => invoices = BusinessDatabase.instance.getInvoices(customer: widget.customer);
  Future<void> addInvoice() async {
    final no = TextEditingController(text: 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final customer = TextEditingController(text: widget.customer ?? '');
    final phone = TextEditingController();
    final item = TextEditingController();
    final quantity = TextEditingController(text: '1');
    final rate = TextEditingController();
    final paid = TextEditingController(text: '0');
    final discount = TextEditingController(text: '0');
    final tax = TextEditingController(text: '0');
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(hi ? 'नया बिल बनाएँ' : 'Create new bill'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: no, decoration: InputDecoration(labelText: hi ? 'इनवॉइस नंबर' : 'Invoice number')),
        TextField(controller: customer, decoration: InputDecoration(labelText: hi ? 'ग्राहक का नाम' : 'Customer name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)')),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: Text(hi ? 'आइटम की जानकारी' : 'Item details', style: const TextStyle(fontWeight: FontWeight.bold))),
        TextField(controller: item, decoration: InputDecoration(labelText: hi ? 'प्रोडक्ट / सर्विस का नाम' : 'Product / service name')),
        TextField(controller: quantity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'क्वांटिटी' : 'Quantity')),
        TextField(controller: rate, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'एक आइटम की कीमत ₹' : 'Price per item ₹')),
        TextField(controller: discount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'डिस्काउंट %' : 'Discount %')),
        TextField(controller: tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'GST / टैक्स %' : 'GST / tax %')),
        TextField(controller: paid, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'अभी प्राप्त राशि ₹' : 'Amount received now ₹')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द' : 'Cancel')),
        FilledButton(onPressed: () {
          final q = int.tryParse(quantity.text) ?? 0;
          final unit = double.tryParse(rate.text) ?? 0;
          final received = double.tryParse(paid.text) ?? -1;
          final disc = double.tryParse(discount.text) ?? -1;
          final taxRate = double.tryParse(tax.text) ?? -1;
          final subtotal = q * unit;
          final total = subtotal * (1 - disc / 100) * (1 + taxRate / 100);
          if (no.text.trim().isEmpty || customer.text.trim().isEmpty || item.text.trim().isEmpty ||
              q <= 0 || unit <= 0 || disc < 0 || disc > 100 || taxRate < 0 || taxRate > 100 ||
              received < 0 || received > total || phone.text.trim().isNotEmpty && phone.text.trim().length < 10) return;
          Navigator.pop(d, true);
        }, child: Text(hi ? 'बिल सेव करें' : 'Save bill')),
      ],
    ));
    if (ok == true) {
      final q = int.parse(quantity.text);
      final unit = double.parse(rate.text);
      final subtotal = q * unit;
      final disc = double.parse(discount.text);
      final taxRate = double.parse(tax.text);
      final discountAmount = subtotal * disc / 100;
      final taxable = subtotal - discountAmount;
      final taxAmount = taxable * taxRate / 100;
      final total = taxable + taxAmount;
      final description = '${item.text.trim()} × $q @ ₹${unit.toStringAsFixed(2)}';
      await BusinessDatabase.instance.addInvoice(no.text, customer.text, description, total, double.parse(paid.text),
        phone: phone.text, discount: discountAmount, taxRate: taxRate, taxAmount: taxAmount);
      if (mounted) setState(reload);
    }
    no.dispose(); customer.dispose(); phone.dispose(); item.dispose(); quantity.dispose();
    rate.dispose(); paid.dispose(); discount.dispose(); tax.dispose();
  }
  Future<void> shareInvoicePdf(Map<String, Object?> row) async {
    final profile = await BusinessDatabase.instance.getBusinessProfile();
    final total = (row['amount'] as num).toDouble();
    final received = (row['paid'] as num).toDouble();
    final due = total - received;
    final pdf = pw.Document();
    final businessName = (profile?['name'] as String?)?.trim();
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text((businessName == null || businessName.isEmpty) ? 'BHARAT BUSINESS SAATHI' : businessName,
            style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
          if ((profile?['address'] as String?)?.trim().isNotEmpty == true)
            pw.Text(profile!['address'] as String),
          if ((profile?['phone'] as String?)?.trim().isNotEmpty == true)
            pw.Text('Phone: ${profile!['phone']}'),
          if ((profile?['gstin'] as String?)?.trim().isNotEmpty == true)
            pw.Text('GSTIN: ${profile!['gstin']}'),
          pw.SizedBox(height: 22),
          pw.Text('INVOICE', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('Invoice No: ${row['invoice_no']}'),
          pw.Text('Date: ${row['created_at']}'),
          pw.SizedBox(height: 12),
          pw.Text('Bill To: ${row['customer']}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          if ((row['phone'] as String?)?.isNotEmpty == true) pw.Text('Mobile: ${row['phone']}'),
          pw.SizedBox(height: 18),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColor.fromHex('#B8C5D3')),
            columnWidths: {0: const pw.FlexColumnWidth(4), 1: const pw.FlexColumnWidth(1.5)},
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFEAF2FA)),
                children: [
                  pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                  pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('Amount', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                ]),
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('${row['description']}')),
                pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('Rs. ${total.toStringAsFixed(2)}')),
              ]),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Align(alignment: pw.Alignment.centerRight, child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('Invoice Total: Rs. ${total.toStringAsFixed(2)}'),
              pw.Text('Received: Rs. ${received.toStringAsFixed(2)}'),
              pw.Text('Balance Due: Rs. ${due.toStringAsFixed(2)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
              pw.SizedBox(height: 8),
              pw.Text('Payment Status: ${due <= 0 ? 'PAID' : received > 0 ? 'PARTIALLY PAID' : 'UNPAID'}'),
            ],
          )),
          pw.Spacer(),
          pw.Divider(),
          pw.Text('Generated using Bharat Business Saathi', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromInt(0xFF808080))),
        ],
      ),
    ));
    await Printing.sharePdf(bytes: await pdf.save(), filename: 'Invoice_${row['invoice_no']}.pdf');
  }

  void showInvoiceDetails(Map<String, Object?> row) {
    final total = (row['amount'] as num).toDouble();
    final received = (row['paid'] as num).toDouble();
    final due = total - received;
    final hi = widget.hindi;
    showDialog<void>(context: context, builder: (d) => AlertDialog(
      title: Text('${hi ? 'बिल विवरण' : 'Invoice details'} • ${row['invoice_no']}'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${hi ? 'ग्राहक' : 'Customer'}: ${row['customer']}'),
        if ((row['phone'] as String?)?.isNotEmpty == true) Text('${hi ? 'मोबाइल' : 'Mobile'}: ${row['phone']}'),
        const SizedBox(height: 8),
        Text('${hi ? 'आइटम' : 'Item'}: ${row['description']}'),
        const Divider(),
        Text('${hi ? 'कुल बिल' : 'Bill total'}: ₹${total.toStringAsFixed(2)}'),
        Text('${hi ? 'प्राप्त' : 'Received'}: ₹${received.toStringAsFixed(2)}'),
        Text('${hi ? 'बाकी' : 'Due'}: ₹${due.toStringAsFixed(2)}'),
        const SizedBox(height: 8),
        Text(due <= 0 ? (hi ? 'स्थिति: पूरा भुगतान' : 'Status: Paid') : received > 0 ? (hi ? 'स्थिति: आंशिक भुगतान' : 'Status: Partially paid') : (hi ? 'स्थिति: भुगतान बाकी' : 'Status: Unpaid'),
          style: TextStyle(fontWeight: FontWeight.bold, color: due <= 0 ? Colors.green : Colors.orange)),
      ]),
      actions: [
        TextButton.icon(onPressed: () async { Navigator.pop(d); await shareInvoicePdf(row); }, icon: const Icon(Icons.picture_as_pdf_outlined), label: Text(hi ? 'PDF शेयर करें' : 'Share PDF')),
        FilledButton(onPressed: () => Navigator.pop(d), child: Text(hi ? 'बंद करें' : 'Close')),
      ],
    ));
  }
  Future<void> markPaid(Map<String, Object?> row) async {
    final total = (row['amount'] as num).toDouble();
    final controller = TextEditingController(text: total.toStringAsFixed(0));
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(widget.hindi ? 'प्राप्त भुगतान अपडेट करें' : 'Update received payment'),
      content: TextField(controller: controller, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.hindi ? 'कुल प्राप्त राशि ₹' : 'Total received ₹')),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text(widget.hindi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final v = double.tryParse(controller.text) ?? -1;
        if (v < 0 || v > total) return;
        Navigator.pop(d, true);
      }, child: Text(widget.hindi ? 'अपडेट' : 'Update'))],
    ));
    if (ok == true) {
      await BusinessDatabase.instance.updateInvoicePaid(row['id'] as int, double.parse(controller.text));
      if (mounted) setState(reload);
    }
    controller.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(widget.dueOnly ? (hi ? 'पेमेंट बाकी' : 'Payments due') : widget.customer == null ? (hi ? 'बिलिंग और इनवॉइस' : 'Billing & Invoices') : (hi ? 'ग्राहक स्टेटमेंट' : 'Customer statement'))),
      floatingActionButton: widget.customer == null && !widget.dueOnly ? FloatingActionButton.extended(onPressed: addInvoice, icon: const Icon(Icons.add), label: Text(hi ? 'नया बिल' : 'New bill')) : null,
      body: FutureBuilder<List<Map<String, Object?>>>(future: invoices, builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final allRows = snap.data!;
        final rows = widget.dueOnly ? allRows.where((r) => (r['amount'] as num).toDouble() > (r['paid'] as num).toDouble()).toList() : allRows;
        final total = rows.fold<double>(0, (v, r) => v + (r['amount'] as num).toDouble());
        final paid = rows.fold<double>(0, (v, r) => v + (r['paid'] as num).toDouble());
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _sum(hi ? 'कुल बिल' : 'Billed', total), _sum(hi ? 'प्राप्त' : 'Received', paid), _sum(hi ? 'बाकी' : 'Due', total-paid),
          ]))),
          const SizedBox(height: 10),
          if (rows.isEmpty) Padding(padding: const EdgeInsets.all(28), child: Text(hi ? 'अभी कोई इनवॉइस नहीं है। + बटन से पहला बिल बनाएँ।' : 'No invoices yet. Create your first bill with the + button.')),
          ...rows.map((r) {
            final due = (r['amount'] as num).toDouble() - (r['paid'] as num).toDouble();
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.receipt_long_outlined)),
              title: Text('${r['invoice_no']} • ${r['customer']}', maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${r['description']}\n₹${(r['amount'] as num).toStringAsFixed(2)}  |  ${hi ? 'बाकी' : 'Due'}: ₹${due.toStringAsFixed(2)}'),
              isThreeLine: true,
              trailing: due > 0 ? IconButton(tooltip: hi ? 'भुगतान अपडेट करें' : 'Update payment', onPressed: () => markPaid(r), icon: const Icon(Icons.payments_outlined, color: Colors.green)) : const Icon(Icons.check_circle, color: Colors.green),
              onTap: () => showInvoiceDetails(r),
            ));
          }),
        ]);
      }),
    );
  }
  Widget _sum(String label, double value) => Column(children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)), const SizedBox(height: 4), Text('₹${value.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]);
}

class BusinessReportsScreen extends StatefulWidget {
  final bool hindi;
  const BusinessReportsScreen({super.key, required this.hindi});
  @override
  State<BusinessReportsScreen> createState() => _BusinessReportsScreenState();
}

class _BusinessReportsScreenState extends State<BusinessReportsScreen> {
  String period = 'month';
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); reload(); }
  void reload() => data = Future.wait([
    BusinessDatabase.instance.getTransactions(),
    BusinessDatabase.instance.getPurchases(),
    BusinessDatabase.instance.getExpenses(),
    BusinessDatabase.instance.getInvoices(),
  ]);

  bool inPeriod(Object? raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return false;
    final now = DateTime.now();
    if (period == 'all') return true;
    if (period == 'week') return !date.isBefore(DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)));
    return date.year == now.year && date.month == now.month;
  }

  double sum(List<Map<String,Object?>> rows, String key) =>
      rows.fold(0, (v,r) => v + ((r[key] as num?)?.toDouble() ?? 0));

  Future<void> shareReport(Map<String,double> totals) async {
    final hi = widget.hindi;
    final pdf = pw.Document();
    final profile = await BusinessDatabase.instance.getBusinessProfile();
    final periodName = period == 'week' ? (hi ? 'पिछले 7 दिन' : 'Last 7 days') : period == 'month' ? (hi ? 'इस महीने' : 'This month') : (hi ? 'सभी रिकॉर्ड' : 'All records');
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(34),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text((profile?['name'] as String?)?.trim().isNotEmpty == true ? profile!['name'] as String : 'BHARAT BUSINESS SAATHI',
          style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text(hi ? 'बिजनेस रिपोर्ट • $periodName' : 'Business Report • $periodName',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 20),
        ...[
          (hi ? 'बिक्री' : 'Sales', totals['sales']!),
          (hi ? 'प्राप्त पेमेंट' : 'Payments received', totals['payments']!),
          (hi ? 'खरीद' : 'Purchases', totals['purchases']!),
          (hi ? 'खर्च' : 'Expenses', totals['expenses']!),
          (hi ? 'कुल इनवॉइस' : 'Total invoiced', totals['billed']!),
          (hi ? 'इनवॉइस बकाया' : 'Invoice due', totals['due']!),
        ].map((item) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColor.fromInt(0xFFE0E6ED)))),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text(item.$1), pw.Text('Rs. ${item.$2.toStringAsFixed(2)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ]),
        )),
        pw.Spacer(),
        pw.Text('Generated using Bharat Business Saathi', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromInt(0xFF808080))),
      ]),
    ));
    await Printing.sharePdf(bytes: await pdf.save(), filename: 'Business_Report.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'बिजनेस रिपोर्ट' : 'Business reports')),
      body: FutureBuilder<List<dynamic>>(
        future: data,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final txAll = snap.data![0] as List<Map<String,Object?>>;
          final purchasesAll = snap.data![1] as List<Map<String,Object?>>;
          final expensesAll = snap.data![2] as List<Map<String,Object?>>;
          final invoicesAll = snap.data![3] as List<Map<String,Object?>>;
          final tx = txAll.where((r) => inPeriod(r['created_at'])).toList();
          final purchases = purchasesAll.where((r) => inPeriod(r['created_at'])).toList();
          final expenses = expensesAll.where((r) => inPeriod(r['created_at'])).toList();
          final invoices = invoicesAll.where((r) => inPeriod(r['created_at'])).toList();
          final totals = <String,double>{
            'sales': sum(tx.where((r) => r['kind'] == 'sale').toList(), 'amount'),
            'payments': sum(tx.where((r) => r['kind'] == 'payment_in').toList(), 'amount'),
            'purchases': sum(purchases, 'amount'),
            'expenses': sum(expenses, 'amount'),
            'billed': sum(invoices, 'amount'),
            'due': invoices.fold<double>(0, (v,r) => v + (((r['amount'] as num?)?.toDouble() ?? 0) - ((r['paid'] as num?)?.toDouble() ?? 0)).clamp(0, double.infinity).toDouble()),
          };
          return RefreshIndicator(
            onRefresh: () async { setState(reload); await data; },
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(hi ? 'रिपोर्ट की अवधि चुनें' : 'Choose report period', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'week', label: Text(hi ? '7 दिन' : '7 days')),
                  ButtonSegment(value: 'month', label: Text(hi ? 'महीना' : 'Month')),
                  ButtonSegment(value: 'all', label: Text(hi ? 'सभी' : 'All')),
                ],
                selected: {period},
                onSelectionChanged: (value) => setState(() => period = value.first),
              ),
              const SizedBox(height: 16),
              Text(hi ? 'चुनी गई अवधि का सार' : 'Summary for selected period', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 10),
              _report(hi ? 'बिक्री' : 'Sales', totals['sales']!),
              _report(hi ? 'प्राप्त पेमेंट' : 'Payments received', totals['payments']!),
              _report(hi ? 'खरीद' : 'Purchases', totals['purchases']!),
              _report(hi ? 'खर्च' : 'Expenses', totals['expenses']!),
              _report(hi ? 'कुल इनवॉइस' : 'Total invoiced', totals['billed']!),
              _report(hi ? 'इनवॉइस बकाया' : 'Invoice due', totals['due']!),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => shareReport(totals),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(hi ? 'PDF रिपोर्ट शेयर करें' : 'Share PDF report'),
              ),
              const SizedBox(height: 8),
              Card(child: ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: Text(hi ? 'CSV डेटा एक्सपोर्ट' : 'Export data as CSV'),
                subtitle: Text(hi ? 'सभी रिकॉर्ड कॉपी करके शीट में सेव करें' : 'Copy all records and save in a spreadsheet'),
                onTap: () async {
                  final b = StringBuffer('Type,Reference,Description,Amount,Received,Date\\n');
                  for (final r in invoicesAll) { b.writeln('Invoice,"${r['invoice_no']}","${r['customer']} - ${r['description']}",${r['amount']},${r['paid']},"${r['created_at']}"'); }
                  for (final r in txAll) { b.writeln('Transaction,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
                  for (final r in purchasesAll) { b.writeln('Purchase,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
                  for (final r in expensesAll) { b.writeln('Expense,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
                  final csv = b.toString();
                  await showDialog<void>(context: context, builder: (d) => AlertDialog(
                    title: Text(hi ? 'CSV डेटा तैयार है' : 'CSV data ready'),
                    content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: SelectableText(csv, style: const TextStyle(fontSize: 11)))),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d), child: Text(hi ? 'बंद करें' : 'Close')),
                      FilledButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: csv)); Navigator.pop(d); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hi ? 'CSV कॉपी हो गया' : 'CSV copied'))); }, icon: const Icon(Icons.copy), label: Text(hi ? 'कॉपी करें' : 'Copy')),
                    ],
                  ));
                },
              )),
            ]),
          );
        },
      ),
    );
  }

  Widget _report(String label, double value) => Card(child: ListTile(
    leading: const Icon(Icons.analytics_outlined, color: Color(0xFF1769C2)),
    title: Text(label),
    trailing: Text('₹${value.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800)),
  ));
}



class AiExpenseReviewScreen extends StatelessWidget {
  final bool hindi;
  const AiExpenseReviewScreen({super.key,required this.hindi});
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI खर्च समीक्षा':'AI Expense Review')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getExpenses(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'खर्च डेटा नहीं मिला।':'Expense data unavailable.'));
      final totals=<String,double>{};
      for(final row in snap.data!){final cat=(row['category']??'Other').toString();final amount=row['amount'] is num?(row['amount'] as num).toDouble():0.0;totals[cat]=(totals[cat]??0)+amount;}
      final sorted=totals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
      final total=sorted.fold<double>(0,(v,e)=>v+e.value);
      return ListView(padding:const EdgeInsets.all(16),children:[
        _InsightTile(label:hindi?'कुल दर्ज खर्च':'Total recorded expenses',value:_aiMoney(total),icon:Icons.money_off_csred_outlined),
        _AiInsightCard(title:hindi?'सबसे बड़ा खर्च वर्ग':'Largest expense category',detail:sorted.isEmpty?(hindi?'अभी खर्च रिकॉर्ड नहीं हैं।':'No expense records yet.'): '${sorted.first.key} • ${_aiMoney(sorted.first.value)}',icon:Icons.insights_outlined),
        ...sorted.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text(total<=0?'0%':'${(e.value/total*100).toStringAsFixed(1)}% of recorded expenses'),trailing:Text(_aiMoney(e.value),style:const TextStyle(fontWeight:FontWeight.w800))))),
        Padding(padding:const EdgeInsets.all(10),child:Text(hindi?'यह रिकॉर्ड का सार है, अपने-आप खर्च घटाने की सलाह या टैक्स निर्णय नहीं।':'This summarizes saved records; it is not an automatic cost-cutting or tax recommendation.',style:const TextStyle(fontSize:12,color:Colors.grey))),
      ]);
    }),
  );
}

class BusinessAssistantScreen extends StatelessWidget {
  final bool hindi;
  const BusinessAssistantScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'बिजनेस AI सहायक' : 'Business Assistant')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getProducts(), BusinessDatabase.instance.getInvoices(), BusinessDatabase.instance.getExpenses(), BusinessDatabase.instance.getPurchases()]),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final tx = snap.data![0] as List<Map<String,Object?>>, products = snap.data![1] as List<Map<String,Object?>>, invoices = snap.data![2] as List<Map<String,Object?>>, expenses = snap.data![3] as List<Map<String,Object?>>, purchases = snap.data![4] as List<Map<String,Object?>>;
        final sales = tx.where((r) => r['kind'] == 'sale').fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
        final expense = expenses.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
        final low = products.where((r)=>(r['quantity'] as num).toInt() <= 5).length;
        final due = invoices.fold<double>(0,(v,r)=>v+((r['amount'] as num).toDouble()-(r['paid'] as num).toDouble()));
        final tips = <String>[
          if (low > 0) (hindi ? '$low प्रोडक्ट का स्टॉक 5 या उससे कम है। खरीद की जरूरत जाँचें।' : '$low products have stock of 5 or less. Review replenishment.'),
          if (due > 0) (hindi ? 'इनवॉइस में ₹${due.toStringAsFixed(2)} बाकी हैं। ग्राहक स्टेटमेंट देखकर फॉलो-अप करें।' : '₹${due.toStringAsFixed(2)} is outstanding on invoices. Review customer statements.'),
          if (sales > 0 && expense > sales) (hindi ? 'दर्ज खर्च बिक्री से अधिक हैं। सभी रिकॉर्ड और अवधि जाँचें।' : 'Recorded expenses exceed sales. Check entries and date ranges.'),
          if (low == 0 && due == 0 && !(sales > 0 && expense > sales)) (hindi ? 'अभी कोई खास चेतावनी नहीं। बिक्री, स्टॉक और बकाया नियमित जाँचते रहें।' : 'No major flags from current records. Keep reviewing sales, stock and dues.'),
        ];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED), size: 34), const SizedBox(height: 8),
            Text(hindi ? 'रिकॉर्ड-आधारित बिजनेस इनसाइट्स' : 'Insights based on your records', style: const TextStyle(fontWeight: FontWeight.w800,fontSize:17)),
            Text(hindi ? 'ये ऑटोमैटिक सुझाव हैं, अंतिम निर्णय आपके हैं।' : 'These are automated hints; you make the final decisions.', style: const TextStyle(color: Colors.grey,fontSize:12)),
          ]))),
          ...tips.map((t)=>Card(child: ListTile(leading: const Icon(Icons.lightbulb_outline,color: Color(0xFF7C3AED)),title: Text(t)))),
          Card(child: ListTile(title: Text(hindi ? 'कुल खरीद रिकॉर्ड' : 'Recorded purchases'), trailing: Text('₹${purchases.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble()).toStringAsFixed(0)}'))),
        ]);
      },
    ),
  );
}

class BusinessKnowledgeScreen extends StatelessWidget {
  final bool hindi;
  const BusinessKnowledgeScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final topics = hindi ? <(String,String,IconData)>[
      ('दैनिक हिसाब','हर बिक्री, खरीद, खर्च और प्राप्त भुगतान उसी दिन दर्ज करें।',Icons.menu_book_outlined),
      ('स्टॉक नियंत्रण','कम स्टॉक की सूची नियमित देखें और खरीद रिकॉर्ड से मात्रा मिलाएँ।',Icons.inventory_2_outlined),
      ('ग्राहक उधारी','हर ग्राहक का बिल और प्राप्त भुगतान अलग दर्ज करें। बकाया का मिलान करें।',Icons.people_outline),
      ('GST रिकॉर्ड','GST लागू होने पर सही टैक्स दर और वैध विवरण रखें। रिटर्न से पहले योग्य टैक्स विशेषज्ञ से जाँच कराएँ।',Icons.account_balance_outlined),
      ('डेटा सुरक्षा','समय-समय पर रिकॉर्ड का बैकअप रखें और OTP/पासवर्ड किसी से साझा न करें।',Icons.security_outlined),
    ] : <(String,String,IconData)>[
      ('Daily bookkeeping','Record every sale, purchase, expense and payment on the same day.',Icons.menu_book_outlined),
      ('Stock control','Review low-stock items regularly and reconcile purchase quantities.',Icons.inventory_2_outlined),
      ('Customer credit','Record each customer invoice and payment separately, then reconcile dues.',Icons.people_outline),
      ('GST records','Use the applicable tax rate and valid details. Have filings checked by a qualified tax professional.',Icons.account_balance_outlined),
      ('Data safety','Keep regular backups and never share OTPs or passwords.',Icons.security_outlined),
    ];
    return Scaffold(appBar: AppBar(title: Text(hindi ? 'बिजनेस ज्ञान केंद्र' : 'Business Knowledge Center')),body: ListView(padding: const EdgeInsets.all(14),children: [
      Card(child: Padding(padding: const EdgeInsets.all(16),child: Text(hindi ? 'छोटे कारोबार के लिए काम की जानकारी' : 'Practical guidance for small businesses',style: const TextStyle(fontWeight: FontWeight.w800,fontSize:17)))),
      ...topics.map((t)=>Card(child: ListTile(leading: Icon(t.$3,color: const Color(0xFF1769C2)),title: Text(t.$1,style: const TextStyle(fontWeight: FontWeight.bold)),subtitle: Text(t.$2)))),
    ]));
  }
}


class SmartReminderCenterScreen extends StatelessWidget {
  final bool hindi;
  const SmartReminderCenterScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:Text(hindi?'स्मार्ट रिमाइंडर सेंटर':'Smart Reminder Center')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getProducts()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load reminders'));
      final invoices=snap.data![0] as List<Map<String,Object?>>;
      final products=snap.data![1] as List<Map<String,Object?>>;
      final now=DateTime.now();
      final cards=<Widget>[];
      for(final r in invoices){final due=((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0);final d=DateTime.tryParse(r['created_at']?.toString()??'');if(due>0&&d!=null&&now.difference(d).inDays>=7){cards.add(Card(child:ListTile(leading:const Icon(Icons.payments_outlined,color:Color(0xFFD97706)),title:Text(hindi?'भुगतान फॉलो-अप':'Payment follow-up'),subtitle:Text((r['customer']??'').toString()+' • '+(r['invoice_no']??'').toString()+' • ₹'+due.toStringAsFixed(2)+' '+(hindi?'बाकी':'due')))));}}
      for(final r in products){final q=(r['quantity'] as num?)?.toInt()??0;if(q<=5){cards.add(Card(child:ListTile(leading:Icon(Icons.inventory_2_outlined,color:q<=0?Colors.red:Colors.orange),title:Text(q<=0?(hindi?'स्टॉक खत्म':'Out of stock'):(hindi?'स्टॉक कम है':'Low stock')),subtitle:Text((r['name']??'').toString()+' • '+q.toString()))));}}
      return ListView(padding:const EdgeInsets.all(14),children:[Card(child:ListTile(leading:const Icon(Icons.notifications_active_outlined),title:Text(hindi?'सेव किए गए बिल और स्टॉक से रिमाइंडर':'Reminders from saved invoices and stock'))),if(cards.isEmpty)Padding(padding:const EdgeInsets.all(24),child:Text(hindi?'अभी कोई जरूरी रिमाइंडर नहीं है।':'No important reminders right now.')), ...cards,Padding(padding:const EdgeInsets.all(8),child:Text(hindi?'नोट: 7 दिन पुराने बकाया बिल दिखते हैं। यह इन-ऐप रिमाइंडर है, फोन नोटिफिकेशन नहीं।':'Note: unpaid invoices at least 7 days old are shown. These are in-app reminders, not phone notifications.',style:const TextStyle(fontSize:11,color:Color(0xFF718096))))]);
    }));
}

class CashFlowAnalysisScreen extends StatelessWidget {
  final bool hindi;
  const CashFlowAnalysisScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'कैश फ्लो विश्लेषण':'Cash Flow Analysis')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getTransactions(),BusinessDatabase.instance.getExpenses(),BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getSalaryRecords()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load data'));
      final tx=snap.data![0] as List<Map<String,Object?>>;
      final expenses=snap.data![1] as List<Map<String,Object?>>;
      final purchases=snap.data![2] as List<Map<String,Object?>>;
      final salaries=snap.data![3] as List<Map<String,Object?>>;
      final now=DateTime.now();
      bool month(Object? v){final d=DateTime.tryParse(v?.toString()??'');return d!=null&&d.year==now.year&&d.month==now.month;}
      double sum(List<Map<String,Object?>> rows,String field,String date)=>rows.where((r)=>month(r[date])).fold<double>(0,(a,r)=>a+((r[field] as num?)?.toDouble()??0));
      final incoming=tx.where((r)=>r['kind']=='payment_in'&&month(r['created_at'])).fold<double>(0,(a,r)=>a+((r['amount'] as num?)?.toDouble()??0));
      final outgoing=tx.where((r)=>r['kind']=='payment_out'&&month(r['created_at'])).fold<double>(0,(a,r)=>a+((r['amount'] as num?)?.toDouble()??0))+sum(expenses,'amount','created_at')+sum(purchases,'amount','created_at')+sum(salaries,'amount','paid_at');
      Widget metric(String title,double value,Color color,IconData icon)=>Card(child:ListTile(leading:Icon(icon,color:color),title:Text(title),trailing:Text('₹'+value.toStringAsFixed(2),style:TextStyle(fontWeight:FontWeight.w900,color:color))));
      return ListView(padding:const EdgeInsets.all(14),children:[Card(child:ListTile(title:Text(hindi?'इस महीने का दर्ज कैश फ्लो':'Recorded cash flow this month',style:const TextStyle(fontWeight:FontWeight.w800)))),metric(hindi?'प्राप्त पेमेंट':'Incoming payments',incoming,const Color(0xFF16865A),Icons.south_west),metric(hindi?'खर्च और भुगतान':'Outgoing payments',outgoing,const Color(0xFFD97706),Icons.north_east),metric(hindi?'अनुमानित नेट कैश फ्लो':'Estimated net cash flow',incoming-outgoing,incoming>=outgoing?const Color(0xFF16865A):Colors.red,Icons.account_balance_wallet_outlined),Text(hindi?'केवल ऐप में दर्ज लेन-देन, खरीद, खर्च और सैलरी शामिल हैं। यह बैंक बैलेंस नहीं है।':'Includes only recorded transactions, purchases, expenses and salaries. This is not a bank balance.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))]);
    }));
}

class QuotationMakerScreen extends StatefulWidget {
  final bool hindi;
  const QuotationMakerScreen({super.key,required this.hindi});
  @override
  State<QuotationMakerScreen> createState()=>_QuotationMakerScreenState();
}
class _QuotationMakerScreenState extends State<QuotationMakerScreen>{
  final customer=TextEditingController(),phone=TextEditingController(),item=TextEditingController(),qty=TextEditingController(text:'1'),rate=TextEditingController(),validity=TextEditingController(text:'7 days'),notes=TextEditingController();
  bool busy=false;
  @override
  void dispose(){customer.dispose();phone.dispose();item.dispose();qty.dispose();rate.dispose();validity.dispose();notes.dispose();super.dispose();}
  Future<void> share() async{
    final hi=widget.hindi;final q=int.tryParse(qty.text.trim());final p=double.tryParse(rate.text.trim());
    if(customer.text.trim().isEmpty||item.text.trim().isEmpty||q==null||q<=0||p==null||p<0){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(hi?'ग्राहक, आइटम, मात्रा और रेट भरें।':'Enter customer, item, quantity and rate.')));return;}
    setState(()=>busy=true);
    try{
      final profile=await BusinessDatabase.instance.getBusinessProfile();final total=q*p;final doc=pw.Document();
      doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,build:(ctx)=>pw.Padding(padding:const pw.EdgeInsets.all(28),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
        pw.Text((profile?['name']??'BHARAT BUSINESS SAATHI').toString(),style:pw.TextStyle(fontSize:22,fontWeight:pw.FontWeight.bold)),
        if((profile?['address']??'').toString().isNotEmpty)pw.Text(profile!['address'].toString()),
        if((profile?['phone']??'').toString().isNotEmpty)pw.Text('Phone: '+profile!['phone'].toString()),
        pw.SizedBox(height:24),pw.Text(hi?'मूल्य कोटेशन':'PRICE QUOTATION',style:pw.TextStyle(fontSize:19,fontWeight:pw.FontWeight.bold)),
        pw.SizedBox(height:12),pw.Text((hi?'ग्राहक: ':'Customer: ')+customer.text.trim()),
        if(phone.text.trim().isNotEmpty)pw.Text((hi?'मोबाइल: ':'Mobile: ')+phone.text.trim()),
        pw.SizedBox(height:16),pw.Table.fromTextArray(headers:[hi?'विवरण':'Description',hi?'मात्रा':'Qty',hi?'रेट':'Rate',hi?'कुल':'Total'],data:[[item.text.trim(),q.toString(),'Rs. '+p.toStringAsFixed(2),'Rs. '+total.toStringAsFixed(2)]]),
        pw.SizedBox(height:14),pw.Align(alignment:pw.Alignment.centerRight,child:pw.Text((hi?'कुल राशि: ':'Grand Total: ')+'Rs. '+total.toStringAsFixed(2),style:pw.TextStyle(fontSize:16,fontWeight:pw.FontWeight.bold))),
        pw.SizedBox(height:16),pw.Text((hi?'वैधता: ':'Validity: ')+(validity.text.trim().isEmpty?'7 days':validity.text.trim())),
        if(notes.text.trim().isNotEmpty)pw.Text((hi?'नोट: ':'Notes: ')+notes.text.trim()),
        pw.Spacer(),pw.Text(hi?'यह कोटेशन है, टैक्स इनवॉइस नहीं।':'This is a quotation, not a tax invoice.',style:const pw.TextStyle(fontSize:9))
      ]))));
      await Printing.sharePdf(bytes:await doc.save(),filename:'quotation_'+DateTime.now().millisecondsSinceEpoch.toString()+'.pdf');
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text((hi?'PDF नहीं बन पाया: ':'Could not create PDF: ')+e.toString())));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context){final hi=widget.hindi;InputDecoration dec(String en,String hn)=>InputDecoration(labelText:hi?hn:en,border:const OutlineInputBorder());
    return Scaffold(appBar:AppBar(title:Text(hi?'कोटेशन मेकर':'Quotation Maker')),body:ListView(padding:const EdgeInsets.all(16),children:[
      TextField(controller:customer,decoration:dec('Customer name','ग्राहक का नाम')),const SizedBox(height:10),
      TextField(controller:phone,keyboardType:TextInputType.phone,decoration:dec('Mobile (optional)','मोबाइल (वैकल्पिक)')),const SizedBox(height:10),
      TextField(controller:item,decoration:dec('Product / Service','प्रोडक्ट / सर्विस')),const SizedBox(height:10),
      Row(children:[Expanded(child:TextField(controller:qty,keyboardType:TextInputType.number,decoration:dec('Quantity','मात्रा'))),const SizedBox(width:10),Expanded(child:TextField(controller:rate,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:dec('Unit rate (₹)','प्रति यूनिट रेट (₹)')))]),const SizedBox(height:10),
      TextField(controller:validity,decoration:dec('Validity','वैधता')),const SizedBox(height:10),
      TextField(controller:notes,maxLines:3,decoration:dec('Notes / Terms','नोट / शर्तें')),const SizedBox(height:18),
      FilledButton.icon(onPressed:busy?null:share,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.picture_as_pdf),label:Text(hi?'PDF बनाकर शेयर करें':'Create & Share PDF')),
      const SizedBox(height:8),Text(hi?'PDF शेयर होगा; यह अभी इनवॉइस रिकॉर्ड में सेव नहीं होगा।':'The PDF is shareable; it is not saved as an invoice record.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))
    ]));
  }
}


class TopCustomerInsightsScreen extends StatelessWidget {
  final bool hindi;
  const TopCustomerInsightsScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'टॉप ग्राहक इनसाइट्स':'Top Customer Insights')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load customer data'));
      final map=<String,Map<String,double>>{};
      for(final r in snap.data!){final name=(r['customer']??'').toString().trim();if(name.isEmpty)continue;final v=map.putIfAbsent(name,()=>{'billed':0,'paid':0,'due':0,'count':0});final amount=(r['amount'] as num?)?.toDouble()??0;final paid=(r['paid'] as num?)?.toDouble()??0;v['billed']=(v['billed']??0)+amount;v['paid']=(v['paid']??0)+paid;v['due']=(v['due']??0)+(amount-paid).clamp(0,double.infinity);v['count']=(v['count']??0)+1;}
      final entries=map.entries.toList()..sort((a,b)=>(b.value['billed']??0).compareTo(a.value['billed']??0));
      if(entries.isEmpty)return Center(child:Text(hindi?'अभी ग्राहक इनवॉइस रिकॉर्ड नहीं हैं।':'No customer invoice records yet.'));
      return ListView(padding:const EdgeInsets.all(14),children:[Text(hindi?'कुल बिलिंग के आधार पर ग्राहक क्रम':'Customers ranked by total invoiced amount',style:const TextStyle(color:Color(0xFF718096))),const SizedBox(height:8),...entries.asMap().entries.map((e){final v=e.value.value;return Card(child:ListTile(leading:CircleAvatar(child:Text((e.key+1).toString())),title:Text(e.value.key,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text((hindi?'इनवॉइस: ':'Invoices: ')+(v['count']??0).toStringAsFixed(0)+' • '+(hindi?'प्राप्त: ₹':'Paid: ₹')+(v['paid']??0).toStringAsFixed(0)+' • '+(hindi?'बाकी: ₹':'Due: ₹')+(v['due']??0).toStringAsFixed(0)),trailing:Text('₹'+(v['billed']??0).toStringAsFixed(0),style:const TextStyle(fontWeight:FontWeight.w900))));})]);
    }));
}

class RepeatCustomerInsightsScreen extends StatelessWidget {
  final bool hindi;
  const RepeatCustomerInsightsScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'दोबारा आने वाले ग्राहक':'Repeat Customer Insights')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load customer data'));
      final counts=<String,int>{};final totals=<String,double>{};
      for(final r in snap.data!){final n=(r['customer']??'').toString().trim();if(n.isEmpty)continue;counts[n]=(counts[n]??0)+1;totals[n]=(totals[n]??0)+((r['amount'] as num?)?.toDouble()??0);}
      final repeated=counts.entries.where((e)=>e.value>1).toList()..sort((a,b)=>b.value.compareTo(a.value));
      final repeatInvoices=repeated.fold<int>(0,(sum,e)=>sum+e.value);
      return ListView(padding:const EdgeInsets.all(14),children:[
        Card(child:ListTile(title:Text(hindi?'कुल ग्राहक':'Customers with invoices'),trailing:Text(counts.length.toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)))),
        Card(child:ListTile(title:Text(hindi?'दो या अधिक इनवॉइस वाले ग्राहक':'Customers with 2+ invoices'),trailing:Text(repeated.length.toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)))),
        Card(child:ListTile(title:Text(hindi?'इन ग्राहकों के कुल इनवॉइस':'Invoices from repeat customers'),trailing:Text(repeatInvoices.toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)))),
        const SizedBox(height:8),if(repeated.isEmpty)Text(hindi?'अभी दोबारा खरीद/बिलिंग का रिकॉर्ड नहीं है।':'No repeat invoice records yet.'),
        ...repeated.map((e)=>Card(child:ListTile(leading:const Icon(Icons.people_alt_outlined),title:Text(e.key),subtitle:Text((hindi?'इनवॉइस: ':'Invoices: ')+e.value.toString()),trailing:Text('₹'+(totals[e.key]??0).toStringAsFixed(0),style:const TextStyle(fontWeight:FontWeight.w800)))))
      ]);
    }));
}

class MonthlyComparisonScreen extends StatelessWidget {
  final bool hindi;
  const MonthlyComparisonScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'मासिक तुलना':'Monthly Comparison')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getTransactions(),BusinessDatabase.instance.getExpenses()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load comparison'));
      final invoices=snap.data![0] as List<Map<String,Object?>>;final tx=snap.data![1] as List<Map<String,Object?>>;final expenses=snap.data![2] as List<Map<String,Object?>>;
      final now=DateTime.now();final current=DateTime(now.year,now.month);final previous=DateTime(now.year,now.month-1);
      bool isMonth(Object? value,DateTime m){final d=DateTime.tryParse(value?.toString()??'');return d!=null&&d.year==m.year&&d.month==m.month;}
      double total(List<Map<String,Object?>> rows,String date,String field,DateTime m)=>rows.where((r)=>isMonth(r[date],m)).fold<double>(0,(a,r)=>a+((r[field] as num?)?.toDouble()??0));
      final curBill=total(invoices,'created_at','amount',current);final prevBill=total(invoices,'created_at','amount',previous);
      final curPaid=total(tx,'created_at','amount',current);final prevPaid=total(tx,'created_at','amount',previous);
      final curExp=total(expenses,'created_at','amount',current);final prevExp=total(expenses,'created_at','amount',previous);
      String delta(double a,double b){if(b==0)return a==0?'0%':(hindi?'पिछले महीने डेटा नहीं':'No previous month data');final p=(a-b).abs()/b*100;return (a>=b?'↑ ':'↓ ')+p.toStringAsFixed(1)+'%';}
      Widget pair(String label,double a,double b)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:8),Row(children:[Expanded(child:Text((hindi?'पिछला: ₹':'Previous: ₹')+b.toStringAsFixed(0))),Expanded(child:Text((hindi?'वर्तमान: ₹':'Current: ₹')+a.toStringAsFixed(0),style:const TextStyle(fontWeight:FontWeight.w800))),Text(delta(a,b),style:const TextStyle(fontWeight:FontWeight.w800))]) ])));
      return ListView(padding:const EdgeInsets.all(14),children:[Text(hindi?'वर्तमान महीना बनाम पिछला महीना':'Current month compared with previous month',style:const TextStyle(color:Color(0xFF718096))),pair(hindi?'इनवॉइस बिलिंग':'Invoice billing',curBill,prevBill),pair(hindi?'दर्ज लेन-देन राशि':'Recorded transactions',curPaid,prevPaid),pair(hindi?'दर्ज खर्च':'Recorded expenses',curExp,prevExp),Text(hindi?'नोट: लेन-देन में सभी प्रकार शामिल हैं; यह केवल तुलना है, लाभ का प्रमाण नहीं।':'Note: transactions include all transaction types; this is a comparison, not proof of profit.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))]);
    }));
}

class DashboardScreen extends StatefulWidget {
  final bool hindi;
  const DashboardScreen({super.key, required this.hindi});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class StockMovementInsightsScreen extends StatelessWidget {
 final bool hindi; const StockMovementInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'स्टॉक मूवमेंट इनसाइट्स':'Stock Movement Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getStockMovements(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load stock movements'));
 final rows=snap.data!;final added=rows.where((r)=>((r['change_qty'] as num?)?.toInt()??0)>0).fold<int>(0,(v,r)=>v+((r['change_qty'] as num?)?.toInt()??0));final reduced=rows.where((r)=>((r['change_qty'] as num?)?.toInt()??0)<0).fold<int>(0,(v,r)=>v+((r['change_qty'] as num?)?.toInt().abs()??0));
 return ListView(padding:const EdgeInsets.all(14),children:[Row(children:[Expanded(child:_InsightTile(label:hindi?'स्टॉक जोड़ा':'Units added',value:'$added',icon:Icons.add_box_outlined)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'स्टॉक घटा':'Units reduced',value:'$reduced',icon:Icons.remove_circle_outline))]),const SizedBox(height:12),Text(hindi?'हाल के बदलाव':'Recent movements',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(rows.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी कोई स्टॉक बदलाव दर्ज नहीं है।':'No stock movements recorded yet.')),...rows.map((r){final q=(r['change_qty'] as num?)?.toInt()??0;final d=DateTime.tryParse(r['created_at']?.toString()??'');final date=d==null?'':d.toLocal().toString().substring(0,16);return Card(child:ListTile(leading:Icon(q>=0?Icons.trending_up:Icons.trending_down,color:q>=0?Colors.green:Colors.red),title:Text((r['product_name']??'').toString()),subtitle:Text((r['reason']??'').toString()+' • '+date),trailing:Text((q>0?'+':'')+q.toString(),style:TextStyle(fontWeight:FontWeight.w800,color:q>=0?Colors.green:Colors.red))));})]);
 }));
}
class PurchaseOrderInsightsScreen extends StatelessWidget {
 final bool hindi; const PurchaseOrderInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'खरीद ऑर्डर इनसाइट्स':'Purchase Order Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getPurchaseOrders(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load purchase orders'));
 final rows=snap.data!;final pending=rows.where((r)=>r['status']=='Pending'||r['status']=='Ordered').length;final partial=rows.where((r)=>r['status']=='Partially Received').length;final received=rows.where((r)=>r['status']=='Received').length;final value=rows.fold<double>(0,(v,r)=>v+((r['quantity'] as num?)?.toDouble()??0)*((r['rate'] as num?)?.toDouble()??0));
 return ListView(padding:const EdgeInsets.all(14),children:[Row(children:[Expanded(child:_InsightTile(label:hindi?'कुल ऑर्डर':'Total orders',value:rows.length.toString(),icon:Icons.assignment_outlined)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'ऑर्डर वैल्यू':'Order value',value:'₹'+value.toStringAsFixed(0),icon:Icons.currency_rupee))]),_InsightTile(label:hindi?'पेंडिंग':'Pending',value:pending.toString(),icon:Icons.hourglass_empty),_InsightTile(label:hindi?'आंशिक प्राप्त':'Partially received',value:partial.toString(),icon:Icons.pending_actions),_InsightTile(label:hindi?'पूरी तरह प्राप्त':'Received',value:received.toString(),icon:Icons.task_alt),Text(hindi?'ऑर्डर सूची':'Order list',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(rows.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी कोई खरीद ऑर्डर नहीं है।':'No purchase orders yet.')),...rows.map((r)=>Card(child:ListTile(title:Text((r['order_no']??'').toString()+' • '+(r['item_name']??'').toString()),subtitle:Text((r['supplier']??'').toString()+' • '+(r['received_qty']??0).toString()+'/'+(r['quantity']??0).toString()),trailing:Text((r['status']??'').toString(),style:const TextStyle(fontWeight:FontWeight.w700)))))]);
 }));
}
class EmployeeAttendanceInsightsScreen extends StatelessWidget {
 final bool hindi; const EmployeeAttendanceInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'कर्मचारी अटेंडेंस इनसाइट्स':'Employee Attendance Insights')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getEmployees(),BusinessDatabase.instance.getAttendance()]),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load attendance'));
 final employees=snap.data![0] as List<Map<String,Object?>>;final rows=snap.data![1] as List<Map<String,Object?>>;final present=rows.where((r)=>r['status']=='Present').length;final absent=rows.where((r)=>r['status']=='Absent').length;final map=<String,Map<String,int>>{};
 for(final r in rows){final name=(r['employee_name']??'').toString();final m=map.putIfAbsent(name,()=>{'Present':0,'Absent':0,'Leave':0});final st=(r['status']??'').toString();if(m.containsKey(st))m[st]=(m[st]??0)+1;}
 return ListView(padding:const EdgeInsets.all(14),children:[Row(children:[Expanded(child:_InsightTile(label:hindi?'कर्मचारी':'Employees',value:employees.length.toString(),icon:Icons.groups_outlined)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'कुल एंट्री':'Attendance entries',value:rows.length.toString(),icon:Icons.event_note_outlined))]),Row(children:[Expanded(child:_InsightTile(label:hindi?'उपस्थित':'Present',value:present.toString(),icon:Icons.check_circle_outline)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'अनुपस्थित':'Absent',value:absent.toString(),icon:Icons.cancel_outlined))]),Text(hindi?'कर्मचारी के अनुसार':'By employee',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(map.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी अटेंडेंस रिकॉर्ड नहीं है।':'No attendance records yet.')),...map.entries.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text((hindi?'उपस्थित':'Present')+': '+e.value['Present'].toString()+' • '+(hindi?'अनुपस्थित':'Absent')+': '+e.value['Absent'].toString()+' • '+(hindi?'छुट्टी':'Leave')+': '+e.value['Leave'].toString()))))]);
 }));
}
class _InsightTile extends StatelessWidget {
 final String label,value;final IconData icon;const _InsightTile({required this.label,required this.value,required this.icon});
 @override Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:const Color(0xFF2563A6)),const SizedBox(height:8),Text(value,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),Text(label,style:const TextStyle(fontSize:11,color:Colors.grey))])));
}



class SupplierPaymentInsightsScreen extends StatelessWidget {
 final bool hindi; const SupplierPaymentInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'सप्लायर पेमेंट इनसाइट्स':'Supplier Payment Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getAllSupplierPayments(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load supplier payments'));
 final rows=snap.data!;final total=rows.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));final bySupplier=<String,double>{};for(final r in rows){final n=(r['supplier']??'').toString();bySupplier[n]=(bySupplier[n]??0)+((r['amount'] as num?)?.toDouble()??0);}final ranked=bySupplier.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'कुल सप्लायर पेमेंट':'Total supplier payments',value:'₹'+total.toStringAsFixed(2),icon:Icons.payments_outlined),_InsightTile(label:hindi?'पेमेंट एंट्री':'Payment entries',value:rows.length.toString(),icon:Icons.receipt_long_outlined),Text(hindi?'सप्लायर के अनुसार':'By supplier',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(ranked.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Text(hindi?'अभी कोई पेमेंट दर्ज नहीं है।':'No supplier payments recorded yet.')),...ranked.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('₹'+e.value.toStringAsFixed(2),style:const TextStyle(fontWeight:FontWeight.w800))))),Text(hindi?'हाल के पेमेंट':'Recent payments',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),...rows.take(30).map((r)=>Card(child:ListTile(title:Text((r['supplier']??'').toString()),subtitle:Text((r['note']??'').toString()),trailing:Text('₹'+((r['amount'] as num?)?.toStringAsFixed(2)??'0.00')))))]);
 }));
}
class SalaryPaymentInsightsScreen extends StatelessWidget {
 final bool hindi; const SalaryPaymentInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'सैलरी पेमेंट इनसाइट्स':'Salary Payment Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getSalaryRecords(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load salary records'));
 final rows=snap.data!;final total=rows.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));final months=<String,double>{};for(final r in rows){final m=(r['month']??'').toString();months[m]=(months[m]??0)+((r['amount'] as num?)?.toDouble()??0);}final sorted=months.entries.toList()..sort((a,b)=>b.key.compareTo(a.key));
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'कुल भुगतान की गई सैलरी':'Total salary paid',value:'₹'+total.toStringAsFixed(2),icon:Icons.account_balance_wallet_outlined),_InsightTile(label:hindi?'पेमेंट रिकॉर्ड':'Salary payment records',value:rows.length.toString(),icon:Icons.receipt_long_outlined),Text(hindi?'महीने के अनुसार':'Monthly summary',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(sorted.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Text(hindi?'अभी सैलरी पेमेंट दर्ज नहीं है।':'No salary payments recorded yet.')),...sorted.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('₹'+e.value.toStringAsFixed(2),style:const TextStyle(fontWeight:FontWeight.w800))))),Text(hindi?'हाल के भुगतान':'Recent payments',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),...rows.take(40).map((r)=>Card(child:ListTile(title:Text((r['employee_name']??'').toString()),subtitle:Text((r['month']??'').toString()),trailing:Text('₹'+((r['amount'] as num?)?.toStringAsFixed(2)??'0.00')))))]);
 }));
}
class BusinessActivityTimelineScreen extends StatelessWidget {
 final bool hindi; const BusinessActivityTimelineScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'बिजनेस एक्टिविटी टाइमलाइन':'Business Activity Timeline')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getBusinessActivity(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load business activity'));
 final rows=snap.data!;return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'कुल गतिविधियाँ':'Total activities',value:rows.length.toString(),icon:Icons.timeline_outlined),if(rows.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी कोई गतिविधि दर्ज नहीं है।':'No business activity recorded yet.')),...rows.map((r){final d=DateTime.tryParse((r['activity_at']??'').toString());final date=d==null?'':d.toLocal().toString().substring(0,16);final kind=(r['kind']??'').toString();return Card(child:ListTile(leading:const Icon(Icons.circle,color:Color(0xFF2563A6),size:12),title:Text((r['title']??'').toString()),subtitle:Text(kind+' • '+date),trailing:Text(kind=='Stock movement'?'0':'₹'+((r['amount'] as num?)?.toStringAsFixed(2)??'0.00'),style:const TextStyle(fontWeight:FontWeight.w700))));})]);
 }));
}


class ProductPerformanceInsightsScreen extends StatelessWidget {
  final bool hindi;
  const ProductPerformanceInsightsScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'प्रोडक्ट परफॉर्मेंस' : 'Product Performance Insights')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getProducts(), BusinessDatabase.instance.getStockMovements()]),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(hindi ? 'डेटा लोड नहीं हुआ।' : 'Could not load product data.'));
        final products = snap.data![0] as List<Map<String,Object?>>;
        final movements = snap.data![1] as List<Map<String,Object?>>;
        final stockValue = products.fold<double>(0, (v,r) => v + ((r['quantity'] as num?)?.toDouble() ?? 0) * ((r['price'] as num?)?.toDouble() ?? 0));
        final ranked = [...products]..sort((a,b) => (((b['quantity'] as num?)?.toInt() ?? 0) * ((b['price'] as num?)?.toDouble() ?? 0)).compareTo(((a['quantity'] as num?)?.toInt() ?? 0) * ((a['price'] as num?)?.toDouble() ?? 0)));
        return ListView(padding: const EdgeInsets.all(14), children: [
          _InsightTile(label: hindi ? 'कुल प्रोडक्ट' : 'Products tracked', value: products.length.toString(), icon: Icons.inventory_2_outlined),
          _InsightTile(label: hindi ? 'मौजूदा स्टॉक वैल्यू' : 'Current stock value', value: '₹${stockValue.toStringAsFixed(2)}', icon: Icons.price_check_outlined),
          _InsightTile(label: hindi ? 'स्टॉक मूवमेंट एंट्री' : 'Stock movement entries', value: movements.length.toString(), icon: Icons.swap_vert_circle_outlined),
          Text(hindi ? 'स्टॉक वैल्यू के अनुसार' : 'By current stock value', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          if (ranked.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(hindi ? 'अभी कोई प्रोडक्ट दर्ज नहीं है।' : 'No products recorded yet.')),
          ...ranked.map((r) { final q=(r['quantity'] as num?)?.toInt() ?? 0; final p=(r['price'] as num?)?.toDouble() ?? 0; return Card(child: ListTile(title: Text((r['name']??'').toString()), subtitle: Text('${hindi ? 'मात्रा' : 'Qty'}: $q • ₹${p.toStringAsFixed(2)} / unit'), trailing: Text('₹${(q*p).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800)))); }),
          Padding(padding: const EdgeInsets.all(8), child: Text(hindi ? 'नोट: यह मौजूदा स्टॉक वैल्यू है, बिक्री का आंकड़ा नहीं।' : 'Note: This is current inventory value, not sales performance.', style: const TextStyle(fontSize: 11, color: Colors.grey))),
        ]);
      },
    ),
  );
}

class CustomerBalanceInsightsScreen extends StatelessWidget {
  final bool hindi;
  const CustomerBalanceInsightsScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'ग्राहक बकाया इनसाइट्स' : 'Customer Balance Insights')),
    body: FutureBuilder<List<Map<String,Object?>>>(
      future: BusinessDatabase.instance.getInvoices(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(hindi ? 'डेटा लोड नहीं हुआ।' : 'Could not load customer balances.'));
        final dueByCustomer=<String,double>{}; final countByCustomer=<String,int>{};
        for(final r in snap.data!) { final due=((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0); if(due>0.009){final name=(r['customer']??'').toString().trim();dueByCustomer[name]=(dueByCustomer[name]??0)+due;countByCustomer[name]=(countByCustomer[name]??0)+1;}}
        final ranked=dueByCustomer.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
        final total=ranked.fold<double>(0,(v,e)=>v+e.value);
        return ListView(padding: const EdgeInsets.all(14), children: [
          _InsightTile(label: hindi ? 'कुल ग्राहक बकाया' : 'Total customer due', value: '₹${total.toStringAsFixed(2)}', icon: Icons.account_balance_wallet_outlined),
          _InsightTile(label: hindi ? 'बकाया वाले ग्राहक' : 'Customers with due', value: ranked.length.toString(), icon: Icons.people_outline),
          if(ranked.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(hindi ? 'कोई इनवॉइस बकाया दर्ज नहीं है।' : 'No outstanding invoice balances found.')),
          ...ranked.map((e)=>Card(child:ListTile(leading:const Icon(Icons.person_outline,color:Color(0xFF2563A6)),title:Text(e.key.isEmpty?(hindi?'नाम नहीं दिया':'Unnamed customer'):e.key),subtitle:Text('${countByCustomer[e.key]??0} ${hindi?'बकाया इनवॉइस':'unpaid invoices'}'),trailing:Text('₹${e.value.toStringAsFixed(2)}',style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFD97706)))))),
        ]);
      },
    ),
  );
}

class SmartFraudErrorDetectionScreen extends StatelessWidget {
  final bool hindi;
  const SmartFraudErrorDetectionScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'स्मार्ट एरर डिटेक्शन' : 'Smart Fraud & Error Detection')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getInvoices(), BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getProducts()]),
      builder: (context, snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ।':'Could not inspect records.'));
        final invoices=snap.data![0] as List<Map<String,Object?>>; final tx=snap.data![1] as List<Map<String,Object?>>; final products=snap.data![2] as List<Map<String,Object?>>;
        final issues=<String>[];
        final seen=<String>{}; var duplicate=0; var invalidInvoice=0; var invalidPayment=0; var negativeStock=0;
        for(final r in invoices){final no=(r['invoice_no']??'').toString().trim();if(no.isNotEmpty&&!seen.add(no))duplicate++;final amount=(r['amount'] as num?)?.toDouble()??0;final paid=(r['paid'] as num?)?.toDouble()??0;if(amount<0||paid<0||paid>amount+0.01)invalidInvoice++;}
        for(final r in tx){if(((r['amount'] as num?)?.toDouble()??0)<0)invalidPayment++;}
        for(final r in products){if(((r['quantity'] as num?)?.toInt()??0)<0)negativeStock++;}
        void add(String label,int count,String detail){if(count>0)issues.add('$label: $count — $detail');}
        add(hindi?'दोहराए गए इनवॉइस नंबर':'Duplicate invoice numbers',duplicate,hindi?'एक ही नंबर एक से अधिक बार मिला':'Same invoice number appears more than once');
        add(hindi?'इनवॉइस राशि की गड़बड़ी':'Invoice amount inconsistencies',invalidInvoice,hindi?'राशि/भुगतान सीमा जांचें':'Check negative or overpaid invoice values');
        add(hindi?'नेगेटिव पेमेंट एंट्री':'Negative payment entries',invalidPayment,hindi?'पेमेंट रिकॉर्ड जांचें':'Review transaction amounts');
        add(hindi?'नेगेटिव स्टॉक':'Negative stock quantities',negativeStock,hindi?'प्रोडक्ट स्टॉक जांचें':'Review product quantities');
        return ListView(padding:const EdgeInsets.all(14),children:[
          _InsightTile(label:hindi?'जांचे गए रिकॉर्ड':'Records checked',value:(invoices.length+tx.length+products.length).toString(),icon:Icons.fact_check_outlined),
          _InsightTile(label:hindi?'जांच में मिले संकेत':'Potential issues found',value:issues.length.toString(),icon:issues.isEmpty?Icons.verified_outlined:Icons.warning_amber_rounded),
          if(issues.isEmpty) Card(child:ListTile(leading:const Icon(Icons.check_circle,color:Color(0xFF16865A)),title:Text(hindi?'कोई तय नियम वाली गड़बड़ी नहीं मिली।':'No rule-based inconsistencies found.'),subtitle:Text(hindi?'यह धोखाधड़ी न होने की गारंटी नहीं है।':'This does not guarantee that fraud is absent.'))),
          ...issues.map((e)=>Card(child:ListTile(leading:const Icon(Icons.warning_amber_rounded,color:Color(0xFFD97706)),title:Text(e),subtitle:Text(hindi?'रिकॉर्ड को मैन्युअली सत्यापित करें।':'Please verify the affected records manually.')))),
          Padding(padding:const EdgeInsets.all(8),child:Text(hindi?'यह स्क्रीन केवल स्पष्ट डेटा असंगतियां खोजती है; किसी व्यक्ति पर धोखाधड़ी का आरोप नहीं लगाती।':'This screen flags data inconsistencies only; it does not determine or accuse anyone of fraud.',style:const TextStyle(fontSize:11,color:Colors.grey))),
        ]);
      },
    ),
  );
}



DateTime? _aiParseDate(Object? value) => DateTime.tryParse((value ?? '').toString());
double _aiNum(Object? value) => value is num ? value.toDouble() : double.tryParse((value ?? '').toString()) ?? 0;
String _aiMoney(double value) => '₹' + value.toStringAsFixed(0);

class _AiInsightCard extends StatelessWidget {
  final String title, detail;
  final IconData icon;
  final Color color;
  const _AiInsightCard({required this.title, required this.detail, required this.icon, this.color = const Color(0xFF2563A6)});
  @override
  Widget build(BuildContext context) => Card(child: ListTile(
    leading: CircleAvatar(backgroundColor: color.withOpacity(.10), child: Icon(icon, color: color)),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text(detail)),
    isThreeLine: true,
  ));
}

class AiSalesForecastScreen extends StatelessWidget {
  final bool hindi;
  const AiSalesForecastScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'AI बिक्री अनुमान' : 'AI Sales Forecast')),
    body: FutureBuilder<List<Map<String,Object?>>>(future: BusinessDatabase.instance.getInvoices(), builder: (context,snap) {
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'बिक्री डेटा लोड नहीं हुआ।':'Could not load invoice data.'));
      final now=DateTime.now(); final start=now.subtract(const Duration(days:30));
      final recent=snap.data!.where((r){final d=_aiParseDate(r['created_at']);return d!=null&&!d.isBefore(start)&&!d.isAfter(now);}).toList();
      final total=recent.fold<double>(0,(s,r)=>s+_aiNum(r['amount']));
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'पिछले 30 दिन की बिलिंग':'Billing in last 30 days',value:_aiMoney(total),icon:Icons.receipt_long_outlined),
        _InsightTile(label:hindi?'अगले 7 दिन का रन-रेट अनुमान':'Next 7-day run-rate estimate',value:_aiMoney(total/30*7),icon:Icons.trending_up),
        _AiInsightCard(title:hindi?'अनुमान कैसे निकला':'How it is calculated',detail:hindi?'पिछले 30 दिनों की इनवॉइस राशि ÷ 30 × 7। यह साधारण रन-रेट अनुमान है, पक्का वादा नहीं।':'Last 30 days invoice total ÷ 30 × 7. This is a simple run-rate estimate, not a guarantee.',icon:Icons.calculate_outlined),
        if(recent.isEmpty)_AiInsightCard(title:hindi?'अभी पर्याप्त डेटा नहीं':'Not enough data yet',detail:hindi?'उपयोगी अनुमान के लिए पिछले 30 दिनों में इनवॉइस रिकॉर्ड करें।':'Record invoices over the last 30 days to produce an estimate.',icon:Icons.info_outline,color:Colors.orange),
      ]);
    }),
  );
}

class AiCustomerWinbackScreen extends StatelessWidget {
  final bool hindi;
  const AiCustomerWinbackScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI ग्राहक वापसी संकेत':'AI Customer Win-back Signals')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'ग्राहक डेटा लोड नहीं हुआ।':'Could not load customer data.'));
      final grouped=<String,List<DateTime>>{};
      for(final r in snap.data!){final name=(r['customer']??'').toString().trim();final date=_aiParseDate(r['created_at']);if(name.isNotEmpty&&date!=null)(grouped[name]??=<DateTime>[]).add(date);}
      final cutoff=DateTime.now().subtract(const Duration(days:30));
      final inactive=grouped.entries.where((e)=>e.value.length>=2&&e.value.reduce((a,b)=>a.isAfter(b)?a:b).isBefore(cutoff)).toList();
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'फिर संपर्क करने योग्य ग्राहक':'Customers to consider contacting',value:inactive.length.toString(),icon:Icons.person_search_outlined),
        _AiInsightCard(title:hindi?'पहचान का नियम':'Signal rule',detail:hindi?'कम-से-कम 2 इनवॉइस और आखिरी इनवॉइस 30 दिन से पुराना। यह केवल फॉलो-अप संकेत है।':'At least 2 invoices and latest invoice older than 30 days. This is a follow-up signal only.',icon:Icons.rule_outlined),
        if(inactive.isEmpty)_AiInsightCard(title:hindi?'कोई ग्राहक सूची में नहीं':'No customers matched',detail:hindi?'दर्ज डेटा में अभी कोई ग्राहक इस नियम से मेल नहीं खाता।':'No saved customer currently matches this rule.',icon:Icons.check_circle_outline,color:Colors.green),
        ...inactive.map((e){final last=e.value.reduce((a,b)=>a.isAfter(b)?a:b);final days=DateTime.now().difference(last).inDays;return _AiInsightCard(title:e.key,detail:e.value.length.toString()+(hindi?' इनवॉइस • आखिरी बिल ':' invoices • last invoice ')+days.toString()+(hindi?' दिन पहले':' days ago'),icon:Icons.person_outline);}),
      ]);
    }),
  );
}

class AiExpenseSpikeScreen extends StatelessWidget {
  final bool hindi;
  const AiExpenseSpikeScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI खर्च असामान्यता संकेत':'AI Expense Spike Signals')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getExpenses(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'खर्च डेटा लोड नहीं हुआ।':'Could not load expense data.'));
      final rows=snap.data!;final groups=<String,List<double>>{};
      for(final r in rows){final c=(r['category']??'').toString().trim();(groups[c]??=<double>[]).add(_aiNum(r['amount']));}
      final flagged=<String>[];
      for(final r in rows){final c=(r['category']??'').toString().trim();final values=groups[c]??[];final amount=_aiNum(r['amount']);final others=values.where((v)=>v!=amount).toList();if(others.length<3)continue;final avg=others.fold<double>(0,(s,v)=>s+v)/others.length;if(avg>0&&amount>avg*2)flagged.add((r['title']??(hindi?'खर्च':'Expense')).toString()+' • '+c+' • '+_aiMoney(amount));}
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'जाँचे गए खर्च रिकॉर्ड':'Expense records checked',value:rows.length.toString(),icon:Icons.fact_check_outlined),
        _InsightTile(label:hindi?'ज्यादा राशि वाले संकेत':'High-amount signals',value:flagged.length.toString(),icon:Icons.warning_amber_rounded),
        _AiInsightCard(title:hindi?'जाँच का नियम':'Detection rule',detail:hindi?'एक कैटेगरी के कम-से-कम 3 दूसरे रिकॉर्ड के औसत से 2 गुना अधिक खर्च दिखाया जाता है।':'Flags an expense over 2× the average of at least 3 other records in its category.',icon:Icons.info_outline),
        if(flagged.isEmpty)_AiInsightCard(title:hindi?'कोई संकेत नहीं मिला':'No spikes detected',detail:hindi?'इस नियम से कोई खर्च नहीं मिला। हर खर्च फिर भी मैन्युअली जाँचें।':'No expense matched this rule. Still review records manually.',icon:Icons.check_circle_outline,color:Colors.green),
        ...flagged.map((e)=>_AiInsightCard(title:e,detail:hindi?'रसीद और खर्च रिकॉर्ड मैन्युअली जाँचें।':'Review the receipt and expense record manually.',icon:Icons.warning_amber_rounded,color:Colors.orange)),
      ]);
    }),
  );
}

class AiStockReorderScreen extends StatelessWidget {
  final bool hindi;
  const AiStockReorderScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI स्टॉक रीऑर्डर सलाह':'AI Stock Reorder Advisor')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getStockMovements()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'स्टॉक डेटा लोड नहीं हुआ।':'Could not load stock data.'));
      final products=snap.data![0] as List<Map<String,Object?>>;final moves=snap.data![1] as List<Map<String,Object?>>;final cutoff=DateTime.now().subtract(const Duration(days:30));
      final outflow=<String,int>{};
      for(final r in moves){final d=_aiParseDate(r['created_at']);final q=(r['change_qty'] as num?)?.toInt()??0;final name=(r['product_name']??'').toString();if(d!=null&&!d.isBefore(cutoff)&&q<0)outflow[name]=(outflow[name]??0)+q.abs();}
      final suggestions=<Map<String,Object?>>[];
      for(final p in products){final name=(p['name']??'').toString();final qty=(p['quantity'] as num?)?.toInt()??0;final used=outflow[name]??0;if(used<=0)continue;final days=qty/(used/30);if(days<=7)suggestions.add({'name':name,'qty':qty,'days':days});}
      suggestions.sort((a,b)=>(a['days'] as double).compareTo(b['days'] as double));
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'रीऑर्डर जाँच के संकेत':'Reorder review signals',value:suggestions.length.toString(),icon:Icons.inventory_2_outlined),
        _AiInsightCard(title:hindi?'गणना का आधार':'Calculation basis',detail:hindi?'पिछले 30 दिनों के दर्ज नेगेटिव स्टॉक मूवमेंट से दैनिक निकासी निकाली गई है। 7 दिन से कम अनुमानित कवरेज पर समीक्षा संकेत दिखता है।':'Uses recorded negative stock movements over 30 days. Products with estimated coverage under 7 days are flagged for review.',icon:Icons.calculate_outlined),
        if(suggestions.isEmpty)_AiInsightCard(title:hindi?'अभी रीऑर्डर संकेत नहीं':'No reorder signals yet',detail:hindi?'पर्याप्त स्टॉक मूवमेंट डेटा नहीं है या कोई उत्पाद 7 दिन से कम कवरेज पर नहीं है।':'Not enough stock movement data, or no product is below 7 days coverage.',icon:Icons.check_circle_outline,color:Colors.green),
        ...suggestions.map((e)=>_AiInsightCard(title:e['name'].toString(),detail:(hindi?'मौजूदा स्टॉक: ':'Current stock: ')+e['qty'].toString()+(hindi?' • कवरेज: ':' • coverage: ')+(e['days'] as double).toStringAsFixed(1)+(hindi?' दिन':' days'),icon:Icons.shopping_cart_outlined,color:Colors.orange)),
      ]);
    }),
  );
}



class AccountingJournalScreen extends StatefulWidget {
 final bool hindi;const AccountingJournalScreen({super.key,required this.hindi});
 @override State<AccountingJournalScreen> createState()=>_AccountingJournalScreenState();
}
class _AccountingJournalScreenState extends State<AccountingJournalScreen> {
 final memo=TextEditingController();final amount=TextEditingController();final reference=TextEditingController();
 String debit='1000',credit='4000';bool saving=false;
 final names=<String,String>{'1000':'Cash','1010':'Bank','1100':'Accounts Receivable','1200':'Inventory','2000':'Accounts Payable','2100':'Tax Payable','3000':'Owner Capital','3100':'Owner Drawings','4000':'Sales Revenue','4100':'Other Income','5000':'Purchases / Cost of Goods','5100':'Rent Expense','5200':'Salary Expense','5300':'Other Expense'};
 @override void initState(){super.initState();BusinessDatabase.instance.ensureAccountingAccounts();}
 @override void dispose(){memo.dispose();amount.dispose();reference.dispose();super.dispose();}
 String label(String code)=>widget.hindi?({'1000':'नकद','1010':'बैंक','1100':'ग्राहक से लेना','1200':'स्टॉक','2000':'सप्लायर को देना','2100':'टैक्स देय','3000':'मालिक की पूँजी','3100':'मालिक की निकासी','4000':'बिक्री आय','4100':'अन्य आय','5000':'खरीद / लागत','5100':'किराया खर्च','5200':'वेतन खर्च','5300':'अन्य खर्च'}[code]??names[code]!):names[code]!;
 Future<void> save() async {final v=double.tryParse(amount.text.trim());if(memo.text.trim().isEmpty||v==null||v<=0||debit==credit){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'विवरण, सही राशि और अलग Debit/Credit खाते भरें।':'Enter a description, valid amount and different debit/credit accounts.')));return;}setState(()=>saving=true);try{await BusinessDatabase.instance.addJournalEntry(memo:memo.text,debitCode:debit,creditCode:credit,amount:v,reference:reference.text);memo.clear();amount.clear();reference.clear();if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'दोनों पक्षों की एंट्री सेव हुई।':'Balanced journal entry saved.')));setState(()=>saving=false);}}catch(e){if(mounted)setState(()=>saving=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.hindi?'डबल-एंट्री अकाउंटिंग':'Double-Entry Accounting')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getJournalEntries(),BusinessDatabase.instance.getTrialBalance()]),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return Center(child:Text(widget.hindi?'लेजर लोड नहीं हुआ':'Could not load ledger'));
 final entries=s.data![0] as List<Map<String,Object?>>;final balances=s.data![1] as List<Map<String,Object?>>;final debitTotal=balances.fold<double>(0,(v,r)=>v+((r['debit_total'] as num?)?.toDouble()??0));final creditTotal=balances.fold<double>(0,(v,r)=>v+((r['credit_total'] as num?)?.toDouble()??0));
 Widget accountPicker(String title,String value,ValueChanged<String?> changed)=>DropdownButtonFormField<String>(value:value,decoration:InputDecoration(labelText:title,border:const OutlineInputBorder()),items:names.keys.map((k)=>DropdownMenuItem(value:k,child:Text(label(k),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>changed(v)));
 return ListView(padding:const EdgeInsets.all(14),children:[
 _AiInsightCard(title:widget.hindi?'हर एंट्री संतुलित':'Every entry stays balanced',detail:widget.hindi?'हर रिकॉर्ड में Debit और Credit बराबर राशि से सेव होते हैं।':'Each journal entry saves equal debit and credit amounts.',icon:Icons.balance_outlined),
 Card(child:ListTile(title:Text(widget.hindi?'कुल Debit':'Total debit'),trailing:Text('₹'+debitTotal.toStringAsFixed(2)))),Card(child:ListTile(title:Text(widget.hindi?'कुल Credit':'Total credit'),trailing:Text('₹'+creditTotal.toStringAsFixed(2)))),
 Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text(widget.hindi?'नई जर्नल एंट्री':'New journal entry',style:Theme.of(context).textTheme.titleLarge),
 const SizedBox(height:10),TextField(controller:memo,decoration:InputDecoration(labelText:widget.hindi?'विवरण':'Description',border:const OutlineInputBorder())),
 const SizedBox(height:10),TextField(controller:reference,decoration:InputDecoration(labelText:widget.hindi?'रेफरेंस (वैकल्पिक)':'Reference (optional)',border:const OutlineInputBorder())),
 const SizedBox(height:10),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:widget.hindi?'राशि ₹':'Amount ₹',border:const OutlineInputBorder())),
 const SizedBox(height:10),accountPicker(widget.hindi?'Debit खाता':'Debit account',debit,(v){if(v!=null)debit=v;}),
 const SizedBox(height:10),accountPicker(widget.hindi?'Credit खाता':'Credit account',credit,(v){if(v!=null)credit=v;}),
 const SizedBox(height:12),FilledButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save),label:Text(widget.hindi?'एंट्री सेव करें':'Save entry')),
 ]))),
 Text(widget.hindi?'जर्नल हिस्ट्री':'Journal history',style:Theme.of(context).textTheme.titleLarge),
 ...entries.map((e)=>Card(child:ListTile(title:Text((e['memo']??'').toString()),subtitle:Text((e['entry_date']??'').toString().split('T').first+' • '+(e['id']??'').toString()),trailing:Text('₹'+((e['debit_total'] as num?)?.toDouble()??0).toStringAsFixed(2))))),
 Text(widget.hindi?'ट्रायल बैलेंस':'Trial balance',style:Theme.of(context).textTheme.titleLarge),
 ...balances.map((a){final d=(a['debit_total'] as num?)?.toDouble()??0;final cr=(a['credit_total'] as num?)?.toDouble()??0;return Card(child:ListTile(title:Text(label((a['code']??'').toString())),subtitle:Text((a['type']??'').toString()),trailing:Text('Dr ₹'+d.toStringAsFixed(0)+'\nCr ₹'+cr.toStringAsFixed(0),textAlign:TextAlign.end)));}),
 ]);
 }));
}

class MerchantCatalogScreen extends StatelessWidget {
 final bool hindi; const MerchantCatalogScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'डिजिटल प्रोडक्ट कैटलॉग':'Digital Product Catalog')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getBusinessProfile(),BusinessDatabase.instance.getProducts()]),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(s.hasError||!s.hasData)return Center(child:Text(hindi?'कैटलॉग लोड नहीं हुआ।':'Could not load catalog.'));
 final p=s.data![0] as Map<String,Object?>?;final products=s.data![1] as List<Map<String,Object?>>;final name=(p?['name']??'My Business').toString();final phone=(p?['phone']??'').toString();
 final lines=<String>[name,hindi?'उत्पाद सूची':'Product Catalog',''];for(final x in products){lines.add((x['name']??'').toString()+' — ₹'+_aiNum(x['price']).toStringAsFixed(2));}if(phone.isNotEmpty)lines.add((hindi?'संपर्क: ':'Contact: ')+phone);
 return ListView(padding:const EdgeInsets.all(14),children:[_AiInsightCard(title:name,detail:hindi?'सेव किए गए उत्पादों से शेयर करने योग्य टेक्स्ट कैटलॉग।':'Shareable text catalog from saved products.',icon:Icons.storefront_outlined),_InsightTile(label:hindi?'कैटलॉग में उत्पाद':'Products in catalog',value:products.length.toString(),icon:Icons.inventory_2_outlined),...products.map((x)=>Card(child:ListTile(title:Text((x['name']??'').toString()),trailing:Text('₹'+_aiNum(x['price']).toStringAsFixed(2))))),FilledButton.icon(onPressed:products.isEmpty?null:()async{await Clipboard.setData(ClipboardData(text:lines.join('\n')));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(hindi?'कैटलॉग कॉपी हो गया। WhatsApp में पेस्ट करें।':'Catalog copied. Paste it into WhatsApp.')));},icon:const Icon(Icons.copy),label:Text(hindi?'कैटलॉग कॉपी करें':'Copy catalog text'))]);
 }));
}

class CustomerLoyaltyScreen extends StatelessWidget {
 final bool hindi;const CustomerLoyaltyScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'ग्राहक लॉयल्टी इनसाइट्स':'Customer Loyalty Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return Center(child:Text('Could not load customer records.'));
 final g=<String,List<Map<String,Object?>>>{};for(final r in s.data!){final n=(r['customer']??'').toString().trim();if(n.isNotEmpty)(g[n]??=<Map<String,Object?>>[]).add(r);}
 final ranked=g.entries.toList()..sort((a,b)=>b.value.fold<double>(0,(v,r)=>v+_aiNum(r['amount'])).compareTo(a.value.fold<double>(0,(v,r)=>v+_aiNum(r['amount']))));
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'पहचाने गए ग्राहक':'Customers identified',value:ranked.length.toString(),icon:Icons.loyalty_outlined),_AiInsightCard(title:hindi?'लॉयल्टी का आधार':'How loyalty is measured',detail:hindi?'इनवॉइस की संख्या और कुल बिलिंग से क्रम। यह रिवॉर्ड पॉइंट बैलेंस नहीं है।':'Ranks customers by invoice count and total billed. This is not a reward-points balance.',icon:Icons.info_outline),...ranked.map((e){final total=e.value.fold<double>(0,(v,r)=>v+_aiNum(r['amount']));return _AiInsightCard(title:e.key,detail:e.value.length.toString()+(hindi?' इनवॉइस • कुल बिल ':' invoices • total billed ')+_aiMoney(total),icon:Icons.workspace_premium_outlined,color:e.value.length>=5?const Color(0xFF16865A):const Color(0xFF2563A6));})]);
 }));
}

class CustomerSegmentsScreen extends StatelessWidget {
 final bool hindi;const CustomerSegmentsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'ग्राहक सेगमेंट':'Customer Segments')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return const Center(child:Text('Could not load data.'));
 final data=<String,Map<String,Object?>>{};for(final r in s.data!){final n=(r['customer']??'').toString().trim();if(n.isEmpty)continue;final x=data.putIfAbsent(n,()=>{'count':0,'total':0.0,'last':DateTime(2000)});x['count']=(x['count'] as int)+1;x['total']=(x['total'] as double)+_aiNum(r['amount']);final d=_aiParseDate(r['created_at']);if(d!=null&&d.isAfter(x['last'] as DateTime))x['last']=d;}
 final vip=<String>[],regular=<String>[],other=<String>[];for(final e in data.entries){final count=e.value['count'] as int;final total=e.value['total'] as double;final days=DateTime.now().difference(e.value['last'] as DateTime).inDays;if(count>=5||total>=10000)vip.add(e.key);else if(days<=30&&count>=2)regular.add(e.key);else other.add(e.key);}
 Widget group(String title,List<String> names)=>Card(child:ExpansionTile(title:Text(title),trailing:Text(names.length.toString()),children:names.isEmpty?[const ListTile(title:Text('No customers'))]:names.map((n)=>ListTile(title:Text(n))).toList()));
 return ListView(padding:const EdgeInsets.all(14),children:[_AiInsightCard(title:hindi?'सेगमेंट नियम':'Segment rules',detail:hindi?'VIP: 5+ इनवॉइस या ₹10,000+ बिलिंग। नियमित: 30 दिनों में सक्रिय और 2+ इनवॉइस। बाकी नए/निष्क्रिय।':'VIP: 5+ invoices or ₹10,000+ billed. Regular: active within 30 days and 2+ invoices. Others are new/inactive.',icon:Icons.info_outline),group(hindi?'प्रीमियम ग्राहक':'VIP customers',vip),group(hindi?'नियमित ग्राहक':'Regular customers',regular),group(hindi?'नए / निष्क्रिय ग्राहक':'New / inactive customers',other)]);
 }));
}

class GstReadinessScreen extends StatelessWidget {
 final bool hindi;const GstReadinessScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'GST रिकॉर्ड तैयारी चेक':'GST Record Readiness Check')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getBusinessProfile(),BusinessDatabase.instance.getInvoices()]),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return const Center(child:Text('Could not load records.'));
 final p=s.data![0] as Map<String,Object?>?;final inv=s.data![1] as List<Map<String,Object?>>;final checks=<String,bool>{'Business name':(p?['name']??'').toString().trim().isNotEmpty,'Business address':(p?['address']??'').toString().trim().isNotEmpty,'Contact number':(p?['phone']??'').toString().trim().isNotEmpty,'Email':(p?['email']??'').toString().trim().isNotEmpty,'GSTIN entered':(p?['gstin']??'').toString().trim().isNotEmpty,'Invoice records available':inv.isNotEmpty};final done=checks.values.where((v)=>v).length;
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'पूरे चेक':'Checks completed',value:done.toString()+'/'+checks.length.toString(),icon:Icons.fact_check_outlined),_AiInsightCard(title:hindi?'यह कानूनी GST सलाह नहीं है':'Not GST or legal advice',detail:hindi?'यह केवल सेव प्रोफाइल और इनवॉइस रिकॉर्ड की पूर्णता जाँचता है। GST पंजीकरण या रिटर्न की सही स्थिति तय नहीं करता।':'Checks only saved profile and invoice completeness. It does not determine GST registration requirements or filing correctness.',icon:Icons.info_outline,color:Colors.orange),...checks.entries.map((e)=>Card(child:ListTile(leading:Icon(e.value?Icons.check_circle:Icons.radio_button_unchecked,color:e.value?Colors.green:Colors.orange),title:Text(e.key),trailing:Text(e.value?'Present':'Add'))))]);
 }));
}



class BusinessInsightsScreen extends StatelessWidget {
  final bool hindi; final String kind;
  const BusinessInsightsScreen({super.key,required this.hindi,required this.kind});
  @override Widget build(BuildContext context) {
    final hi=hindi;
    final titles={'returns':hi?'सेल्स रिटर्न एनालिसिस':'Sales Return Analysis','supplier':hi?'सप्लायर परफॉर्मेंस':'Supplier Performance Insights','planning':hi?'परचेज प्लानिंग असिस्टेंट':'Purchase Planning Assistant','performance':hi?'बिजनेस परफॉर्मेंस डैशबोर्ड':'Business Performance Dashboard','followup':hi?'कस्टमर ड्यू फॉलोअप':'Customer Due Follow-up','cashday':hi?'डेली कैश समरी':'Daily Cash Summary','stockhealth':hi?'स्टॉक हेल्थ डैशबोर्ड':'Stock Health Dashboard','collection':hi?'इनवॉइस कलेक्शन इनसाइट्स':'Invoice Collection Insights'};
    return Scaffold(appBar:AppBar(title:Text(titles[kind]??'Business Insights')),body:FutureBuilder<List<dynamic>>(
      future:Future.wait([BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getExpenses(),BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getBusinessRecords('return'),BusinessDatabase.instance.getAllSupplierPayments(),BusinessDatabase.instance.getTransactions()]),
      builder:(context,snap){
        if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load data'));
        final purchases=(snap.data![0] as List).cast<Map<String,Object?>>();
        final invoices=(snap.data![1] as List).cast<Map<String,Object?>>();
        final expenses=(snap.data![2] as List).cast<Map<String,Object?>>();
        final products=(snap.data![3] as List).cast<Map<String,Object?>>();
        final returns=(snap.data![4] as List).cast<Map<String,Object?>>();
        final supplierPays=(snap.data![5] as List).cast<Map<String,Object?>>();
        final transactions=(snap.data![6] as List).cast<Map<String,Object?>>();
        double total(List<Map<String,Object?>> rows,String key)=>rows.fold(0.0,(v,r)=>v+((r[key] as num?)?.toDouble()??0));
        Widget metric(String label,String value,{String? note})=>Card(child:ListTile(title:Text(label),subtitle:note==null?null:Text(note),trailing:Text(value,style:const TextStyle(fontWeight:FontWeight.w800,color:Color(0xFF1769C2)))));
        final sales=total(invoices,'amount'),buy=total(purchases,'amount'),expense=total(expenses,'amount');
        final due=invoices.fold(0.0,(v,r)=>v+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)));
        final low=products.where((p)=>((p['quantity'] as num?)?.toInt()??0)<=5).toList();
        final zero=products.where((p)=>((p['quantity'] as num?)?.toInt()??0)<=0).length;
        final stockValue=products.fold(0.0,(v,p)=>v+(((p['quantity'] as num?)?.toDouble()??0)*((p['price'] as num?)?.toDouble()??0)));
        final bought=<String,double>{},paid=<String,double>{};
        for(final p in purchases){final n=(p['supplier']??'').toString().trim();if(n.isNotEmpty)bought[n]=(bought[n]??0)+((p['amount'] as num?)?.toDouble()??0);}
        for(final p in supplierPays){final n=(p['supplier']??'').toString().trim();if(n.isNotEmpty)paid[n]=(paid[n]??0)+((p['amount'] as num?)?.toDouble()??0);}
        final widgets=<Widget>[];
        if(kind=='returns'){
          widgets.add(metric(hi?'कुल रिटर्न रिकॉर्ड':'Return records',returns.length.toString()));
          final statuses=<String,int>{};for(final r in returns){final st=(r['status']??'Unknown').toString();statuses[st]=(statuses[st]??0)+1;}
          for(final e in statuses.entries)widgets.add(metric(e.key,e.value.toString()));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'रिटर्न राशि अलग अकाउंटिंग फील्ड में सेव नहीं होती; यहाँ रिकॉर्ड और स्टेटस की गिनती है।':'Return value is not stored in a dedicated accounting field; this view counts records and statuses only.')));
        } else if(kind=='supplier'){
          final names={...bought.keys,...paid.keys}.toList()..sort();
          widgets.add(metric(hi?'सप्लायर रिकॉर्ड':'Suppliers with activity',names.length.toString()));
          for(final n in names){
            final b=bought[n]??0,p=paid[n]??0;
            final paidLabel=hi?'भुगतान':'Paid';
            final balanceLabel=hi?'अनुमानित बाकी':'Estimated balance';
            widgets.add(metric(n,'₹${b.toStringAsFixed(0)}',
              note:'$paidLabel: ₹${p.toStringAsFixed(0)} • $balanceLabel: ₹${(b-p).toStringAsFixed(0)}'));
          }
          if(names.isEmpty)widgets.add(metric(hi?'अभी खरीद डेटा नहीं':'No purchase data','—'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'खरीद और सप्लायर भुगतान पर आधारित; गुणवत्ता/डिलीवरी स्कोर शामिल नहीं।':'Based on purchases and supplier payments; quality and delivery scores are not included.')));
        } else if(kind=='planning'){
          widgets.add(metric(hi?'कम स्टॉक प्रोडक्ट (5 या कम)':'Low-stock products (≤5)',low.length.toString()));
          for(final p in low){final q=(p['quantity'] as num?)?.toInt()??0;widgets.add(metric((p['name']??'').toString(),hi?'मौजूदा स्टॉक: $q':'Current stock: $q',note:hi?'खरीद की जरूरत जाँचें':'Review replenishment need'));}
          if(low.isEmpty)widgets.add(metric(hi?'कम स्टॉक अलर्ट नहीं':'No low-stock items','✓'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'सुझाव मौजूदा स्टॉक पर आधारित है; बिक्री की गति और सप्लायर लीड टाइम शामिल नहीं।':'Uses current stock only; sales velocity and supplier lead times are not included.')));
        } else if(kind=='performance'){
          widgets.add(metric(hi?'कुल इनवॉइस बिक्री':'Invoice sales','₹\${sales.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कुल खरीद':'Purchases','₹\${buy.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कुल खर्च':'Expenses','₹\${expense.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'इनवॉइस बकाया':'Invoice due','₹\${due.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कम स्टॉक प्रोडक्ट':'Low-stock products',low.length.toString()));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'ये सेव रिकॉर्ड के कुल आंकड़े हैं, टैक्स-समायोजित या प्रमाणित नेट प्रॉफिट नहीं।':'Totals from saved records, not tax-adjusted or certified net profit.')));
        } else if(kind=='followup'){
          final byCustomer=<String,double>{};final count=<String,int>{};
          for(final inv in invoices){final amount=(inv['amount'] as num?)?.toDouble()??0,paidAmt=(inv['paid'] as num?)?.toDouble()??0;final date=DateTime.tryParse((inv['created_at']??'').toString());if(amount<=paidAmt||date==null||DateTime.now().difference(date).inDays<7)continue;final name=(inv['customer']??'').toString().trim();if(name.isEmpty)continue;byCustomer[name]=(byCustomer[name]??0)+(amount-paidAmt);count[name]=(count[name]??0)+1;}
          widgets.add(metric(hi?'फॉलोअप योग्य ग्राहक':'Customers for follow-up',byCustomer.length.toString()));
          final invoiceLabel=hi?'बकाया इनवॉइस (7+ दिन)':'outstanding invoice(s), 7+ days';
          for(final e in byCustomer.entries.toList()..sort((a,b)=>b.value.compareTo(a.value))){
            widgets.add(metric(e.key,'₹${e.value.toStringAsFixed(0)}',
              note:'${count[e.key]} $invoiceLabel'));
          }
          if(byCustomer.isEmpty)widgets.add(metric(hi?'अभी कोई 7+ दिन पुराना बकाया नहीं':'No 7+ day outstanding invoices','✓'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'इनवॉइस बनने की तारीख से 7 दिन गिने गए हैं; यह केवल फॉलोअप सूची है।':'Age is calculated from invoice creation date; this is a follow-up list only.')));
        } else if(kind=='cashday'){
          final now=DateTime.now();bool today(Object? raw){final d=DateTime.tryParse(raw?.toString()??'');return d!=null&&d.year==now.year&&d.month==now.month&&d.day==now.day;}
          final dayTx=transactions.where((r)=>today(r['created_at'])).toList();
          final dayBuy=purchases.where((r)=>today(r['created_at'])).toList(),dayExp=expenses.where((r)=>today(r['created_at'])).toList();
          double kindSum(String k)=>dayTx.where((r)=>(r['kind']??'').toString()==k).fold(0.0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
          final sale=kindSum('sale'),received=kindSum('payment_in'),paidOut=kindSum('payment_out'),purchaseToday=total(dayBuy,'amount'),expenseToday=total(dayExp,'amount');
          widgets.add(metric(hi?'आज की दर्ज बिक्री':'Sales recorded today','₹\${sale.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज प्राप्त पेमेंट':'Payments received today','₹\${received.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज किए पेमेंट':'Payments made today','₹\${paidOut.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज की खरीद':'Purchases today','₹\${purchaseToday.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज के खर्च':'Expenses today','₹\${expenseToday.toStringAsFixed(0)}'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'यह रिकॉर्ड-आधारित सारांश है, बैंक बैलेंस या मिलान किया हुआ कैश बुक नहीं।':'Record-based summary, not a bank balance or reconciled cash book.')));
        } else if(kind=='stockhealth'){
          widgets.add(metric(hi?'कुल प्रोडक्ट':'Total products',products.length.toString()));
          widgets.add(metric(hi?'शून्य स्टॉक':'Out of stock',zero.toString()));
          widgets.add(metric(hi?'कम स्टॉक':'Low stock (≤5)',low.length.toString()));
          widgets.add(metric(hi?'स्टॉक की अनुमानित कीमत':'Estimated stock value','₹\${stockValue.toStringAsFixed(0)}'));
          for(final p in low){final q=(p['quantity'] as num?)?.toInt()??0;widgets.add(metric((p['name']??'').toString(),'$q',note:hi?'मौजूदा मात्रा':'Current quantity'));}
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'स्टॉक वैल्यू मौजूदा मात्रा × सेव बिक्री कीमत से अनुमानित है।':'Stock value is estimated as current quantity × saved product price.')));
        } else if(kind=='collection'){
          final paidTotal=total(invoices,'paid'),balance=invoices.fold(0.0,(v,r)=>v+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)));
          final ratio=sales>0?(paidTotal/sales*100):0;
          widgets.add(metric(hi?'कुल इनवॉइस राशि':'Total invoiced','₹\${sales.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'प्राप्त राशि':'Amount collected','₹\${paidTotal.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'बाकी राशि':'Outstanding','₹\${balance.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कलेक्शन प्रतिशत':'Collection rate','\${ratio.toStringAsFixed(1)}%'));
          widgets.add(metric(hi?'बकाया इनवॉइस':'Invoices with due',invoices.where((r)=>((r['amount'] as num?)?.toDouble()??0)>((r['paid'] as num?)?.toDouble()??0)).length.toString()));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'यह अनुपात सेव इनवॉइस में प्राप्त राशि ÷ कुल इनवॉइस राशि है।':'Calculated as paid amount ÷ total invoice amount from saved invoices.')));
        }
        return ListView(padding:const EdgeInsets.all(12),children:widgets);
      }));
  }
}

class BusinessRecordsScreen extends StatefulWidget {
  final bool hindi; final String type;
  const BusinessRecordsScreen({super.key,required this.hindi,required this.type});
  @override State<BusinessRecordsScreen> createState()=>_BusinessRecordsScreenState();
}
class _BusinessRecordsScreenState extends State<BusinessRecordsScreen> {
  final title=TextEditingController(),detail=TextEditingController(),extra=TextEditingController();
  final searchController=TextEditingController();
  String searchText='';
  String statusFilter='All';
  String dateFilter='All';
  bool saving=false;
  String get kind=>widget.type;
  String get heading=>{'task':widget.hindi?'बिजनेस टास्क मैनेजर':'Business Task Manager','appointment':widget.hindi?'सर्विस और अपॉइंटमेंट':'Service & Appointment Manager','document':widget.hindi?'बिजनेस डॉक्यूमेंट वॉल्ट':'Business Document Vault','warranty':widget.hindi?'वारंटी और आफ्टर-सेल्स':'Warranty & After-Sales','order':widget.hindi?'ऑनलाइन ऑर्डर मैनेजर':'Online Order Manager','delivery':widget.hindi?'डिलीवरी ट्रैकर':'Delivery Tracker','return':widget.hindi?'रिटर्न और रिफंड मैनेजर':'Returns & Refunds Manager','staffrole':widget.hindi?'स्टाफ रोल मैनेजर':'Staff Role Manager','complaint':widget.hindi?'ग्राहक शिकायत मैनेजर':'Customer Complaint Manager','campaign':widget.hindi?'मार्केटिंग कैंपेन ट्रैकर':'Marketing Campaign Tracker','goal':widget.hindi?'बिजनेस लक्ष्य और टारगेट':'Business Goals & Targets','asset':widget.hindi?'बिजनेस एसेट रजिस्टर':'Business Asset Register','contract':widget.hindi?'वेंडर कॉन्ट्रैक्ट ट्रैकर':'Vendor Contract Tracker','recurring':widget.hindi?'रेकरिंग पेमेंट ट्रैकर':'Recurring Payment Tracker','purchaseorder':widget.hindi?'परचेज ऑर्डर मैनेजर':'Purchase Order Manager','supplierquote':widget.hindi?'सप्लायर कोटेशन ट्रैकर':'Supplier Quotation Tracker','lead':widget.hindi?'सेल्स लीड और CRM':'Sales Leads & CRM','stocktransfer':widget.hindi?'स्टॉक ट्रांसफर लॉग':'Stock Transfer Log','feedback':widget.hindi?'ग्राहक फीडबैक और रिव्यू':'Customer Feedback & Reviews','supplierissue':widget.hindi?'सप्लायर इश्यू ट्रैकर':'Supplier Issue Tracker','shift':widget.hindi?'स्टाफ शिफ्ट प्लानर':'Staff Shift Planner','checklist':widget.hindi?'बिजनेस चेकलिस्ट':'Business Checklist'}[kind]??'Business Records';
  String get hint1=>{'task':widget.hindi?'काम का नाम':'Task name','appointment':widget.hindi?'ग्राहक का नाम':'Customer name','document':widget.hindi?'दस्तावेज का नाम':'Document name','warranty':widget.hindi?'प्रोडक्ट का नाम':'Product name','order':widget.hindi?'ऑर्डर नंबर / ग्राहक':'Order number / customer','delivery':widget.hindi?'ऑर्डर नंबर / ग्राहक':'Order number / customer','return':widget.hindi?'ऑर्डर नंबर / ग्राहक':'Order number / customer','staffrole':widget.hindi?'कर्मचारी का नाम':'Staff member name','complaint':widget.hindi?'ग्राहक का नाम / शिकायत नंबर':'Customer name / complaint ID','campaign':widget.hindi?'कैंपेन का नाम':'Campaign name','goal':widget.hindi?'लक्ष्य का नाम':'Goal name','asset':widget.hindi?'एसेट का नाम':'Asset name','contract':widget.hindi?'वेंडर का नाम':'Vendor name','recurring':widget.hindi?'पेमेंट / सर्विस का नाम':'Payment / service name','purchaseorder':widget.hindi?'PO नंबर / सप्लायर':'PO number / supplier','supplierquote':widget.hindi?'सप्लायर / कोटेशन नंबर':'Supplier / quote number','lead':widget.hindi?'संभावित ग्राहक का नाम':'Prospective customer name','stocktransfer':widget.hindi?'प्रोडक्ट / SKU':'Product / SKU','feedback':widget.hindi?'ग्राहक का नाम':'Customer name','supplierissue':widget.hindi?'सप्लायर / इश्यू नंबर':'Supplier / issue ID','shift':widget.hindi?'कर्मचारी का नाम':'Staff member name','checklist':widget.hindi?'चेकलिस्ट आइटम':'Checklist item'}[kind]??'Name';
  String get hint2=>{'task':widget.hindi?'प्राथमिकता: High / Medium / Low':'Priority: High / Medium / Low','appointment':widget.hindi?'सर्विस का नाम':'Service name','document':widget.hindi?'दस्तावेज का प्रकार':'Document type','warranty':widget.hindi?'ग्राहक का नाम':'Customer name','order':widget.hindi?'आइटम और कुल राशि':'Items and total amount','delivery':widget.hindi?'कूरियर / ट्रैकिंग नंबर':'Courier / tracking number','return':widget.hindi?'रिटर्न का कारण':'Return reason','staffrole':widget.hindi?'भूमिका / जिम्मेदारी':'Role / responsibility','complaint':widget.hindi?'शिकायत का विवरण':'Complaint details','campaign':widget.hindi?'चैनल / बजट':'Channel / budget','goal':widget.hindi?'टारगेट राशि / संख्या':'Target amount / quantity','asset':widget.hindi?'सीरियल नंबर / कीमत':'Serial number / value','contract':widget.hindi?'कॉन्ट्रैक्ट का विवरण':'Contract details','recurring':widget.hindi?'राशि / भुगतान अंतराल':'Amount / billing interval','purchaseorder':widget.hindi?'आइटम / मात्रा / अनुमानित लागत':'Items / quantity / estimated cost','supplierquote':widget.hindi?'आइटम / कीमत / शर्तें':'Items / price / terms','lead':widget.hindi?'जरूरत / अनुमानित बजट':'Need / estimated budget','stocktransfer':widget.hindi?'मात्रा / किस लोकेशन से':'Quantity / source location','feedback':widget.hindi?'रेटिंग (1–5) / फीडबैक':'Rating (1–5) / feedback','supplierissue':widget.hindi?'समस्या का विवरण / प्राथमिकता':'Issue details / priority','shift':widget.hindi?'शिफ्ट का समय / जिम्मेदारी':'Shift time / responsibility','checklist':widget.hindi?'विवरण / जिम्मेदार व्यक्ति':'Details / assigned person'}[kind]??'Details';
  String get hint3=>{'task':widget.hindi?'डेडलाइन (YYYY-MM-DD)':'Deadline (YYYY-MM-DD)','appointment':widget.hindi?'बुकिंग तारीख और समय':'Booking date and time','document':widget.hindi?'रेफरेंस / नोट':'Reference / note','warranty':widget.hindi?'वारंटी समाप्ति तारीख':'Warranty expiry date','order':widget.hindi?'ऑर्डर तारीख / नोट':'Order date / note','delivery':widget.hindi?'डिलीवरी तारीख / नोट':'Delivery date / note','return':widget.hindi?'रिफंड राशि / तारीख':'Refund amount / date','staffrole':widget.hindi?'मोबाइल / शिफ्ट / नोट':'Mobile / shift / note','complaint':widget.hindi?'तारीख / फॉलोअप नोट':'Date / follow-up note','campaign':widget.hindi?'शुरू / समाप्ति तारीख':'Start / end date','goal':widget.hindi?'समय सीमा':'Target deadline','asset':widget.hindi?'खरीद तारीख / स्थान':'Purchase date / location','contract':widget.hindi?'समाप्ति तारीख / रिन्यूअल':'Expiry date / renewal','recurring':widget.hindi?'अगली देय तारीख':'Next due date','purchaseorder':widget.hindi?'ऑर्डर तारीख / अपेक्षित डिलीवरी':'Order date / expected delivery','supplierquote':widget.hindi?'कोटेशन तारीख / वैधता':'Quote date / validity','lead':widget.hindi?'फॉलोअप तारीख / संपर्क':'Follow-up date / contact','stocktransfer':widget.hindi?'गंतव्य लोकेशन / ट्रांसफर तारीख':'Destination location / transfer date','feedback':widget.hindi?'तारीख / फॉलोअप नोट':'Date / follow-up note','supplierissue':widget.hindi?'रिपोर्ट तारीख / अगला कदम':'Reported date / next action','shift':widget.hindi?'तारीख / नोट':'Date / note','checklist':widget.hindi?'डेडलाइन / नोट':'Deadline / note'}[kind]??'Notes';
  String get defaultStatus=>{'task':'Pending','appointment':'Booked','document':'Saved','warranty':'Active','order':'New','delivery':'Packed','return':'Requested','staffrole':'Active','complaint':'Open','campaign':'Planned','goal':'In Progress','asset':'Active','contract':'Active','recurring':'Upcoming','purchaseorder':'Draft','supplierquote':'Received','lead':'New','stocktransfer':'Pending','feedback':'New','supplierissue':'Open','shift':'Planned','checklist':'Pending'}[kind]??'Open';
  List<String> get statuses=>{'task':['Pending','In Progress','Completed'],'appointment':['Booked','In Service','Completed','Cancelled'],'document':['Saved','Needs Update'],'warranty':['Active','Service Due','Expired'],'order':['New','Confirmed','Packed','Shipped','Delivered','Cancelled'],'delivery':['Packed','Dispatched','In Transit','Delivered','Failed'],'return':['Requested','Approved','Refunded','Rejected'],'staffrole':['Active','On Leave','Inactive'],'complaint':['Open','In Progress','Resolved','Closed'],'campaign':['Planned','Running','Paused','Completed'],'goal':['Not Started','In Progress','Achieved','Missed'],'asset':['Active','Under Repair','Disposed'],'contract':['Active','Renewal Due','Expired','Closed'],'recurring':['Upcoming','Paid','Overdue','Cancelled'],'purchaseorder':['Draft','Sent','Partially Received','Received','Cancelled'],'supplierquote':['Received','Shortlisted','Accepted','Rejected'],'lead':['New','Contacted','Qualified','Converted','Lost'],'stocktransfer':['Pending','In Transit','Received','Cancelled'],'feedback':['New','Reviewed','Follow-up','Closed'],'supplierissue':['Open','Waiting Supplier','Resolved','Closed'],'shift':['Planned','Confirmed','Completed','Cancelled'],'checklist':['Pending','In Progress','Completed','Skipped']}[kind]??['Open','Completed'];
  @override void dispose(){title.dispose();detail.dispose();extra.dispose();searchController.dispose();super.dispose();}
  Future<void> add() async {
    if(title.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'पहला विवरण भरें।':'Enter the main name first.')));return;}
    setState(()=>saving=true);
    try{await BusinessDatabase.instance.addBusinessRecord(type:kind,title:title.text,detail:detail.text,extra:extra.text,status:defaultStatus);title.clear();detail.clear();extra.clear();if(mounted)setState((){});}
    finally{if(mounted)setState(()=>saving=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(heading)),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getBusinessRecords(kind),builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError||!s.hasData)return Center(child:Text(widget.hindi?'रिकॉर्ड लोड नहीं हुए':'Could not load records'));
    final allRows=s.data!;
    final q=searchText.trim().toLowerCase();
    final now=DateTime.now();
    final rows=allRows.where((r){
      final matchesSearch=q.isEmpty||['title','detail','extra','status'].any((k)=>(r[k]??'').toString().toLowerCase().contains(q));
      final recordStatus=(r['status']??'').toString();
      final matchesStatus=statusFilter=='All'||recordStatus==statusFilter;
      final created=DateTime.tryParse((r['created_at']??'').toString());
      var matchesDate=true;
      if(dateFilter!='All'){
        if(created==null){matchesDate=false;}
        else if(dateFilter=='Today'){matchesDate=created.year==now.year&&created.month==now.month&&created.day==now.day;}
        else if(dateFilter=='7 days'){matchesDate=!created.isBefore(now.subtract(const Duration(days:7)));}
        else if(dateFilter=='30 days'){matchesDate=!created.isBefore(now.subtract(const Duration(days:30)));}
      }
      return matchesSearch&&matchesStatus&&matchesDate;
    }).toList();
    return ListView(padding:const EdgeInsets.all(14),children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(widget.hindi?'नया रिकॉर्ड जोड़ें':'Add new record',style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:10),
        TextField(controller:title,decoration:InputDecoration(labelText:hint1,border:const OutlineInputBorder())),
        const SizedBox(height:8),TextField(controller:detail,decoration:InputDecoration(labelText:hint2,border:const OutlineInputBorder())),
        const SizedBox(height:8),TextField(controller:extra,decoration:InputDecoration(labelText:hint3,border:const OutlineInputBorder())),
        const SizedBox(height:10),FilledButton.icon(onPressed:saving?null:add,icon:const Icon(Icons.add),label:Text(widget.hindi?'सेव करें':'Save record')),
      ]))),
      const SizedBox(height:12),
      TextField(controller:searchController,decoration:InputDecoration(prefixIcon:const Icon(Icons.search),labelText:widget.hindi?'रिकॉर्ड खोजें':'Search records',hintText:widget.hindi?'नाम, विवरण या स्थिति':'Name, details or status',border:const OutlineInputBorder(),suffixIcon:searchText.isEmpty?null:IconButton(icon:const Icon(Icons.clear),onPressed:(){searchController.clear();setState(()=>searchText='');})),onChanged:(v)=>setState(()=>searchText=v)),
      const SizedBox(height:10),
      Row(children:[
        Expanded(child:DropdownButtonFormField<String>(value:statusFilter,decoration:InputDecoration(labelText:widget.hindi?'स्थिति':'Status',border:const OutlineInputBorder()),items:[DropdownMenuItem(value:'All',child:Text(widget.hindi?'सभी स्थितियाँ':'All statuses')),...statuses.map((v)=>DropdownMenuItem(value:v,child:Text(v)))],onChanged:(v)=>setState(()=>statusFilter=v??'All'))),
        const SizedBox(width:8),
        Expanded(child:DropdownButtonFormField<String>(value:dateFilter,decoration:InputDecoration(labelText:widget.hindi?'तारीख':'Date',border:const OutlineInputBorder()),items:[DropdownMenuItem(value:'All',child:Text(widget.hindi?'सभी तारीखें':'All dates')),DropdownMenuItem(value:'Today',child:Text(widget.hindi?'आज':'Today')),const DropdownMenuItem(value:'7 days',child:Text('Last 7 days')),const DropdownMenuItem(value:'30 days',child:Text('Last 30 days'))],onChanged:(v)=>setState(()=>dateFilter=v??'All'))),
      ]),
      const SizedBox(height:10),
      _InsightTile(label:widget.hindi?'दिखाए गए रिकॉर्ड':'Records shown',value:'${rows.length} / ${allRows.length}',icon:Icons.folder_open_outlined),
      if(rows.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Text(allRows.isEmpty?(widget.hindi?'अभी कोई रिकॉर्ड नहीं है।':'No records yet.'):(widget.hindi?'इस खोज से कोई रिकॉर्ड नहीं मिला।':'No records match this search.'))),
      ...rows.map((r)=>Card(child:ListTile(
        leading:Icon(kind=='task'?Icons.task_alt:kind=='appointment'?Icons.event_available_outlined:kind=='document'?Icons.folder_outlined:Icons.verified_outlined,color:const Color(0xFF1769C2)),
        title:Text((r['title']??'').toString()),
        subtitle:Text(['${r['detail']??''}','${r['extra']??''}','${r['status']??''}'].where((v)=>v.trim().isNotEmpty).join(' • ')),
        isThreeLine:true,
        trailing:PopupMenuButton<String>(onSelected:(v)async{
          final id=(r['id'] as num).toInt();
          if(v=='delete'){
            final confirm=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
              title:Text(widget.hindi?'रिकॉर्ड हटाएँ?':'Delete record?'),
              content:Text(widget.hindi?'यह रिकॉर्ड इस बिजनेस से हट जाएगा। क्या आप जारी रखना चाहते हैं?':'This record will be removed from this business. Do you want to continue?'),
              actions:[
                TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),
                FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:Text(widget.hindi?'हटाएँ':'Delete')),
              ],
            ));
            if(confirm==true)await BusinessDatabase.instance.deleteBusinessRecord(id);
          }
          else if(v=='edit'){
            final editTitle=TextEditingController(text:(r['title']??'').toString());
            final editDetail=TextEditingController(text:(r['detail']??'').toString());
            final editExtra=TextEditingController(text:(r['extra']??'').toString());
            final ok=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
              title:Text(widget.hindi?'रिकॉर्ड एडिट करें':'Edit record'),
              content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
                TextField(controller:editTitle,decoration:InputDecoration(labelText:hint1)),
                TextField(controller:editDetail,decoration:InputDecoration(labelText:hint2)),
                TextField(controller:editExtra,decoration:InputDecoration(labelText:hint3)),
              ])),
              actions:[
                TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),
                FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:Text(widget.hindi?'सेव करें':'Save')),
              ],
            ));
            if(ok==true && editTitle.text.trim().isNotEmpty){
              await BusinessDatabase.instance.updateBusinessRecord(id,title:editTitle.text,detail:editDetail.text,extra:editExtra.text);
            } else if(ok==true){
              if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'नाम खाली नहीं हो सकता।':'Name cannot be empty.')));
            }
            editTitle.dispose();editDetail.dispose();editExtra.dispose();
          } else {
            final next=statuses[(statuses.indexOf((r['status']??'').toString())+1)%statuses.length];
            await BusinessDatabase.instance.updateBusinessRecordStatus(id,next);
          }
          if(mounted)setState((){});
        },itemBuilder:(_)=>[
          PopupMenuItem(value:'edit',child:Text(widget.hindi?'एडिट करें':'Edit')),
          PopupMenuItem(value:'status',child:Text(widget.hindi?'स्थिति बदलें':'Change status')),
          PopupMenuItem(value:'delete',child:Text(widget.hindi?'हटाएँ':'Delete')),
        ]),
      ))),
      if(kind=='document')Padding(padding:const EdgeInsets.all(8),child:Text(widget.hindi?'यहाँ दस्तावेज का नाम और रेफरेंस सेव होता है; फाइल अपलोड अभी शामिल नहीं है।':'This stores document names and references; file upload is not included yet.',style:const TextStyle(fontSize:11,color:Colors.grey))),
    ]);
  }));
}

class CompetitorMarketInsightsScreen extends StatefulWidget {
  final bool hindi;
  const CompetitorMarketInsightsScreen({super.key, required this.hindi});
  @override
  State<CompetitorMarketInsightsScreen> createState() => _CompetitorMarketInsightsScreenState();
}
class _CompetitorMarketInsightsScreenState extends State<CompetitorMarketInsightsScreen> {
  final competitor = TextEditingController();
  final item = TextEditingController();
  final category = TextEditingController();
  final price = TextEditingController();
  final note = TextEditingController();
  bool saving = false;
  @override
  void dispose() { competitor.dispose(); item.dispose(); category.dispose(); price.dispose(); note.dispose(); super.dispose(); }
  Future<void> addObservation() async {
    final amount = double.tryParse(price.text.trim());
    if (competitor.text.trim().isEmpty || item.text.trim().isEmpty || amount == null || amount < 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.hindi ? 'प्रतिस्पर्धी, प्रोडक्ट और सही कीमत भरें।' : 'Enter competitor, product and a valid price.')));
      return;
    }
    setState(() => saving = true);
    try {
      await BusinessDatabase.instance.addCompetitorObservation(competitor.text, item.text, category.text, amount, note.text);
      competitor.clear(); item.clear(); category.clear(); price.clear(); note.clear();
      if (mounted) setState(() {});
    } finally { if (mounted) setState(() => saving = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.hindi ? 'प्रतिस्पर्धी और मार्केट इनसाइट्स' : 'Competitor & Market Insights')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getCompetitorObservations(), BusinessDatabase.instance.getProducts()]),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(widget.hindi ? 'मार्केट डेटा लोड नहीं हुआ।' : 'Could not load market data.'));
        final observations = snap.data![0] as List<Map<String,Object?>>;
        final products = snap.data![1] as List<Map<String,Object?>>;
        final ownPrices = <String,double>{};
        for (final p in products) { ownPrices[(p['name'] ?? '').toString().trim().toLowerCase()] = (p['price'] as num?)?.toDouble() ?? 0; }
        final compared = observations.where((o) => ownPrices.containsKey((o['item_name'] ?? '').toString().trim().toLowerCase())).toList();
        final avgGap = compared.isEmpty ? 0.0 : compared.fold<double>(0,(s,o) => s + (((o['market_price'] as num?)?.toDouble() ?? 0) - (ownPrices[(o['item_name'] ?? '').toString().trim().toLowerCase()] ?? 0))) / compared.length;
        return ListView(padding: const EdgeInsets.all(14), children: [
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.hindi ? 'नई मार्केट जानकारी जोड़ें' : 'Add a market observation', style: const TextStyle(fontWeight: FontWeight.w800,fontSize:16)),
            const SizedBox(height: 10),
            TextField(controller: competitor, decoration: InputDecoration(labelText: widget.hindi ? 'प्रतिस्पर्धी / दुकान का नाम' : 'Competitor / shop name', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: item, decoration: InputDecoration(labelText: widget.hindi ? 'प्रोडक्ट / सेवा का नाम' : 'Product / service name', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: category, decoration: InputDecoration(labelText: widget.hindi ? 'कैटेगरी (वैकल्पिक)' : 'Category (optional)', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: widget.hindi ? 'मार्केट कीमत (₹)' : 'Market price (₹)', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: widget.hindi ? 'नोट / जानकारी (वैकल्पिक)' : 'Note / observation (optional)', border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: saving ? null : addObservation, icon: const Icon(Icons.add), label: Text(widget.hindi ? 'जानकारी सेव करें' : 'Save observation'))),
          ]))),
          Row(children: [
            Expanded(child: _InsightTile(label: widget.hindi ? 'सेव मार्केट रिकॉर्ड' : 'Saved observations', value: '${observations.length}', icon: Icons.storefront_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _InsightTile(label: widget.hindi ? 'तुलना वाले रिकॉर्ड' : 'Comparable records', value: '${compared.length}', icon: Icons.compare_arrows)),
          ]),
          if (compared.isNotEmpty) Card(child: ListTile(
            leading: const Icon(Icons.insights_outlined,color: Color(0xFF1769C2)),
            title: Text(widget.hindi ? 'औसत मार्केट-आपकी कीमत अंतर' : 'Average market vs your price gap'),
            subtitle: Text(widget.hindi ? 'सिर्फ समान नाम वाले सेव प्रोडक्ट की तुलना' : 'Only saved products with matching names are compared'),
            trailing: Text('₹${avgGap.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900)),
          )),
          Padding(padding: const EdgeInsets.fromLTRB(4,12,4,6), child: Text(widget.hindi ? 'सेव की गई मार्केट जानकारी' : 'Saved market observations', style: const TextStyle(fontSize:16,fontWeight:FontWeight.w800))),
          if (observations.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(widget.hindi ? 'अभी कोई मार्केट जानकारी सेव नहीं है।' : 'No market observations saved yet.')),
          ...observations.map((o) {
            final name = (o['item_name'] ?? '').toString();
            final key = name.trim().toLowerCase();
            final own = ownPrices[key];
            final market = (o['market_price'] as num?)?.toDouble() ?? 0;
            final date = DateTime.tryParse((o['observed_at'] ?? '').toString());
            return Card(child: ListTile(
              leading: const Icon(Icons.store_mall_directory_outlined,color:Color(0xFF1769C2)),
              title: Text('${o['competitor']} • $name', maxLines:2, overflow:TextOverflow.ellipsis),
              subtitle: Text('${widget.hindi ? 'मार्केट कीमत' : 'Market price'}: ₹${market.toStringAsFixed(2)}${own == null ? '' : '  •  ${widget.hindi ? 'आपकी कीमत' : 'Your price'}: ₹${own.toStringAsFixed(2)}'}${(o['note'] ?? '').toString().isEmpty ? '' : '\n${o['note']}'}${date == null ? '' : '\n${date.day}/${date.month}/${date.year}'}'),
              isThreeLine: true,
              trailing: IconButton(tooltip: widget.hindi ? 'हटाएँ' : 'Delete', icon: const Icon(Icons.delete_outline,color:Colors.red), onPressed: () async { await BusinessDatabase.instance.deleteCompetitorObservation((o['id'] as num).toInt()); if(mounted) setState(() {}); }),
            ));
          }),
          Padding(padding: const EdgeInsets.all(8), child: Text(widget.hindi ? 'नोट: कीमतें आप स्वयं दर्ज करते हैं। यह लाइव इंटरनेट मार्केट स्कैन नहीं है; तुलना केवल समान नाम वाले आपके सेव प्रोडक्ट से होती है।' : 'Note: Prices are entered by you. This is not a live internet market scan; comparisons use only your saved products with matching names.', style: const TextStyle(fontSize:11,color:Colors.grey))),
        ]);
      },
    ),
  );
}



class BusinessExportCenterScreen extends StatefulWidget {
  final bool hindi;
  const BusinessExportCenterScreen({super.key, required this.hindi});
  @override State<BusinessExportCenterScreen> createState()=>_BusinessExportCenterScreenState();
}
class _BusinessExportCenterScreenState extends State<BusinessExportCenterScreen> {
  bool busy=false;
  String _cell(Object? value) => '"${(value??'').toString().replaceAll('"','""')}"';
  Future<void> _exportXlsx() async {
    setState(()=>busy=true);
    try {
      final decoded=jsonDecode(await BusinessDatabase.instance.exportBackupJson()) as Map<String,dynamic>;
      final tables=decoded['tables'] as Map<String,dynamic>;
      final book=Excel.createExcel();
      var first=true;
      for(final entry in tables.entries) {
        var name=entry.key.replaceAll(RegExp(r'[\\/?*:\\[\\]]'),'_');
        if(name.length>28) name=name.substring(0,28);
        if(name.isEmpty) name='Data';
        if(book.sheets.containsKey(name)) name='${name}_${tables.keys.toList().indexOf(entry.key)}';
        final sheet=first?book['Sheet1']:book[name];
        if(first){book.rename('Sheet1',name);first=false;}
        final data=entry.value;
        if(data is! List || data.isEmpty) {
          sheet.appendRow([TextCellValue('No records')]);
          continue;
        }
        final rows=data.whereType<Map>().toList();
        if(rows.isEmpty){sheet.appendRow([TextCellValue('No records')]);continue;}
        final headers=rows.first.keys.map((e)=>e.toString()).toList();
        sheet.appendRow(headers.map((e)=>TextCellValue(e)).toList());
        for(final row in rows){
          sheet.appendRow(headers.map((key)=>TextCellValue((row[key]??'').toString())).toList());
        }
      }
      final bytes=book.save();
      if(bytes==null) throw StateError('Excel workbook could not be generated.');
      final dir=await getTemporaryDirectory();
      final file=File('${dir.path}/Bharat_Business_Saathi_Export.xlsx');
      await file.writeAsBytes(bytes,flush:true);
      await Share.shareXFiles([XFile(file.path,mimeType:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],text:widget.hindi?'Bharat Business Saathi बिजनेस डेटा':'Bharat Business Saathi business data');
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Excel export failed: $e')));
    } finally {if(mounted)setState(()=>busy=false);}
  }

  Future<void> _exportCsv() async {
    setState(()=>busy=true);
    try {
      final decoded=jsonDecode(await BusinessDatabase.instance.exportBackupJson()) as Map<String,dynamic>;
      final tables=decoded['tables'] as Map<String,dynamic>;
      final rows=<String>['table,record_id,field,value'];
      for(final entry in tables.entries) {
        if(entry.value is! List) continue;
        for(final row in (entry.value as List)) {
          if(row is! Map) continue;
          final id=row['id']??'';
          for(final field in row.entries) {
            rows.add([_cell(entry.key),_cell(id),_cell(field.key),_cell(field.value)].join(','));
          }
        }
      }
      await Clipboard.setData(ClipboardData(text:rows.join('\n')));
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'CSV डेटा कॉपी हो गया। इसे Excel या Sheets में पेस्ट करें।':'CSV data copied. Paste it into Excel or Sheets.')));
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Export failed: $e')));
    } finally { if(mounted)setState(()=>busy=false); }
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.hindi?'डेटा एक्सपोर्ट सेंटर':'Data Export Center')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Card(child:ListTile(leading:const Icon(Icons.picture_as_pdf,color:Color(0xFFB45309)),title:Text(widget.hindi?'PDF रिपोर्ट':'PDF Reports'),subtitle:Text(widget.hindi?'बिजनेस रिपोर्ट सेक्शन में PDF रिपोर्ट बनाएं।':'Create printable PDF reports from Business Reports.'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BusinessReportsScreen(hindi:widget.hindi))))),
      Card(child:ListTile(leading:const Icon(Icons.table_chart,color:Color(0xFF16865A)),title:Text(widget.hindi?'CSV / Excel-compatible डेटा':'CSV / Excel-compatible data'),subtitle:Text(widget.hindi?'सभी टेबल का डेटा CSV में कॉपी करें; Excel में खोला जा सकता है।':'Copy all table data as CSV; it can be opened in Excel.'),trailing:const Icon(Icons.copy),onTap:busy?null:_exportCsv)),
      Card(child:ListTile(leading:const Icon(Icons.grid_on,color:Color(0xFF16865A)),title:Text(widget.hindi?'Excel फाइल (.xlsx) बनाएं':'Create Excel file (.xlsx)'),subtitle:Text(widget.hindi?'हर बिजनेस टेबल अलग शीट में और फाइल शेयर करें।':'Each business table in a separate sheet; share the file.'),trailing:const Icon(Icons.share_outlined),onTap:busy?null:_exportXlsx)),
      Card(child:ListTile(leading:const Icon(Icons.backup_outlined,color:Color(0xFF7C3AED)),title:Text(widget.hindi?'पूरा JSON बैकअप':'Complete JSON backup'),subtitle:Text(widget.hindi?'सभी सपोर्टेड बिजनेस टेबल का बैकअप और रीस्टोर।':'Backup and restore all supported business tables.'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BusinessBackupScreen(hindi:widget.hindi))))),
      if(busy) const Center(child:Padding(padding:EdgeInsets.all(16),child:CircularProgressIndicator())),
      Padding(padding:const EdgeInsets.all(12),child:Text(widget.hindi?'नोट: CSV कॉपी भी कर सकते हैं और ऊपर से असली .xlsx फाइल भी बना सकते हैं।':'Note: CSV copy and native .xlsx file export are both available.',style:const TextStyle(fontSize:12,color:Colors.grey))),
    ]),
  );
}

class LoginActivityScreen extends StatelessWidget {
  final bool hindi;
  const LoginActivityScreen({super.key,required this.hindi});
  @override Widget build(BuildContext context) {
    final user=FirebaseAuth.instance.currentUser;
    if(user==null)return Scaffold(appBar:AppBar(title:Text(hindi?'लॉगिन एक्टिविटी':'Login Activity')),body:Center(child:Text(hindi?'पहले लॉगिन करें।':'Please sign in first.')));
    final stream=FirebaseFirestore.instance.collection('users').doc(user.uid).collection('login_activity').orderBy('created_at',descending:true).limit(30).snapshots();
    return Scaffold(appBar:AppBar(title:Text(hindi?'लॉगिन एक्टिविटी':'Login Activity')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError)return Center(child:Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'लॉगिन हिस्ट्री लोड नहीं हुई। Firestore rules और इंटरनेट जाँचें।':'Could not load sign-in history. Check Firestore rules and internet.')));
      final docs=snap.data?.docs??[];
      if(docs.isEmpty)return Center(child:Text(hindi?'अभी कोई लॉगिन रिकॉर्ड नहीं है।':'No sign-in records yet.'));
      return ListView(padding:const EdgeInsets.all(12),children:docs.map((d){
        final data=d.data(); final stamp=data['created_at']; final date=stamp is Timestamp?stamp.toDate():null;
        return Card(child:ListTile(leading:const Icon(Icons.phone_android,color:Color(0xFF16865A)),title:Text((data['method']??'Account sign-in').toString()),subtitle:Text(date==null?'—':'${date.toLocal()}')));
      }).toList());
    }));
  }
}

class TeamAccessSetupScreen extends StatefulWidget {
  final bool hindi;
  const TeamAccessSetupScreen({super.key,required this.hindi});
  @override State<TeamAccessSetupScreen> createState()=>_TeamAccessSetupScreenState();
}
class _TeamAccessSetupScreenState extends State<TeamAccessSetupScreen> {
  String role='Manager';
  final permissions=<String,bool>{'View dashboard':true,'Create invoices':true,'Edit invoices':false,'Record payments':true,'Manage stock':false,'View reports':true,'Manage employees':false,'Manage settings':false};
  @override Widget build(BuildContext context) {
    final hi=widget.hindi;
    final labels=<String,String>{'View dashboard':hi?'डैशबोर्ड देखना':'View dashboard','Create invoices':hi?'इनवॉइस बनाना':'Create invoices','Edit invoices':hi?'इनवॉइस बदलना':'Edit invoices','Record payments':hi?'पेमेंट दर्ज करना':'Record payments','Manage stock':hi?'स्टॉक मैनेज करना':'Manage stock','View reports':hi?'रिपोर्ट देखना':'View reports','Manage employees':hi?'कर्मचारी मैनेज करना':'Manage employees','Manage settings':hi?'सेटिंग्स बदलना':'Manage settings'};
    return Scaffold(appBar:AppBar(title:Text(hi?'टीम रोल और परमिशन':'Team Roles & Permissions')),body:ListView(padding:const EdgeInsets.all(16),children:[
      Text(hi?'रोल चुनें':'Choose a role',style:const TextStyle(fontWeight:FontWeight.w800)),
      DropdownButtonFormField<String>(value:role,items:['Owner','Manager','Employee'].map((v)=>DropdownMenuItem<String>(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>role=v??'Manager')),
      const SizedBox(height:12),
      ...permissions.keys.map((key)=>SwitchListTile(title:Text(labels[key]!),value:permissions[key]!,onChanged:(v)=>setState(()=>permissions[key]=v))),
      FilledButton.icon(onPressed:()async{
        final policy=jsonEncode({'role':role,'permissions':permissions});
        await BusinessDatabase.instance.addBusinessRecord(type:'access_policy',title:'$role permission profile',detail:policy,extra:'Local permission template',status:'Configured');
        if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(hi?'परमिशन प्रोफाइल लोकल सेव हुई।':'Permission profile saved locally.')));
      },icon:const Icon(Icons.save_outlined),label:Text(hi?'परमिशन प्रोफाइल सेव करें':'Save permission profile')),
      const SizedBox(height:8),
      Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(hi?'महत्वपूर्ण: यह अभी लोकल परमिशन टेम्पलेट है। यह अलग-अलग स्टाफ लॉगिन पर वास्तविक सुरक्षा लागू नहीं करता। वास्तविक enforcement के लिए अलग Firebase user accounts और प्रकाशित Firestore security rules आवश्यक हैं।':'Important: This is currently a local permission template. It does not enforce security across separate staff logins. Real enforcement requires individual Firebase user accounts and published Firestore security rules.',style:const TextStyle(fontSize:12,color:Colors.deepOrange)))),
    ]));
  }
}

class BusinessSettingsHubScreen extends StatelessWidget {
  final bool hindi;
  const BusinessSettingsHubScreen({super.key, required this.hindi});

  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    final entries = <(String,String,IconData,Color,Widget)>[
      (hi ? 'बिजनेस प्रोफाइल' : 'Business Profile', hi ? 'नाम, पता, संपर्क और GSTIN' : 'Name, address, contact and GSTIN', Icons.storefront_outlined, const Color(0xFF2563A6), BusinessProfileScreen(hindi: hi)),
      (hi ? 'मेरे बिजनेस' : 'My Businesses', hi ? 'अलग-अलग कारोबार और उनका डेटा' : 'Separate businesses and their data', Icons.store_mall_directory_outlined, const Color(0xFF16865A), BusinessManagerScreen(hindi: hi)),
      (hi ? 'बैकअप और रीस्टोर' : 'Backup & Restore', hi ? 'लोकल डेटा का JSON बैकअप' : 'Local data JSON backup', Icons.backup_outlined, const Color(0xFF7C3AED), BusinessBackupScreen(hindi: hi)),
      (hi ? 'क्लाउड सिंक' : 'Cloud Sync', hi ? 'मैनुअल क्लाउड अपलोड और रीस्टोर' : 'Manual cloud upload and restore', Icons.cloud_sync_outlined, const Color(0xFF0F8294), CloudSyncScreen(hindi: hi)),
      (hi ? 'डबल-एंट्री अकाउंटिंग' : 'Double-Entry Accounting', hi ? 'जर्नल एंट्री और ट्रायल बैलेंस' : 'Journal entries and trial balance', Icons.account_balance_outlined, const Color(0xFFD18A18), AccountingJournalScreen(hindi: hi)),
      (hi ? 'डेटा एक्सपोर्ट सेंटर' : 'Data Export Center', hi ? 'CSV, Excel-compatible CSV और JSON बैकअप' : 'CSV, Excel-compatible CSV and JSON backup', Icons.file_download_outlined, const Color(0xFF0F8294), BusinessExportCenterScreen(hindi: hi)),
      (hi ? 'लॉगिन एक्टिविटी' : 'Login Activity', hi ? 'अकाउंट के हाल के लॉगिन' : 'Recent account sign-ins', Icons.devices_outlined, const Color(0xFF16865A), LoginActivityScreen(hindi: hi)),
      (hi ? 'टीम रोल और परमिशन सेटअप' : 'Team Roles & Permission Setup', hi ? 'स्टाफ रोल और अनुमति प्रोफाइल' : 'Staff roles and permission profiles', Icons.admin_panel_settings_outlined, const Color(0xFF7C3AED), TeamAccessSetupScreen(hindi: hi)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'सभी सेटिंग्स' : 'Settings Center')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.tune_rounded, size: 34, color: Color(0xFF2563A6)),
          const SizedBox(height: 8),
          Text(hi ? 'बिजनेस और डेटा कंट्रोल' : 'Business & data controls', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(hi ? 'प्रोफाइल, बिजनेस, बैकअप और अकाउंटिंग के विकल्प एक जगह।' : 'Profile, businesses, backup and accounting options in one place.', style: const TextStyle(color: Colors.grey)),
        ]))),
        const SizedBox(height: 8),
        ...entries.map((e) => Card(child: ListTile(
          leading: CircleAvatar(backgroundColor: e.$4.withOpacity(.10), child: Icon(e.$3, color: e.$4)),
          title: Text(e.$1, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(e.$2),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => e.$5)),
        ))),
        const SizedBox(height: 8),
        Card(child: ListTile(
          leading: const Icon(Icons.info_outline, color: Colors.blueGrey),
          title: Text(hi ? 'टीम एक्सेस और मल्टी-डिवाइस लॉगिन' : 'Team access & multi-device login'),
          subtitle: Text(hi ? 'Owner, Manager और Employee permissions अगली सुरक्षित सेटअप प्रक्रिया में जोड़ी जाएँगी।' : 'Owner, Manager and Employee permissions need a secure access setup before activation.'),
        )),
      ]),
    );
  }
}

class _DashboardScreenState extends State<DashboardScreen> {
  int tab = 0;
  final Color blue = const Color(0xFF1769C2);

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    final labels = hi ? ['होम', 'बिक्री', 'पेमेंट', 'स्टॉक', 'ग्राहक'] : ['Home', 'Sales', 'Payments', 'Stock', 'Customers'];
    final pages = [
      _home(hi),
      TransactionManagerScreen(hindi: hi, mode: 'sale'),
      TransactionManagerScreen(hindi: hi, mode: 'payment'),
      ProductsScreen(hindi: hi),
      CustomerManagerScreen(hindi: hi),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('BHARAT BUSINESS SAATHI', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: blue)),
        actions: [
          IconButton(tooltip: hi ? 'खोजें' : 'Search', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartBusinessSearchScreen(hindi: hi))), icon: const Icon(Icons.search)),
          IconButton(tooltip: hi ? 'सूचनाएँ' : 'Notifications', onPressed: () => _notice(hi ? 'अभी कोई नई सूचना नहीं है।' : 'No new notifications.'), icon: const Icon(Icons.notifications_none)),
          IconButton(tooltip: hi ? 'मेरे बिजनेस' : 'My Businesses', onPressed: () async { final changed=await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => BusinessManagerScreen(hindi: hi))); if(changed==true&&mounted)setState((){}); }, icon: const Icon(Icons.store_mall_directory_outlined)),
        ],
      ),
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: [
          for (int i = 0; i < 5; i++)
            NavigationDestination(
              icon: Icon([Icons.home_outlined, Icons.point_of_sale_outlined, Icons.account_balance_wallet_outlined, Icons.inventory_2_outlined, Icons.people_outline][i]),
              selectedIcon: Icon([Icons.home_rounded, Icons.point_of_sale_rounded, Icons.account_balance_wallet_rounded, Icons.inventory_2_rounded, Icons.people_rounded][i]),
              label: labels[i],
            ),
        ],
      ),
    );
  }

  Widget _home(bool hi) => FutureBuilder<List<dynamic>>(
    future: Future.wait([
      BusinessDatabase.instance.getTransactions(),
      BusinessDatabase.instance.getInvoices(),
      BusinessDatabase.instance.getCustomers(),
      BusinessDatabase.instance.getProducts(),
      BusinessDatabase.instance.getExpenses(),
      BusinessDatabase.instance.getBusinessProfile(),
    ]),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Center(child: Text(hi ? 'डैशबोर्ड डेटा लोड नहीं हो पाया।' : 'Could not load dashboard data.'));
      }
      final tx = snapshot.data![0] as List<Map<String, Object?>>;
      final invoices = snapshot.data![1] as List<Map<String, Object?>>;
      final customers = snapshot.data![2] as List<Map<String, Object?>>;
      final products = snapshot.data![3] as List<Map<String, Object?>>;
      final expenses = snapshot.data![4] as List<Map<String, Object?>>;
      final profile = snapshot.data![5] as Map<String, Object?>?;
      final now = DateTime.now();
      bool isToday(Object? value) {
        final date = DateTime.tryParse(value?.toString() ?? '');
        return date != null && date.year == now.year && date.month == now.month && date.day == now.day;
      }
      final todaySales = tx.where((r) => r['kind'] == 'sale' && isToday(r['created_at']))
          .fold<double>(0, (sum, r) => sum + ((r['amount'] as num?)?.toDouble() ?? 0));
      final todayExpenses = expenses.where((r) => isToday(r['created_at']))
          .fold<double>(0, (sum, r) => sum + ((r['amount'] as num?)?.toDouble() ?? 0));
      final due = invoices.fold<double>(0, (sum, r) {
        final amount = (r['amount'] as num?)?.toDouble() ?? 0;
        final paid = (r['paid'] as num?)?.toDouble() ?? 0;
        return sum + (amount - paid).clamp(0, double.infinity).toDouble();
      });
      final lowProducts = products.where((r) => ((r['quantity'] as num?)?.toInt() ?? 0) <= 5).toList();
      final money = (double value) => '₹${value.toStringAsFixed(0)}';
      final businessName = (profile?['name'] as String?)?.trim();
      final tips = <String>[
        if (lowProducts.isNotEmpty)
          (hi ? '${lowProducts.length} प्रोडक्ट का स्टॉक 5 या उससे कम है। खरीदने से पहले उनकी वास्तविक जरूरत जाँचें।' : '${lowProducts.length} products have stock of 5 or less. Review demand before restocking.'),
        if (due > 0)
          (hi ? 'ग्राहकों से ${money(due)} लेना बाकी है। बकाया इनवॉइस देखकर फॉलो-अप करें।' : '${money(due)} is outstanding from customers. Review unpaid invoices and follow up.'),
        if (todaySales == 0 && todayExpenses == 0 && tx.isEmpty && invoices.isEmpty)
          (hi ? 'अपनी पहली बिक्री, ग्राहक और खर्च दर्ज करें। फिर यहाँ आपका दैनिक बिजनेस विश्लेषण दिखेगा।' : 'Add your first sale, customer and expense to start seeing daily business insights here.'),
        if (todaySales > 0)
          (hi ? 'आज दर्ज बिक्री ${money(todaySales)} है। सभी बिक्री एंट्री दिन के अंत में मिलाएँ।' : 'Recorded sales today are ${money(todaySales)}. Reconcile entries at the end of the day.'),
        if (todayExpenses > 0)
          (hi ? 'आज दर्ज खर्च ${money(todayExpenses)} है। रसीदों से मिलान कर लें।' : 'Recorded expenses today are ${money(todayExpenses)}. Reconcile them with receipts.'),
        if (lowProducts.isEmpty && due <= 0 && todaySales <= 0 && todayExpenses <= 0 && tx.isNotEmpty)
          (hi ? 'मौजूदा रिकॉर्ड में कोई बड़ी चेतावनी नहीं दिख रही। नियमित रूप से एंट्री अपडेट करते रहें।' : 'No major flags in the current records. Keep entries up to date.'),
      ];
      return RefreshIndicator(
        onRefresh: () async { setState(() {}); await Future<void>.delayed(const Duration(milliseconds: 250)); },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1769C2), Color(0xFF0B3B73)]),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: blue.withOpacity(.20), blurRadius: 18, offset: const Offset(0, 8))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(hi ? 'नमस्ते! 👋' : 'Welcome! 👋', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Colors.white))),
                  const Icon(Icons.storefront_rounded, color: Colors.white, size: 30),
                ]),
                const SizedBox(height: 5),
                Text(hi ? 'आज अपने कारोबार की सही स्थिति देखें।' : 'See what is happening in your business today.', style: TextStyle(color: Colors.white.withOpacity(.86), fontSize: 12)),
                const SizedBox(height: 14),
                Text(businessName == null || businessName.isEmpty ? (hi ? 'मेरा बिजनेस' : 'My Business') : businessName,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                Text(hi ? 'आपके सेव किए गए रिकॉर्ड के आधार पर' : 'Based on your saved records',
                    style: TextStyle(color: Colors.white.withOpacity(.78), fontSize: 11)),
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _metric(hi ? 'आज की बिक्री' : "Today's sales", money(todaySales), Icons.trending_up, const Color(0xFF1769C2))),
              const SizedBox(width: 10),
              Expanded(child: _metric(hi ? 'आज का खर्च' : "Today's expenses", money(todayExpenses), Icons.receipt_long_outlined, const Color(0xFFE49A25))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _metric(hi ? 'लेना बाकी' : 'To collect', money(due), Icons.account_balance_wallet_outlined, const Color(0xFF16865A))),
              const SizedBox(width: 10),
              Expanded(child: _metric(hi ? 'कम स्टॉक' : 'Low stock', '${lowProducts.length}', Icons.inventory_2_outlined, const Color(0xFF8B63B5))),
            ]),
            const SizedBox(height: 10),
            _metric(hi ? 'कुल ग्राहक' : 'Total customers', '${customers.length}', Icons.people_outline, const Color(0xFF4778C7)),
            const SizedBox(height: 20),
            Row(children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED)),
              const SizedBox(width: 8),
              Expanded(child: Text(hi ? 'आपका Daily Business Intelligence' : 'Your Daily Business Intelligence', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF142B4A)))),
            ]),
            const SizedBox(height: 4),
            Text(hi ? 'रिकॉर्ड से मिले संकेत और काम के अगले कदम' : 'Practical next steps based on your records', style: const TextStyle(fontSize: 11, color: Color(0xFF718096))),
            const SizedBox(height: 8),
            ...tips.map((tip) => Card(
              margin: const EdgeInsets.only(bottom: 7),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.lightbulb_outline, color: Color(0xFF7C3AED)),
                title: Text(tip, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            )),
            Card(child: ListTile(
              leading: const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED)),
              title: Text(hi ? 'पूरा बिजनेस AI विश्लेषण' : 'Full Business AI Insights', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(hi ? 'बिक्री, स्टॉक, खर्च और बकाया की जाँच करें' : 'Review sales, stock, expenses and dues'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessAssistantScreen(hindi: hi))),
            )),
            const SizedBox(height: 12),
            Text(hi ? 'क्विक एक्शन' : 'Quick actions', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF142B4A))),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 9, crossAxisSpacing: 9, childAspectRatio: 2.2,
              children: [
                _action(hi ? 'नया ग्राहक' : 'Add customer', Icons.person_add_alt_1, () => setState(() => tab = 4)),
                _action(hi ? 'बिक्री एंट्री' : 'Add sale', Icons.add_shopping_cart, () => setState(() => tab = 1)),
                _action(hi ? 'पेमेंट एंट्री' : 'Add payment', Icons.payments_outlined, () => setState(() => tab = 2)),
                _action(hi ? 'स्टॉक देखें' : 'View stock', Icons.inventory_2_outlined, () => setState(() => tab = 3)),
              ],
            ),
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: Icon(Icons.more_horiz, color: blue),
              title: Text(hi ? 'More सुविधाएँ' : 'More features', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(hi ? 'रिपोर्ट, सप्लायर, बिलिंग और सेटिंग्स' : 'Reports, suppliers, billing and settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showMore(hi),
            )),
          ],
        ),
      );
    },
  );

  Widget _metric(String label, String value, IconData icon, Color color) => Card(
    margin: EdgeInsets.zero,
    elevation: 1.2,
    shadowColor: color.withOpacity(.10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: color.withOpacity(.12))),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withOpacity(.10), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 21)),
          const Spacer(),
          Icon(Icons.more_horiz, color: color.withOpacity(.55), size: 20),
        ]),
        const SizedBox(height: 13),
        Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF142B4A))),
        const SizedBox(height: 3),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
      ]),
    ),
  );

  Widget _action(String label, IconData icon, VoidCallback onTap) => Card(
    clipBehavior: Clip.antiAlias,
    elevation: 1.5,
    shadowColor: blue.withOpacity(.10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: blue.withOpacity(.08))),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFEAF3FF), Color(0xFFDCEBFF)]),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: blue, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF183452)))),
          Icon(Icons.arrow_forward_ios_rounded, size: 13, color: blue.withOpacity(.65)),
        ]),
      ),
    ),
  );

  Widget _module(String title, String subtitle, IconData icon) => Center(
    child: Padding(padding: const EdgeInsets.all(26), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 58, color: blue),
      const SizedBox(height: 14),
      Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF718096))),
      const SizedBox(height: 12),
      const Text('Phase 1 foundation', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
    ])),
  );

  
void _showMore(bool hi) {
    final items = <(String, String, IconData, Color)>[
      (hi ? 'पेमेंट बाकी' : 'Payments Due', hi ? 'ग्राहकों से लेना बाकी' : 'Outstanding customer invoices', Icons.pending_actions_outlined, const Color(0xFFD97706)),
      (hi ? 'स्मार्ट पेमेंट डैशबोर्ड' : 'Smart Payment Dashboard', hi ? 'प्राप्त, किए गए पेमेंट और बकाया का विश्लेषण' : 'Received, outgoing and due payment insights', Icons.account_balance_wallet_rounded, const Color(0xFF16865A)),
      (hi ? 'स्मार्ट बिजनेस सर्च' : 'Smart Business Search', hi ? 'ग्राहक, पेमेंट, स्टॉक और बिल खोजें' : 'Find customers, payments, stock and bills', Icons.search_rounded, const Color(0xFF2563A6)),
      (hi ? 'ग्राहक फॉलो-अप' : 'Customer Follow-up', hi ? 'बकाया इनवॉइस वाले ग्राहक' : 'Customers with unpaid invoices', Icons.person_search_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस हेल्थ स्कोर' : 'Business Health Score', hi ? 'रिकॉर्ड और बिजनेस संकेतक' : 'Record and business indicators', Icons.health_and_safety_outlined, const Color(0xFF0F8294)),
      (hi ? 'स्मार्ट स्टॉक अलर्ट' : 'Smart Inventory Alerts', hi ? 'कम और खत्म होते स्टॉक की चेतावनी' : 'Low and out-of-stock product alerts', Icons.notification_important_outlined, const Color(0xFFD18A18)),
      (hi ? 'ग्राहक खरीद इतिहास' : 'Customer Purchase History', hi ? 'हर ग्राहक के इनवॉइस और खरीद रिकॉर्ड' : 'Invoices and purchase records by customer', Icons.history_rounded, const Color(0xFF2563A6)),
      (hi ? 'कमाई विश्लेषण' : 'Profit Analysis', hi ? 'दर्ज बिल, खरीद और खर्च का अंतर' : 'Compare recorded invoices, purchases and expenses', Icons.query_stats_rounded, const Color(0xFF16865A)),
      (hi ? 'इनवॉइस बकाया अवधि' : 'Invoice Due Aging', hi ? 'कितने दिनों से भुगतान बाकी है' : 'Group unpaid invoices by age', Icons.timelapse_rounded, const Color(0xFFD18A18)),
      (hi ? 'सप्लायर खरीद इतिहास' : 'Supplier Purchase History', hi ? 'सप्लायर के अनुसार खरीद रिकॉर्ड' : 'Purchases grouped by supplier', Icons.local_shipping_outlined, const Color(0xFF2563A6)),
      (hi ? 'खर्च कैटेगरी सारांश' : 'Expense Category Summary', hi ? 'किस कैटेगरी में कितना खर्च' : 'See spending by category', Icons.pie_chart_outline_rounded, const Color(0xFF16865A)),
      (hi ? 'स्टॉक वैल्यूएशन' : 'Stock Valuation', hi ? 'मौजूदा स्टॉक की अनुमानित कीमत' : 'Estimated value of current stock', Icons.price_check_outlined, const Color(0xFF16865A)),
      (hi ? '7 दिन की बिक्री ट्रेंड' : '7-Day Sales Trend', hi ? 'दिन के अनुसार इनवॉइस राशि' : 'Invoice totals by day', Icons.show_chart_rounded, const Color(0xFF2563A6)),
      (hi ? 'बिजनेस डेटा चेक' : 'Business Data Check', hi ? 'खाली या अधूरी जानकारी पहचानें' : 'Find blank or incomplete fields', Icons.fact_check_outlined, const Color(0xFFD18A18)),
      (hi ? 'स्मार्ट रिमाइंडर सेंटर' : 'Smart Reminder Center', hi ? 'बकाया पेमेंट और कम स्टॉक' : 'Payment follow-ups and low stock', Icons.notifications_active_outlined, const Color(0xFFD97706)),
      (hi ? 'कैश फ्लो विश्लेषण' : 'Cash Flow Analysis', hi ? 'इस महीने का आवक-जावक हिसाब' : 'Monthly incoming and outgoing summary', Icons.account_balance_wallet_outlined, const Color(0xFF16865A)),
      (hi ? 'कोटेशन मेकर' : 'Quotation Maker', hi ? 'ग्राहक के लिए PDF कोटेशन' : 'Create and share price quotations', Icons.request_quote_outlined, const Color(0xFF2563A6)),
      (hi ? 'टॉप ग्राहक इनसाइट्स' : 'Top Customer Insights', hi ? 'सबसे अधिक बिलिंग वाले ग्राहक' : 'Rank customers by invoiced value', Icons.leaderboard_outlined, const Color(0xFF16865A)),
      (hi ? 'दोबारा आने वाले ग्राहक' : 'Repeat Customer Insights', hi ? 'बार-बार बिलिंग वाले ग्राहक' : 'See customers with repeat invoices', Icons.people_alt_outlined, const Color(0xFF2563A6)),
      (hi ? 'मासिक तुलना' : 'Monthly Comparison', hi ? 'इस और पिछले महीने का डेटा' : 'Compare this month with last month', Icons.compare_arrows_rounded, const Color(0xFFD18A18)),
      (hi ? 'स्टॉक मूवमेंट इनसाइट्स' : 'Stock Movement Insights', hi ? 'स्टॉक में जोड़े और घटाए गए यूनिट' : 'Units added and reduced over time', Icons.swap_vert_circle_outlined, const Color(0xFF0F8294)),
      (hi ? 'खरीद ऑर्डर इनसाइट्स' : 'Purchase Order Insights', hi ? 'पेंडिंग और प्राप्त ऑर्डर का सार' : 'Pending and received order summary', Icons.assignment_turned_in_outlined, const Color(0xFF2563A6)),
      (hi ? 'कर्मचारी अटेंडेंस इनसाइट्स' : 'Employee Attendance Insights', hi ? 'कर्मचारियों की उपस्थिति का सार' : 'Attendance summary by employee', Icons.fact_check_outlined, const Color(0xFF16865A)),
      (hi ? 'सप्लायर पेमेंट इनसाइट्स' : 'Supplier Payment Insights', hi ? 'सप्लायर को किए गए भुगतान का विश्लेषण' : 'Analyze supplier payments', Icons.payments_outlined, const Color(0xFF16865A)),
      (hi ? 'सैलरी पेमेंट इनसाइट्स' : 'Salary Payment Insights', hi ? 'कर्मचारियों की सैलरी का विश्लेषण' : 'Analyze salary payments', Icons.account_balance_wallet_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस एक्टिविटी टाइमलाइन' : 'Business Activity Timeline', hi ? 'कारोबार की हाल की गतिविधियाँ' : 'Recent business activity in one timeline', Icons.timeline_outlined, const Color(0xFF2563A6)),
      (hi ? 'प्रोडक्ट परफॉर्मेंस' : 'Product Performance Insights', hi ? 'प्रोडक्ट और मौजूदा स्टॉक वैल्यू' : 'Product inventory value and movement', Icons.inventory_outlined, const Color(0xFF0F8294)),
      (hi ? 'ग्राहक बकाया इनसाइट्स' : 'Customer Balance Insights', hi ? 'ग्राहक के अनुसार कुल बकाया' : 'Outstanding balance by customer', Icons.account_balance_wallet_outlined, const Color(0xFFD18A18)),
      (hi ? 'स्मार्ट एरर डिटेक्शन' : 'Smart Fraud & Error Detection', hi ? 'रिकॉर्ड की संभावित गड़बड़ियां' : 'Flag suspicious data inconsistencies', Icons.security_outlined, const Color(0xFFD97706)),
      (hi ? 'प्रतिस्पर्धी और मार्केट इनसाइट्स' : 'Competitor & Market Insights', hi ? 'मार्केट कीमतें दर्ज करें और तुलना करें' : 'Record market prices and compare with your products', Icons.store_mall_directory_outlined, const Color(0xFF0F8294)),
            (hi ? 'AI बिक्री अनुमान' : 'AI Sales Forecast', hi ? 'पिछले रिकॉर्ड से बिक्री रन-रेट अनुमान' : 'Estimate sales run-rate from saved invoices', Icons.trending_up_rounded, const Color(0xFF2563A6)),
      (hi ? 'AI ग्राहक वापसी संकेत' : 'AI Customer Win-back', hi ? 'पुराने ग्राहकों के फॉलो-अप संकेत' : 'Follow-up signals for past customers', Icons.person_search_outlined, const Color(0xFF16865A)),
      (hi ? 'AI खर्च असामान्यता' : 'AI Expense Spike Signals', hi ? 'कैटेगरी औसत से अधिक खर्च' : 'Expenses high vs category history', Icons.warning_amber_rounded, const Color(0xFFD97706)),
      (hi ? 'AI स्टॉक रीऑर्डर सलाह' : 'AI Stock Reorder Advisor', hi ? 'स्टॉक मूवमेंट के आधार पर समीक्षा' : 'Review stock using recorded outflow', Icons.inventory_2_outlined, const Color(0xFF0F8294)),
      (hi ? 'डबल-एंट्री अकाउंटिंग' : 'Double-Entry Accounting', hi ? 'Debit-Credit जर्नल और ट्रायल बैलेंस' : 'Balanced debit-credit journal and trial balance', Icons.account_balance_outlined, const Color(0xFF2563A6)),
       (hi ? 'डिजिटल प्रोडक्ट कैटलॉग' : 'Digital Product Catalog', hi ? 'उत्पाद सूची कॉपी करके शेयर करें' : 'Copy and share your product list', Icons.storefront_outlined, const Color(0xFF2563A6)),
       (hi ? 'ग्राहक लॉयल्टी इनसाइट्स' : 'Customer Loyalty Insights', hi ? 'बार-बार खरीदने वाले ग्राहक पहचानें' : 'Identify repeat and high-value customers', Icons.loyalty_outlined, const Color(0xFF16865A)),
       (hi ? 'ग्राहक सेगमेंट' : 'Customer Segments', hi ? 'ग्राहकों को समूहों में बाँटें' : 'Group customers by invoice activity', Icons.groups_2_outlined, const Color(0xFF0F8294)),
       (hi ? 'GST रिकॉर्ड तैयारी चेक' : 'GST Record Readiness Check', hi ? 'प्रोफाइल और इनवॉइस रिकॉर्ड जाँचें' : 'Check profile and invoice completeness', Icons.fact_check_outlined, const Color(0xFFD97706)),
       (hi ? 'बिजनेस टास्क मैनेजर' : 'Business Task Manager', hi ? 'काम और डेडलाइन ट्रैक करें' : 'Track tasks, priorities and deadlines', Icons.task_alt, const Color(0xFF2563A6)),
      (hi ? 'सर्विस और अपॉइंटमेंट' : 'Service & Appointment Manager', hi ? 'ग्राहक बुकिंग और सर्विस स्थिति' : 'Customer bookings and service status', Icons.event_available_outlined, const Color(0xFF16865A)),
      (hi ? 'बिजनेस डॉक्यूमेंट वॉल्ट' : 'Business Document Vault', hi ? 'दस्तावेज नाम और रेफरेंस सेव करें' : 'Save document names and references', Icons.folder_outlined, const Color(0xFF7C3AED)),
      (hi ? 'वारंटी और आफ्टर-सेल्स' : 'Warranty & After-Sales', hi ? 'वारंटी और सर्विस फॉलोअप ट्रैक करें' : 'Track warranties and service follow-ups', Icons.verified_outlined, const Color(0xFFD18A18)),
      (hi ? 'ऑनलाइन ऑर्डर मैनेजर' : 'Online Order Manager', hi ? 'ऑर्डर से डिलीवरी तक स्थिति ट्रैक करें' : 'Track orders from confirmation to delivery', Icons.shopping_cart_checkout, const Color(0xFF2563A6)),
      (hi ? 'डिलीवरी ट्रैकर' : 'Delivery Tracker', hi ? 'कूरियर और ट्रैकिंग अपडेट सेव करें' : 'Save courier and tracking updates', Icons.local_shipping_outlined, const Color(0xFF16865A)),
      (hi ? 'रिटर्न और रिफंड मैनेजर' : 'Returns & Refunds Manager', hi ? 'रिटर्न रिक्वेस्ट और रिफंड स्थिति' : 'Track return requests and refund status', Icons.assignment_return_outlined, const Color(0xFFD18A18)),
      (hi ? 'स्टाफ रोल मैनेजर' : 'Staff Role Manager', hi ? 'कर्मचारी जिम्मेदारी और स्थिति' : 'Track staff roles and work status', Icons.badge_outlined, const Color(0xFF7C3AED)),
      (hi ? 'ग्राहक शिकायत मैनेजर' : 'Customer Complaint Manager', hi ? 'शिकायत और समाधान की स्थिति ट्रैक करें' : 'Track customer issues and resolutions', Icons.support_agent, const Color(0xFFD97706)),
      (hi ? 'मार्केटिंग कैंपेन ट्रैकर' : 'Marketing Campaign Tracker', hi ? 'प्रचार अभियान और बजट रिकॉर्ड करें' : 'Record marketing campaigns and budgets', Icons.campaign_outlined, const Color(0xFF7C3AED)),
      (hi ? 'बिजनेस लक्ष्य और टारगेट' : 'Business Goals & Targets', hi ? 'कारोबार के लक्ष्य और प्रगति' : 'Track business targets and progress', Icons.flag_outlined, const Color(0xFF16865A)),
      (hi ? 'बिजनेस एसेट रजिस्टर' : 'Business Asset Register', hi ? 'उपकरण और संपत्ति का रिकॉर्ड' : 'Register equipment and business assets', Icons.inventory_2_outlined, const Color(0xFF2563A6)),
      (hi ? 'वेंडर कॉन्ट्रैक्ट ट्रैकर' : 'Vendor Contract Tracker', hi ? 'सप्लायर एग्रीमेंट और रिन्यूअल' : 'Track vendor agreements and renewals', Icons.description_outlined, const Color(0xFF0F8294)),
      (hi ? 'रेकरिंग पेमेंट ट्रैकर' : 'Recurring Payment Tracker', hi ? 'बार-बार होने वाले पेमेंट की देय तारीख' : 'Track recurring bills and due dates', Icons.autorenew_rounded, const Color(0xFFD18A18)),
      (hi ? 'सेल्स रिटर्न एनालिसिस' : 'Sales Return Analysis', hi ? 'रिटर्न रिकॉर्ड और स्टेटस का सारांश' : 'Summary of return records and statuses', Icons.assignment_return_outlined, const Color(0xFFD18A18)),
      (hi ? 'सप्लायर परफॉर्मेंस' : 'Supplier Performance Insights', hi ? 'खरीद और भुगतान का सप्लायर-वार सारांश' : 'Supplier-wise purchase and payment summary', Icons.assessment_outlined, const Color(0xFF16865A)),
      (hi ? 'परचेज प्लानिंग असिस्टेंट' : 'Purchase Planning Assistant', hi ? 'कम स्टॉक के आधार पर खरीद सुझाव' : 'Replenishment review based on low stock', Icons.shopping_bag_outlined, const Color(0xFF2563A6)),
      (hi ? 'बिजनेस परफॉर्मेंस डैशबोर्ड' : 'Business Performance Dashboard', hi ? 'बिक्री, खरीद, खर्च और बकाया सारांश' : 'Sales, purchases, expenses and dues summary', Icons.insights_outlined, const Color(0xFF7C3AED)),
      (hi ? 'कस्टमर ड्यू फॉलोअप' : 'Customer Due Follow-up', hi ? '7 दिन से पुराने बकाया इनवॉइस' : 'Outstanding invoices older than 7 days', Icons.notifications_active_outlined, const Color(0xFFD18A18)),
      (hi ? 'डेली कैश समरी' : 'Daily Cash Summary', hi ? 'आज की बिक्री, पेमेंट और खर्च' : 'Today’s sales, payments and expenses', Icons.point_of_sale_outlined, const Color(0xFF16865A)),
      (hi ? 'स्टॉक हेल्थ डैशबोर्ड' : 'Stock Health Dashboard', hi ? 'कम स्टॉक और स्टॉक वैल्यू' : 'Low stock and estimated stock value', Icons.inventory_outlined, const Color(0xFF2563A6)),
      (hi ? 'इनवॉइस कलेक्शन इनसाइट्स' : 'Invoice Collection Insights', hi ? 'प्राप्त और बाकी इनवॉइस राशि' : 'Collected and outstanding invoice amounts', Icons.account_balance_wallet_outlined, const Color(0xFF7C3AED)),
      (hi ? 'परचेज ऑर्डर मैनेजर' : 'Purchase Order Manager', hi ? 'सप्लायर को खरीद ऑर्डर और डिलीवरी ट्रैक करें' : 'Track supplier purchase orders and deliveries', Icons.receipt_long_outlined, const Color(0xFF2563A6)),
      (hi ? 'सप्लायर कोटेशन ट्रैकर' : 'Supplier Quotation Tracker', hi ? 'अलग-अलग सप्लायर की कीमत और शर्तें रिकॉर्ड करें' : 'Record supplier quotes, prices and terms', Icons.compare_arrows_rounded, const Color(0xFF16865A)),
      (hi ? 'सेल्स लीड और CRM' : 'Sales Leads & CRM', hi ? 'नए ग्राहक और फॉलोअप की स्थिति मैनेज करें' : 'Manage prospects and follow-up status', Icons.person_search_outlined, const Color(0xFF7C3AED)),
      (hi ? 'स्टॉक ट्रांसफर लॉग' : 'Stock Transfer Log', hi ? 'गोदाम या दुकान के बीच स्टॉक मूवमेंट रिकॉर्ड करें' : 'Record stock movement between locations', Icons.move_to_inbox_outlined, const Color(0xFFD18A18)),
      (hi ? 'ग्राहक फीडबैक और रिव्यू' : 'Customer Feedback & Reviews', hi ? 'ग्राहक की रेटिंग और सुझाव रिकॉर्ड करें' : 'Record customer ratings and feedback', Icons.rate_review_outlined, const Color(0xFF16865A)),
      (hi ? 'सप्लायर इश्यू ट्रैकर' : 'Supplier Issue Tracker', hi ? 'सप्लायर से जुड़ी समस्याएँ और समाधान ट्रैक करें' : 'Track supplier issues and resolutions', Icons.report_problem_outlined, const Color(0xFFD97706)),
      (hi ? 'स्टाफ शिफ्ट प्लानर' : 'Staff Shift Planner', hi ? 'कर्मचारियों की शिफ्ट और जिम्मेदारी तय करें' : 'Plan staff shifts and responsibilities', Icons.calendar_month_outlined, const Color(0xFF2563A6)),
      (hi ? 'बिजनेस चेकलिस्ट' : 'Business Checklist', hi ? 'रोज़ के जरूरी कामों की सूची बनाएँ' : 'Create and track business checklists', Icons.checklist_outlined, const Color(0xFF7C3AED)),
      (hi ? 'क्लाउड सिंक' : 'Cloud Sync', hi ? 'बिजनेस डेटा का क्लाउड बैकअप और रीस्टोर' : 'Back up and restore business data in the cloud', Icons.cloud_sync_outlined, const Color(0xFF2563A6)),
(hi ? 'मेरे बिजनेस' : 'My Businesses', hi ? 'अलग-अलग कारोबार मैनेज करें' : 'Manage separate businesses', Icons.store_mall_directory_outlined, const Color(0xFF1769C2)),
      (hi ? 'बैकअप और रीस्टोर' : 'Backup & Restore', hi ? 'डेटा सुरक्षित करें और वापस लाएं' : 'Save and restore business data', Icons.backup_outlined, const Color(0xFF2563A6)),
      (hi ? 'ग्राहक लेजर' : 'Customer Ledger', hi ? 'ग्राहक के बिल और बकाया' : 'Customer bills and outstanding balance', Icons.menu_book_outlined, const Color(0xFF16865A)),
      (hi ? 'सप्लायर लेजर' : 'Supplier Ledger', hi ? 'सप्लायर की खरीद का हिसाब' : 'Supplier purchase account', Icons.receipt_long_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस AI सहायक' : 'Business AI Assistant', hi ? 'रिकॉर्ड पर आधारित सुझाव' : 'Insights from saved records', Icons.auto_awesome, const Color(0xFF7C3AED)),
      (hi ? 'AI खर्च समीक्षा' : 'AI Expense Review', hi ? 'खर्च की कैटेगरी का विश्लेषण' : 'Analyze expense categories', Icons.query_stats_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस ज्ञान केंद्र' : 'Business Knowledge Center', hi ? 'बिजनेस चलाने की उपयोगी जानकारी' : 'Practical business learning', Icons.school_outlined, const Color(0xFF0F8294)),
      (hi ? 'खरीदारी' : 'Purchases', hi ? 'खरीद रिकॉर्ड और ऑर्डर' : 'Purchase records and orders', Icons.shopping_bag_outlined, const Color(0xFF1769C2)),
      (hi ? 'खरीद ऑर्डर' : 'Purchase Orders', hi ? 'सप्लायर को ऑर्डर और प्राप्ति ट्रैक करें' : 'Create supplier orders and track receipts', Icons.assignment_outlined, const Color(0xFF2563A6)),
      (hi ? 'स्टॉक हिस्ट्री' : 'Stock History', hi ? 'स्टॉक में हर बदलाव का रिकॉर्ड' : 'Track every stock change', Icons.swap_vert_circle_outlined, const Color(0xFF0F8294)),
      (hi ? 'सप्लायर' : 'Suppliers', hi ? 'सप्लायर और पेमेंट' : 'Suppliers and payments', Icons.local_shipping_outlined, const Color(0xFF16865A)),
      (hi ? 'बिलिंग' : 'Billing', hi ? 'बिल और इनवॉइस' : 'Bills and invoices', Icons.receipt_long_outlined, const Color(0xFFC66A16)),
      (hi ? 'रिपोर्ट' : 'Reports', hi ? 'बिक्री और खर्च का सार' : 'Sales and expense summaries', Icons.analytics_outlined, const Color(0xFF7445C5)),
      (hi ? 'कर्मचारी' : 'Employees', hi ? 'टीम की जानकारी' : 'Team information', Icons.badge_outlined, const Color(0xFF0F8294)),
      (hi ? 'सैलरी' : 'Salary', hi ? 'वेतन रिकॉर्ड' : 'Salary records', Icons.payments_outlined, const Color(0xFFB45309)),
      (hi ? 'GST और टैक्स' : 'GST & Tax', hi ? 'टैक्स से जुड़ी जानकारी' : 'Tax-related information', Icons.account_balance_outlined, const Color(0xFF475569)),
      (hi ? 'AI Assistant' : 'AI Assistant', hi ? 'बिजनेस के लिए स्मार्ट मदद' : 'Smart help for your business', Icons.auto_awesome, const Color(0xFF7C3AED)),
      (hi ? 'खर्च' : 'Expenses', hi ? 'खर्च और कैटेगरी रिकॉर्ड' : 'Track expenses by category', Icons.money_off_csred_outlined, const Color(0xFFB45309)),
      (hi ? 'बिजनेस प्रोफाइल' : 'Business Profile', hi ? 'नाम, पता, मोबाइल और GSTIN' : 'Name, address, phone and GSTIN', Icons.storefront_outlined, const Color(0xFF2563A6)),
      (hi ? 'सेटिंग्स' : 'Settings', hi ? 'ऐप और बिजनेस सेटिंग्स' : 'App and business settings', Icons.settings_outlined, const Color(0xFF2563A6)),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(alignment: Alignment.centerLeft, child: Text(hi ? 'More सुविधाएँ' : 'More features', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF142B4A)))),
              const SizedBox(height: 5),
              Align(alignment: Alignment.centerLeft, child: Text(hi ? 'अपने कारोबार के सभी टूल एक जगह देखें' : 'Explore business tools in one place', style: const TextStyle(fontSize: 12, color: Color(0xFF718096)))),
              const SizedBox(height: 14),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.55),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final color = item.$4;
                    return Card(
                      margin: EdgeInsets.zero,
                      elevation: 1,
                      shadowColor: color.withOpacity(.12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withOpacity(.12))),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () async {
                          Navigator.pop(sheetContext);
                          final name = item.$1;
                          if (name == (hi ? 'पेमेंट बाकी' : 'Payments Due')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi, dueOnly: true)));
                          } else if (name == (hi ? 'स्मार्ट पेमेंट डैशबोर्ड' : 'Smart Payment Dashboard')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartPaymentDashboardScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट बिजनेस सर्च' : 'Smart Business Search')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartBusinessSearchScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक फॉलो-अप' : 'Customer Follow-up')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerFollowUpScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस हेल्थ स्कोर' : 'Business Health Score')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessHealthScoreScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट स्टॉक अलर्ट' : 'Smart Inventory Alerts')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartInventoryAlertsScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक खरीद इतिहास' : 'Customer Purchase History')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerPurchaseHistoryScreen(hindi: hi)));
                          } else if (name == (hi ? 'कमाई विश्लेषण' : 'Profit Analysis')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfitAnalysisScreen(hindi: hi)));
                          } else if (name == (hi ? 'इनवॉइस बकाया अवधि' : 'Invoice Due Aging')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDueAgingScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर खरीद इतिहास' : 'Supplier Purchase History')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierPurchaseHistoryScreen(hindi: hi)));
                          } else if (name == (hi ? 'खर्च कैटेगरी सारांश' : 'Expense Category Summary')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExpenseCategorySummaryScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्टॉक वैल्यूएशन' : 'Stock Valuation')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => StockValuationScreen(hindi: hi)));
                          } else if (name == (hi ? '7 दिन की बिक्री ट्रेंड' : '7-Day Sales Trend')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalesTrendScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस डेटा चेक' : 'Business Data Check')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessDataCheckScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट रिमाइंडर सेंटर' : 'Smart Reminder Center')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartReminderCenterScreen(hindi: hi)));
                          } else if (name == (hi ? 'कैश फ्लो विश्लेषण' : 'Cash Flow Analysis')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CashFlowAnalysisScreen(hindi: hi)));
                          } else if (name == (hi ? 'कोटेशन मेकर' : 'Quotation Maker')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuotationMakerScreen(hindi: hi)));
                          } else if (name == (hi ? 'टॉप ग्राहक इनसाइट्स' : 'Top Customer Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => TopCustomerInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'दोबारा आने वाले ग्राहक' : 'Repeat Customer Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => RepeatCustomerInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'मासिक तुलना' : 'Monthly Comparison')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => MonthlyComparisonScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्टॉक मूवमेंट इनसाइट्स' : 'Stock Movement Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => StockMovementInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'खरीद ऑर्डर इनसाइट्स' : 'Purchase Order Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => PurchaseOrderInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'कर्मचारी अटेंडेंस इनसाइट्स' : 'Employee Attendance Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmployeeAttendanceInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर पेमेंट इनसाइट्स' : 'Supplier Payment Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierPaymentInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'सैलरी पेमेंट इनसाइट्स' : 'Salary Payment Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalaryPaymentInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस एक्टिविटी टाइमलाइन' : 'Business Activity Timeline')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessActivityTimelineScreen(hindi: hi)));
                          } else if (name == (hi ? 'प्रोडक्ट परफॉर्मेंस' : 'Product Performance Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductPerformanceInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक बकाया इनसाइट्स' : 'Customer Balance Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerBalanceInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट एरर डिटेक्शन' : 'Smart Fraud & Error Detection')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartFraudErrorDetectionScreen(hindi: hi)));
                          } else if (name == (hi ? 'प्रतिस्पर्धी और मार्केट इनसाइट्स' : 'Competitor & Market Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompetitorMarketInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI बिक्री अनुमान' : 'AI Sales Forecast')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiSalesForecastScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI ग्राहक वापसी संकेत' : 'AI Customer Win-back')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiCustomerWinbackScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI खर्च असामान्यता' : 'AI Expense Spike Signals')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiExpenseSpikeScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI स्टॉक रीऑर्डर सलाह' : 'AI Stock Reorder Advisor')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiStockReorderScreen(hindi: hi)));
                          } else if (name == (hi ? 'डबल-एंट्री अकाउंटिंग' : 'Double-Entry Accounting')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => AccountingJournalScreen(hindi: hi)));
                           } else if (name == (hi ? 'डिजिटल प्रोडक्ट कैटलॉग' : 'Digital Product Catalog')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => MerchantCatalogScreen(hindi: hi)));
                           } else if (name == (hi ? 'ग्राहक लॉयल्टी इनसाइट्स' : 'Customer Loyalty Insights')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerLoyaltyScreen(hindi: hi)));
                           } else if (name == (hi ? 'ग्राहक सेगमेंट' : 'Customer Segments')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerSegmentsScreen(hindi: hi)));
                           } else if (name == (hi ? 'GST रिकॉर्ड तैयारी चेक' : 'GST Record Readiness Check')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => GstReadinessScreen(hindi: hi)));
                           } else if (name == (hi ? 'बिजनेस टास्क मैनेजर' : 'Business Task Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'task')));
                           } else if (name == (hi ? 'सर्विस और अपॉइंटमेंट' : 'Service & Appointment Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'appointment')));
                           } else if (name == (hi ? 'बिजनेस डॉक्यूमेंट वॉल्ट' : 'Business Document Vault')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'document')));
                           } else if (name == (hi ? 'वारंटी और आफ्टर-सेल्स' : 'Warranty & After-Sales')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'warranty')));
                           } else if (name == (hi ? 'ऑनलाइन ऑर्डर मैनेजर' : 'Online Order Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'order')));
                           } else if (name == (hi ? 'डिलीवरी ट्रैकर' : 'Delivery Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'delivery')));
                           } else if (name == (hi ? 'रिटर्न और रिफंड मैनेजर' : 'Returns & Refunds Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'return')));
                           } else if (name == (hi ? 'स्टाफ रोल मैनेजर' : 'Staff Role Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'staffrole')));
                           } else if (name == (hi ? 'ग्राहक शिकायत मैनेजर' : 'Customer Complaint Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'complaint')));
                           } else if (name == (hi ? 'मार्केटिंग कैंपेन ट्रैकर' : 'Marketing Campaign Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'campaign')));
                           } else if (name == (hi ? 'बिजनेस लक्ष्य और टारगेट' : 'Business Goals & Targets')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'goal')));
                           } else if (name == (hi ? 'बिजनेस एसेट रजिस्टर' : 'Business Asset Register')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'asset')));
                           } else if (name == (hi ? 'वेंडर कॉन्ट्रैक्ट ट्रैकर' : 'Vendor Contract Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'contract')));
                           } else if (name == (hi ? 'रेकरिंग पेमेंट ट्रैकर' : 'Recurring Payment Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'recurring')));
                           } else if (name == (hi ? 'परचेज ऑर्डर मैनेजर' : 'Purchase Order Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'purchaseorder')));
                           } else if (name == (hi ? 'सप्लायर कोटेशन ट्रैकर' : 'Supplier Quotation Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'supplierquote')));
                           } else if (name == (hi ? 'सेल्स लीड और CRM' : 'Sales Leads & CRM')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'lead')));
                           } else if (name == (hi ? 'स्टॉक ट्रांसफर लॉग' : 'Stock Transfer Log')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'stocktransfer')));
                           } else if (name == (hi ? 'ग्राहक फीडबैक और रिव्यू' : 'Customer Feedback & Reviews')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'feedback')));
                           } else if (name == (hi ? 'सप्लायर इश्यू ट्रैकर' : 'Supplier Issue Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'supplierissue')));
                           } else if (name == (hi ? 'स्टाफ शिफ्ट प्लानर' : 'Staff Shift Planner')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'shift')));
                           } else if (name == (hi ? 'बिजनेस चेकलिस्ट' : 'Business Checklist')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'checklist')));
                           } else if (name == (hi ? 'सेल्स रिटर्न एनालिसिस' : 'Sales Return Analysis')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'returns')));
                           } else if (name == (hi ? 'सप्लायर परफॉर्मेंस' : 'Supplier Performance Insights')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'supplier')));
                           } else if (name == (hi ? 'परचेज प्लानिंग असिस्टेंट' : 'Purchase Planning Assistant')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'planning')));
                           } else if (name == (hi ? 'बिजनेस परफॉर्मेंस डैशबोर्ड' : 'Business Performance Dashboard')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'performance')));
                           } else if (name == (hi ? 'कस्टमर ड्यू फॉलोअप' : 'Customer Due Follow-up')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'followup')));
                           } else if (name == (hi ? 'डेली कैश समरी' : 'Daily Cash Summary')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'cashday')));
                           } else if (name == (hi ? 'स्टॉक हेल्थ डैशबोर्ड' : 'Stock Health Dashboard')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'stockhealth')));
                           } else if (name == (hi ? 'इनवॉइस कलेक्शन इनसाइट्स' : 'Invoice Collection Insights')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'collection')));
                           } else if (name == (hi ? 'क्लाउड सिंक' : 'Cloud Sync')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CloudSyncScreen(hindi: hi)));
                          } else if (name == (hi ? 'मेरे बिजनेस' : 'My Businesses')) {
                            final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => BusinessManagerScreen(hindi: hi)));
                            if (changed == true && mounted) setState(() {});
                          } else if (name == (hi ? 'बैकअप और रीस्टोर' : 'Backup & Restore')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessBackupScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक लेजर' : 'Customer Ledger')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerLedgerScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर लेजर' : 'Supplier Ledger')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierLedgerScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI खर्च समीक्षा' : 'AI Expense Review')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiExpenseReviewScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस AI सहायक' : 'Business AI Assistant')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessAssistantScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस ज्ञान केंद्र' : 'Business Knowledge Center')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessKnowledgeScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिलिंग' : 'Billing')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi)));
                          } else if (name == (hi ? 'रिपोर्ट' : 'Reports')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessReportsScreen(hindi: hi)));
                          } else if (name == (hi ? 'खरीद ऑर्डर' : 'Purchase Orders')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => PurchaseOrdersScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्टॉक हिस्ट्री' : 'Stock History')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => StockMovementScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर' : 'Suppliers')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SuppliersScreen(hindi: hi)));
                          } else if (name == (hi ? 'खरीदारी' : 'Purchases')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LedgerScreen(hindi: hi, mode: 'purchase')));
                          } else if (name == (hi ? 'खर्च' : 'Expenses')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LedgerScreen(hindi: hi, mode: 'expense')));
                          } else if (name == (hi ? 'कर्मचारी' : 'Employees') || name == (hi ? 'सैलरी' : 'Salary')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmployeeManagementScreen(hindi: hi)));
                          } else if (name == (hi ? 'सेटिंग्स' : 'Settings')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessSettingsHubScreen(hindi: hi)));
                          } else if (name == (hi ? 'डेटा एक्सपोर्ट सेंटर' : 'Data Export Center')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessExportCenterScreen(hindi: hi)));
                          } else if (name == (hi ? 'लॉगिन एक्टिविटी' : 'Login Activity')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoginActivityScreen(hindi: hi)));
                          } else if (name == (hi ? 'टीम रोल और परमिशन सेटअप' : 'Team Roles & Permission Setup')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => TeamAccessSetupScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस प्रोफाइल' : 'Business Profile')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessProfileScreen(hindi: hi)));
                          } else {
                            _notice('${item.$1} — ' + (hi ? 'यह सेक्शन अगले अपडेट में काम करेगा।' : 'This section will be enabled in a future update.'));
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withOpacity(.10), borderRadius: BorderRadius.circular(12)), child: Icon(item.$3, color: color, size: 21)),
                            const Spacer(),
                            Text(item.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF183452))),
                            const SizedBox(height: 3),
                            Text(item.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Color(0xFF718096))),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _notice(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
).hasMatch(digits)) {
      setState(() {
        errorText = widget.hindi
            ? 'सही 10 अंकों का भारतीय मोबाइल नंबर डालें।'
            : 'Enter a valid 10-digit Indian mobile number.';
      });
      return;
    }
    final phone = '+91$digits';
    setState(() { busy = true; errorText = null; });
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
        forceResendingToken: resendToken,
        verificationCompleted: (credential) async {
          try {
            await FirebaseAuth.instance.signInWithCredential(credential);
            await _recordLoginActivity('Phone sign-in');
            if (mounted) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => DashboardScreen(hindi: widget.hindi)),
              );
            }
          } on FirebaseAuthException catch (e) {
            if (mounted) setState(() => errorText = _phoneErrorMessage(e));
          } catch (_) {
            if (mounted) setState(() => errorText = widget.hindi ? 'फोन लॉगिन पूरा नहीं हुआ। OTP से कोशिश करें।' : 'Phone sign-in could not be completed. Try the OTP instead.');
          }
        },
        verificationFailed: (e) {
          if (mounted) setState(() {
            busy = false;
            errorText = _phoneErrorMessage(e);
          });
        },
        codeSent: (id, token) {
          if (mounted) setState(() {
            verificationId = id;
            resendToken = token;
            codeSent = true;
            busy = false;
            errorText = widget.hindi ? 'OTP भेज दिया गया है। SMS में आया 6 अंकों का कोड डालें।' : 'OTP sent. Enter the 6-digit code from SMS.';
          });
        },
        codeAutoRetrievalTimeout: (id) {
          verificationId = id;
          if (mounted) setState(() => busy = false);
        },
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() {
        busy = false;
        errorText = _phoneErrorMessage(e);
      });
    } catch (_) {
      if (mounted) setState(() {
        busy = false;
        errorText = widget.hindi ? 'OTP भेजा नहीं जा सका। इंटरनेट और Firebase सेटिंग जाँचें।' : 'Could not send OTP. Check internet and Firebase settings.';
      });
    }
  }

  Future<void> _verifyOtp() async {
    if (verificationId == null || otp.text.trim().length < 6) {
      setState(() => errorText = widget.hindi ? '6 अंकों का OTP भरें।' : 'Enter the 6-digit OTP.');
      return;
    }
    setState(() { busy = true; errorText = null; });
    try {
      final credential = PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: otp.text.trim());
      await FirebaseAuth.instance.signInWithCredential(credential);
      await _recordLoginActivity('Phone OTP sign-in');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DashboardScreen(hindi: widget.hindi)));
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => errorText = e.message ?? e.code);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: true, label: Text('हिंदी')), ButtonSegment(value: false, label: Text('English'))],
                selected: {hi},
                onSelectionChanged: (v) => widget.onLanguageChanged(v.first),
              ),
              const SizedBox(width: 8),
              IconButton(tooltip: hi ? 'डार्क थीम' : 'Dark theme', onPressed: () => widget.onThemeChanged(Theme.of(context).brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark), icon: const Icon(Icons.dark_mode_outlined)),
            ]),
            const SizedBox(height: 26),
            Center(child: Container(
              width: 88, height: 88,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1769C2), Color(0xFF0D3D78)]), borderRadius: BorderRadius.circular(26)),
              child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 48),
            )),
            const SizedBox(height: 18),
            Text('BHARAT BUSINESS SAATHI', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: const Color(0xFF1769C2), letterSpacing: .35)),
            const SizedBox(height: 7),
            Text(hi ? 'आपके कारोबार का डिजिटल साथी' : 'Your business, better organized', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B), fontSize: 14)),
            const SizedBox(height: 30),
            Text(hi ? 'अकाउंट बनाएँ या लॉगिन करें' : 'Create account or sign in', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: [ButtonSegment(value: false, label: Text(hi ? 'मोबाइल OTP' : 'Mobile OTP'), icon: const Icon(Icons.phone_android)), ButtonSegment(value: true, label: Text(hi ? 'ईमेल' : 'Email'), icon: const Icon(Icons.email_outlined))],
              selected: {useEmail},
              onSelectionChanged: (v) => setState(() { useEmail = v.first; codeSent = false; errorText = null; }),
            ),
            const SizedBox(height: 16),
            if (useEmail) ...[
              TextField(controller: input, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: hi ? 'ईमेल पता' : 'Email address', prefixIcon: const Icon(Icons.alternate_email), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
              const SizedBox(height: 12),
              TextField(controller: password, obscureText: true, decoration: InputDecoration(labelText: hi ? 'पासवर्ड (कम से कम 6 अक्षर)' : 'Password (at least 6 characters)', prefixIcon: const Icon(Icons.lock_outline), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => createAccount = !createAccount), child: Text(createAccount ? (hi ? 'पहले से अकाउंट है? लॉगिन करें' : 'Already have an account? Sign in') : (hi ? 'नया अकाउंट बनाएँ' : 'Create a new account')))),
              const SizedBox(height: 8),
              FilledButton(onPressed: busy ? null : _emailAction, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1769C2), minimumSize: const Size.fromHeight(54)), child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(createAccount ? (hi ? 'अकाउंट बनाएँ' : 'Create account') : (hi ? 'लॉगिन करें' : 'Sign in'))),
            ] else ...[
              TextField(controller: input, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (+91 सहित या 10 अंक)' : 'Mobile number (with country code or 10 digits)', prefixIcon: const Icon(Icons.phone), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
              if (codeSent) ...[
                const SizedBox(height: 12),
                TextField(controller: otp, keyboardType: TextInputType.number, maxLength: 6, decoration: InputDecoration(labelText: hi ? 'SMS से मिला OTP' : 'OTP from SMS', prefixIcon: const Icon(Icons.password), filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
                FilledButton(onPressed: busy ? null : _verifyOtp, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1769C2), minimumSize: const Size.fromHeight(54)), child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(hi ? 'OTP सत्यापित करें' : 'Verify OTP')),
                TextButton(onPressed: busy ? null : _sendOtp, child: Text(hi ? 'OTP दोबारा भेजें' : 'Resend OTP')),
              ] else ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: busy ? null : _sendOtp, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1769C2), minimumSize: const Size.fromHeight(54)), child: busy ? const CircularProgressIndicator(color: Colors.white) : Text(hi ? 'OTP भेजें' : 'Send OTP')),
              ],
            ],
            if (errorText != null) ...[
              const SizedBox(height: 12),
              Text(errorText!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 18),
            Text(hi ? 'सुरक्षित लॉगिन Firebase Authentication से होगा।' : 'Secure sign-in is powered by Firebase Authentication.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF7B8794), fontSize: 12)),
            const SizedBox(height: 18),
            const Center(child: Text('RITIK APP STUDIO', style: TextStyle(color: Color(0xFF8291A5), fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700))),
          ],
        ),
      ),
    );
  }
}


class CustomerManagerScreen extends StatefulWidget {
  final bool hindi;
  const CustomerManagerScreen({super.key, required this.hindi});
  @override
  State<CustomerManagerScreen> createState() => _CustomerManagerScreenState();
}

class _CustomerManagerScreenState extends State<CustomerManagerScreen> {
  late Future<List<Map<String, Object?>>> customers;
  @override
  void initState() {
    super.initState();
    customers = BusinessDatabase.instance.getCustomers();
  }

  void reload() => setState(() => customers = BusinessDatabase.instance.getCustomers());

  Future<void> addCustomer() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(hi ? 'नया ग्राहक जोड़ें' : 'Add customer'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: hi ? 'ग्राहक का नाम' : 'Customer name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          if (name.text.trim().isEmpty) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true && name.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addCustomer(name.text, phone.text);
      reload();
    }
    name.dispose();
    phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: customers,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text(hi ? 'ग्राहक लोड नहीं हुए: ${snapshot.error}' : 'Could not load customers: ${snapshot.error}'));
          final rows = snapshot.data ?? [];
          return Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Row(children: [
              Expanded(child: Text(hi ? 'कुल ग्राहक: ${rows.length}' : 'Total customers: ${rows.length}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
              FilledButton.icon(onPressed: addCustomer, icon: const Icon(Icons.person_add_alt_1), label: Text(hi ? 'जोड़ें' : 'Add')),
            ])),
            Expanded(child: rows.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.people_outline, size: 54, color: Color(0xFF8AA0B8)),
                  const SizedBox(height: 10),
                  Text(hi ? 'अभी कोई ग्राहक नहीं है' : 'No customers yet'),
                  const SizedBox(height: 4),
                  Text(hi ? 'पहला ग्राहक जोड़ने के लिए ऊपर बटन दबाएँ।' : 'Tap Add to create your first customer.', style: const TextStyle(color: Color(0xFF718096))),
                ]))
              : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, index) {
                  final row = rows[index];
                  return Card(child: ListTile(
                    leading: CircleAvatar(child: Text((row['name'] as String).trim().isEmpty ? '?' : (row['name'] as String).trim()[0].toUpperCase())),
                    title: Text(row['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text((row['phone'] as String?)?.isNotEmpty == true ? row['phone'] as String : (hi ? 'मोबाइल नंबर नहीं जोड़ा' : 'No mobile number')),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi, customer: row['name'] as String))),
                    trailing: const Icon(Icons.chevron_right),
                  ));
                })),
          ]);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: addCustomer, icon: const Icon(Icons.add), label: Text(hi ? 'नया ग्राहक' : 'Add customer')),
    );
  }
}

class TransactionManagerScreen extends StatefulWidget {
  final bool hindi;
  final String mode;
  const TransactionManagerScreen({super.key, required this.hindi, required this.mode});
  @override
  State<TransactionManagerScreen> createState() => _TransactionManagerScreenState();
}

class _TransactionManagerScreenState extends State<TransactionManagerScreen> {
  late Future<List<Map<String, Object?>>> entries;
  @override
  void initState() {
    super.initState();
    entries = BusinessDatabase.instance.getTransactions(kind: widget.mode == 'sale' ? 'sale' : null);
  }

  void reload() => setState(() => entries = BusinessDatabase.instance.getTransactions(kind: widget.mode == 'sale' ? 'sale' : null));

  Future<void> addEntry(String kind) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    final phone = TextEditingController();
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(kind == 'sale' ? (hi ? 'नई बिक्री जोड़ें' : 'Add sale') : kind == 'payment_in' ? (hi ? 'पैसे प्राप्त हुए' : 'Money received') : (hi ? 'पेमेंट किया' : 'Payment made')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: hi ? 'व्यक्ति का नाम / विवरण' : 'Person / description')),
        if (kind != 'sale') TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'रकम (₹)' : 'Amount (₹)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final digits = phone.text.trim();
          if (title.text.trim().isEmpty || (double.tryParse(amount.text.trim()) ?? 0) <= 0 || (digits.isNotEmpty && (digits.length != 10 || int.tryParse(digits) == null))) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    final value = double.tryParse(amount.text.trim()) ?? 0;
    if (saved == true && value > 0 && title.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addTransaction(title.text, value, kind, phone: phone.text);
      reload();
    }
    title.dispose();
    amount.dispose();
    phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    final saleMode = widget.mode == 'sale';
    return Scaffold(
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: entries,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text(hi ? 'रिकॉर्ड लोड नहीं हुए: ${snapshot.error}' : 'Could not load records: ${snapshot.error}'));
          final rows = snapshot.data ?? [];
          final total = rows.fold<double>(0, (sum, row) => sum + ((row['amount'] as num?)?.toDouble() ?? 0));
          return Column(children: [
            Card(margin: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
              Icon(saleMode ? Icons.point_of_sale : Icons.account_balance_wallet_outlined, size: 34, color: const Color(0xFF1769C2)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(saleMode ? (hi ? 'कुल बिक्री एंट्री' : 'Recorded sales') : (hi ? 'कुल पेमेंट एंट्री' : 'Payment entries'), style: const TextStyle(color: Color(0xFF718096))),
                Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
              ])),
            ]))),
            if (!saleMode) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => addEntry('payment_in'), icon: const Icon(Icons.call_received), label: Text(hi ? 'पैसे मिले' : 'Received'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: () => addEntry('payment_out'), icon: const Icon(Icons.call_made), label: Text(hi ? 'पेमेंट किया' : 'Paid'))),
            ])),
            Expanded(child: rows.isEmpty
              ? Center(child: Text(saleMode ? (hi ? 'अभी बिक्री की एंट्री नहीं है।' : 'No sales recorded yet.') : (hi ? 'अभी पेमेंट की एंट्री नहीं है।' : 'No payments recorded yet.')))
              : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, index) {
                  final row = rows[index];
                  final kind = row['kind'] as String;
                  final amount = (row['amount'] as num).toDouble();
                  final outgoing = kind == 'payment_out';
                  return Card(child: ListTile(
                    leading: CircleAvatar(child: Icon(kind == 'sale' ? Icons.shopping_cart : outgoing ? Icons.call_made : Icons.call_received)),
                    title: Text(row['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([if ((row['phone'] as String?)?.isNotEmpty == true) '📞 ${row['phone']}', (row['created_at'] as String).replaceFirst('T', ' ').split('.').first].join('  •  ')),
                    onTap: saleMode ? null : () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentDetailScreen(hindi: hi, entry: row))); reload(); },
                    trailing: Text('${outgoing ? '−' : '+'}₹${amount.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: outgoing ? Colors.red : Colors.green)),
                  ));
                })),
          ]);
        },
      ),
      floatingActionButton: saleMode ? FloatingActionButton.extended(onPressed: () => addEntry('sale'), icon: const Icon(Icons.add), label: Text(hi ? 'बिक्री जोड़ें' : 'Add sale')) : null,
    );
  }
}


class PaymentDetailScreen extends StatefulWidget {
 final bool hindi; final Map<String,Object?> entry;
 const PaymentDetailScreen({super.key,required this.hindi,required this.entry});
 @override State<PaymentDetailScreen> createState()=>_PaymentDetailScreenState();
}
class _PaymentDetailScreenState extends State<PaymentDetailScreen>{
 late Map<String,Object?> entry; late Future<List<Map<String,Object?>>> audit;
 @override void initState(){super.initState();entry=Map<String,Object?>.from(widget.entry);audit=BusinessDatabase.instance.getTransactionAudit((entry['id'] as num).toInt());}
 Future<void> editPayment() async{
  final title=TextEditingController(text:entry['title'] as String? ?? '');
  final phone=TextEditingController(text:entry['phone'] as String? ?? '');
  final amount=TextEditingController(text:(entry['amount'] as num).toString()); final hi=widget.hindi;
  final saved=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
   title:Text(hi?'पेमेंट बदलें':'Edit payment'),
   content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:title,decoration:InputDecoration(labelText:hi?'व्यक्ति का नाम':'Person name')),
    TextField(controller:phone,keyboardType:TextInputType.phone,maxLength:10,decoration:InputDecoration(labelText:hi?'मोबाइल नंबर':'Mobile number')),
    TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:hi?'रकम (₹)':'Amount (₹)')),
   ])),
   actions:[
    TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(hi?'रद्द करें':'Cancel')),
    FilledButton(onPressed:(){final digits=phone.text.trim();if(title.text.trim().isNotEmpty&&(double.tryParse(amount.text.trim())??0)>0&&(digits.isEmpty||(digits.length==10&&int.tryParse(digits)!=null)))Navigator.pop(dialogContext,true);},child:Text(hi?'सेव करें':'Save')),
   ],
  ));
  if(saved==true){final value=double.parse(amount.text.trim());await BusinessDatabase.instance.updateTransaction((entry['id'] as num).toInt(),title.text,value,phone.text);if(mounted)setState((){entry['title']=title.text.trim();entry['amount']=value;entry['phone']=phone.text.trim();audit=BusinessDatabase.instance.getTransactionAudit((entry['id'] as num).toInt());});}
  title.dispose();phone.dispose();amount.dispose();
 }
 Future<void> deletePayment() async{
  final reason=TextEditingController();final hi=widget.hindi;
  final confirmed=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
   title:Text(hi?'पेमेंट हटाएँ?':'Delete payment?'),
   content:Column(mainAxisSize:MainAxisSize.min,children:[Text(hi?'रिकॉर्ड सामान्य हिस्ट्री से हटेगा, लेकिन बदलाव की हिस्ट्री में रहेगा।':'The record will be hidden from the list but retained in its audit history.'),const SizedBox(height:12),TextField(controller:reason,decoration:InputDecoration(labelText:hi?'हटाने का कारण':'Reason for deletion'))]),
   actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(hi?'रद्द करें':'Cancel')),FilledButton(onPressed:(){if(reason.text.trim().isNotEmpty)Navigator.pop(dialogContext,true);},style:FilledButton.styleFrom(backgroundColor:Colors.red),child:Text(hi?'हटाएँ':'Delete'))],
  ));
  if(confirmed==true){await BusinessDatabase.instance.softDeleteTransaction((entry['id'] as num).toInt(),reason.text);if(mounted)Navigator.pop(context);}reason.dispose();
 }
 @override Widget build(BuildContext context){
  final hi=widget.hindi;final outgoing=entry['kind']=='payment_out';final created=(entry['created_at'] as String).replaceFirst('T',' ').split('.').first;
  return Scaffold(appBar:AppBar(title:Text(hi?'पेमेंट विवरण':'Payment details')),body:ListView(padding:const EdgeInsets.all(16),children:[
   Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(entry['title'] as String,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
    const SizedBox(height:8),
    Text('${outgoing?'−':'+'}₹${(entry['amount'] as num).toStringAsFixed(2)}',style:TextStyle(fontSize:25,fontWeight:FontWeight.w900,color:outgoing?Colors.red:Colors.green)),
    if((entry['phone'] as String?)?.isNotEmpty==true)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.phone_outlined),title:Text(entry['phone'] as String)),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:Text(created)),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.swap_horiz),title:Text(outgoing?(hi?'पेमेंट किया':'Payment made'):(hi?'पैसे मिले':'Money received'))),
   ]))),
   const SizedBox(height:12),
   Row(children:[Expanded(child:FilledButton.icon(onPressed:editPayment,icon:const Icon(Icons.edit_outlined),label:Text(hi?'Edit':'Edit'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:deletePayment,icon:const Icon(Icons.delete_outline,color:Colors.red),label:Text(hi?'Delete':'Delete',style:const TextStyle(color:Colors.red))))]),
   const SizedBox(height:22),Text(hi?'बदलाव की हिस्ट्री':'Change history',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   FutureBuilder<List<Map<String,Object?>>>(future:audit,builder:(context,snapshot){if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());final logs=snapshot.data??[];if(logs.isEmpty)return Text(hi?'अभी तक कोई बदलाव नहीं हुआ।':'No changes recorded yet.');return Column(children:logs.map((log){final action=log['action'] as String;final when=(log['changed_at'] as String).replaceFirst('T',' ').split('.').first;return Card(child:ListTile(leading:Icon(action=='DELETE'?Icons.delete_outline:Icons.edit_outlined),title:Text(action=='DELETE'?(hi?'रिकॉर्ड हटाया गया':'Record deleted'):(hi?'रिकॉर्ड बदला गया':'Record edited')),subtitle:Text('₹${log['old_amount']} → ${log['new_amount']??'—'}\\n${log['reason']??''}\\n$when')));}).toList());}),
  ]));
 }
}


class SmartPaymentDashboardScreen extends StatefulWidget {
  final bool hindi;
  const SmartPaymentDashboardScreen({super.key, required this.hindi});
  @override
  State<SmartPaymentDashboardScreen> createState() => _SmartPaymentDashboardScreenState();
}

class _SmartPaymentDashboardScreenState extends State<SmartPaymentDashboardScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); data = load(); }
  Future<List<dynamic>> load() => Future.wait([
    BusinessDatabase.instance.getTransactions(),
    BusinessDatabase.instance.getInvoices(),
  ]);
  Future<void> refresh() async { setState(() => data = load()); await data; }
  double total(List<Map<String,Object?>> rows, String kind) =>
    rows.where((r) => r['kind'] == kind).fold<double>(0, (v,r) => v + ((r['amount'] as num?)?.toDouble() ?? 0));
  String money(double v) => '₹${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'स्मार्ट पेमेंट डैशबोर्ड' : 'Smart Payment Dashboard')),
      body: FutureBuilder<List<dynamic>>(
        future: data,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError || !snap.hasData) return Center(child: Text(hi ? 'पेमेंट डेटा लोड नहीं हुआ।' : 'Could not load payment data.'));
          final tx = snap.data![0] as List<Map<String,Object?>>;
          final invoices = snap.data![1] as List<Map<String,Object?>>;
          final received = total(tx, 'payment_in');
          final paid = total(tx, 'payment_out');
          final dueInvoices = invoices.where((r) {
            final amount = (r['amount'] as num?)?.toDouble() ?? 0;
            final got = (r['paid'] as num?)?.toDouble() ?? 0;
            return amount - got > 0.009;
          }).toList();
          final due = dueInvoices.fold<double>(0, (v,r) => v + (((r['amount'] as num?)?.toDouble() ?? 0) - ((r['paid'] as num?)?.toDouble() ?? 0)).clamp(0, double.infinity).toDouble());
          final now = DateTime.now();
          final weekStart = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
          final recentIn = tx.where((r) {
            final d = DateTime.tryParse(r['created_at']?.toString() ?? '');
            return r['kind'] == 'payment_in' && d != null && !d.isBefore(weekStart) && !d.isAfter(now);
          }).fold<double>(0, (v,r) => v + ((r['amount'] as num?)?.toDouble() ?? 0));
          final recentOut = tx.where((r) {
            final d = DateTime.tryParse(r['created_at']?.toString() ?? '');
            return r['kind'] == 'payment_out' && d != null && !d.isBefore(weekStart) && !d.isAfter(now);
          }).fold<double>(0, (v,r) => v + ((r['amount'] as num?)?.toDouble() ?? 0));
          final alerts = <String>[
            if (due > 0) hi ? 'ग्राहकों से ${money(due)} इनवॉइस बकाया है। बकाया सूची देखकर फॉलो-अप करें।' : '${money(due)} is pending on customer invoices. Review the due list and follow up.',
            if (recentOut > recentIn && recentOut > 0) hi ? 'पिछले 7 दिनों में दर्ज भुगतान, प्राप्त पेमेंट से ${money(recentOut-recentIn)} अधिक है। रिकॉर्ड जाँचें।' : 'Recorded outgoing payments exceeded receipts by ${money(recentOut-recentIn)} over the last 7 days. Review the entries.',
            if (recentIn == 0 && recentOut == 0) hi ? 'पिछले 7 दिनों में कोई पेमेंट एंट्री नहीं मिली। जरूरत हो तो रिकॉर्ड अपडेट करें।' : 'No payment entries were found in the last 7 days. Update records if needed.',
            if (due <= 0 && recentOut <= recentIn && (recentIn > 0 || recentOut > 0)) hi ? 'मौजूदा पेमेंट रिकॉर्ड में कोई बड़ी चेतावनी नहीं मिली।' : 'No major payment warning was found in the current records.',
          ];
          final recent = [...tx]..sort((a,b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1769C2), Color(0xFF0B3B73)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(hi ? 'पेमेंट की स्थिति' : 'Payment position', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 7),
                  Text(money(received-paid), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                  Text(hi ? 'प्राप्त पेमेंट − किए गए पेमेंट' : 'Received payments − outgoing payments', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _paymentMetric(hi ? 'प्राप्त पेमेंट' : 'Received', money(received), Icons.call_received, const Color(0xFF16865A))),
                const SizedBox(width: 9),
                Expanded(child: _paymentMetric(hi ? 'किए गए पेमेंट' : 'Paid out', money(paid), Icons.call_made, const Color(0xFFDC654D))),
              ]),
              const SizedBox(height: 9),
              Row(children: [
                Expanded(child: _paymentMetric(hi ? 'इनवॉइस बकाया' : 'Invoice due', money(due), Icons.pending_actions, const Color(0xFFD18A18))),
                const SizedBox(width: 9),
                Expanded(child: _paymentMetric(hi ? 'बकाया इनवॉइस' : 'Unpaid invoices', '${dueInvoices.length}', Icons.receipt_long_outlined, const Color(0xFF7655B5))),
              ]),
              const SizedBox(height: 18),
              Text(hi ? 'स्मार्ट पेमेंट अलर्ट' : 'Smart payment alerts', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              ...alerts.map((a) => Card(child: ListTile(
                dense: true,
                leading: const Icon(Icons.lightbulb_outline, color: Color(0xFFB7791F)),
                title: Text(a, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ))),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text(hi ? 'बकाया इनवॉइस' : 'Outstanding invoices', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                Text('${dueInvoices.length}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1769C2))),
              ]),
              if (dueInvoices.isEmpty)
                Padding(padding: const EdgeInsets.all(14), child: Text(hi ? 'कोई बकाया इनवॉइस नहीं है।' : 'No outstanding invoices.'))
              else ...dueInvoices.take(8).map((r) {
                final amount = (r['amount'] as num?)?.toDouble() ?? 0;
                final got = (r['paid'] as num?)?.toDouble() ?? 0;
                return Card(child: ListTile(
                  leading: const Icon(Icons.receipt_long_outlined, color: Color(0xFFD18A18)),
                  title: Text('${r['customer']}'),
                  subtitle: Text('${r['invoice_no']} • ${hi ? 'कुल' : 'Total'} ${money(amount)} • ${hi ? 'जमा' : 'Paid'} ${money(got)}'),
                  trailing: Text(money((amount-got).clamp(0,double.infinity).toDouble()), style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w800)),
                ));
              }),
              const SizedBox(height: 14),
              Text(hi ? 'हाल की पेमेंट एंट्री' : 'Recent payment entries', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              if (recent.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(hi ? 'अभी पेमेंट एंट्री नहीं है।' : 'No payment entries yet.'))
              else ...recent.take(8).map((r) {
                final outgoing = r['kind'] == 'payment_out';
                final amount = (r['amount'] as num?)?.toDouble() ?? 0;
                return Card(child: ListTile(
                  leading: Icon(outgoing ? Icons.call_made : Icons.call_received, color: outgoing ? Colors.red : Colors.green),
                  title: Text('${r['title']}'),
                  subtitle: Text((r['created_at'] as String).replaceFirst('T',' ').split('.').first),
                  trailing: Text('${outgoing ? '−' : '+'}${money(amount)}', style: TextStyle(fontWeight: FontWeight.bold, color: outgoing ? Colors.red : Colors.green)),
                ));
              }),
            ]),
          );
        },
      ),
    );
  }

  Widget _paymentMetric(String label, String value, IconData icon, Color color) => Card(
    margin: EdgeInsets.zero,
    child: Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color),
      const SizedBox(height: 9),
      Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
    ])),
  );
}



class SmartBusinessSearchScreen extends StatefulWidget {
  final bool hindi;
  const SmartBusinessSearchScreen({super.key, required this.hindi});
  @override
  State<SmartBusinessSearchScreen> createState() => _SmartBusinessSearchScreenState();
}
class _SmartBusinessSearchScreenState extends State<SmartBusinessSearchScreen> {
  final controller = TextEditingController();
  late Future<List<dynamic>> records;
  @override
  void initState() { super.initState(); records = _load(); }
  Future<List<dynamic>> _load() => Future.wait([
    BusinessDatabase.instance.getCustomers(), BusinessDatabase.instance.getProducts(),
    BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getInvoices(),
    BusinessDatabase.instance.getSuppliers(),
  ]);
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'स्मार्ट बिजनेस सर्च' : 'Smart Business Search')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(14), child: TextField(controller: controller,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: hi ? 'नाम, मोबाइल, प्रोडक्ट या इनवॉइस खोजें' : 'Search name, phone, product or invoice', border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)), suffixIcon: IconButton(onPressed: () { controller.clear(); setState(() {}); }, icon: const Icon(Icons.close))))),
        Expanded(child: FutureBuilder<List<dynamic>>(future: records, builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError || !snap.hasData) return Center(child: Text(hi ? 'डेटा लोड नहीं हुआ।' : 'Could not load records.'));
          final q = controller.text.trim().toLowerCase();
          if (q.isEmpty) return Center(child: Text(hi ? 'खोजने के लिए ऊपर लिखें।' : 'Type above to search your business records.'));
          final groups = <(String, IconData, List<Map<String,Object?>>)>[
            (hi ? 'ग्राहक' : 'Customers', Icons.people_outline, (snap.data![0] as List<Map<String,Object?>>).where((r) => '${r['name']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'प्रोडक्ट' : 'Products', Icons.inventory_2_outlined, (snap.data![1] as List<Map<String,Object?>>).where((r) => '${r['name']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'पेमेंट' : 'Payments', Icons.payments_outlined, (snap.data![2] as List<Map<String,Object?>>).where((r) => '${r['title']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'इनवॉइस' : 'Invoices', Icons.receipt_long_outlined, (snap.data![3] as List<Map<String,Object?>>).where((r) => '${r['invoice_no']} ${r['customer']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
            (hi ? 'सप्लायर' : 'Suppliers', Icons.local_shipping_outlined, (snap.data![4] as List<Map<String,Object?>>).where((r) => '${r['name']} ${r['phone']}'.toLowerCase().contains(q)).toList()),
          ];
          final count = groups.fold<int>(0, (v,g) => v + g.$3.length);
          if (count == 0) return Center(child: Text(hi ? 'कोई मिलान वाला रिकॉर्ड नहीं मिला।' : 'No matching records found.'));
          return ListView(padding: const EdgeInsets.fromLTRB(12,0,12,16), children: groups.where((g)=>g.$3.isNotEmpty).expand((g) => [
            Padding(padding: const EdgeInsets.fromLTRB(4,12,4,4), child: Text('${g.$1} (${g.$3.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            ...g.$3.take(30).map((r) => Card(child: ListTile(leading: Icon(g.$2, color: const Color(0xFF1769C2)), title: Text((r['name'] ?? r['title'] ?? r['customer'] ?? '—').toString()), subtitle: Text((r['phone'] ?? r['invoice_no'] ?? (r['quantity'] != null ? 'Stock: ${r['quantity']}' : '')).toString()), trailing: Text(r['amount'] is num ? '₹${(r['amount'] as num).toStringAsFixed(0)}' : '')))),
          ]).toList());
        })),
      ]));
  }
}

class CustomerFollowUpScreen extends StatefulWidget {
  final bool hindi;
  const CustomerFollowUpScreen({super.key, required this.hindi});
  @override
  State<CustomerFollowUpScreen> createState() => _CustomerFollowUpScreenState();
}
class _CustomerFollowUpScreenState extends State<CustomerFollowUpScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); data = Future.wait([BusinessDatabase.instance.getCustomers(), BusinessDatabase.instance.getInvoices()]); }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'ग्राहक फॉलो-अप' : 'Customer Follow-up Manager')),
      body: FutureBuilder<List<dynamic>>(future: data, builder: (context,snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child:Text(hi?'डेटा लोड नहीं हुआ।':'Could not load records.'));
        final customers = snap.data![0] as List<Map<String,Object?>>;
        final invoices = snap.data![1] as List<Map<String,Object?>>;
        final dueByName = <String,double>{};
        for (final inv in invoices) {
          final due = (((inv['amount'] as num?)?.toDouble() ?? 0) - ((inv['paid'] as num?)?.toDouble() ?? 0)).clamp(0,double.infinity).toDouble();
          if (due > 0.009) dueByName[inv['customer'] as String] = (dueByName[inv['customer'] as String] ?? 0) + due;
        }
        final dueCustomers = customers.where((c)=>(dueByName[c['name'] as String] ?? 0)>0).toList()
          ..sort((a,b)=>(dueByName[b['name'] as String]??0).compareTo(dueByName[a['name'] as String]??0));
        final totalDue = dueByName.values.fold<double>(0,(v,a)=>v+a);
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(hi?'फॉलो-अप सारांश':'Follow-up summary',style:const TextStyle(fontWeight:FontWeight.w800)),
            const SizedBox(height:8),
            Text('₹${totalDue.toStringAsFixed(2)}',style:const TextStyle(fontSize:26,fontWeight:FontWeight.w900,color:Color(0xFFB7791F))),
            Text(hi?'${dueCustomers.length} ग्राहकों से इनवॉइस पेमेंट बाकी':'Invoice payments pending from ${dueCustomers.length} customers'),
          ]))),
          const SizedBox(height:12),
          Text(hi?'फॉलो-अप सूची':'Customers to follow up',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
          if(dueCustomers.isEmpty) Padding(padding:const EdgeInsets.all(18),child:Text(hi?'अभी किसी ग्राहक का इनवॉइस बकाया नहीं है।':'No customer invoice dues at the moment.')),
          ...dueCustomers.map((c) {
            final phone = (c['phone'] as String?) ?? '';
            final due = dueByName[c['name'] as String] ?? 0;
            return Card(child:ListTile(
              leading:const CircleAvatar(child:Icon(Icons.person_outline)),
              title:Text(c['name'] as String,style:const TextStyle(fontWeight:FontWeight.w700)),
              subtitle:Text(phone.isEmpty?(hi?'मोबाइल नंबर उपलब्ध नहीं':'No mobile number saved'):phone),
              isThreeLine:true,
              trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
                Text('₹${due.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFB7791F))),
                Text(hi?'बकाया':'Due',style:const TextStyle(fontSize:10)),
              ]),
              onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>InvoiceCenterScreen(hindi:hi,customer:c['name'] as String))),
            ));
          }),
          const SizedBox(height:8),
          Text(hi?'नोट: सूची इनवॉइस के वास्तविक बकाया से बनी है; यह भुगतान की देरी या तारीख का दावा नहीं करती।':'Note: This list uses actual unpaid invoice balances; it does not infer payment delays or due dates.',style:const TextStyle(fontSize:11,color:Color(0xFF718096))),
        ]);
      }));
  }
}

class BusinessHealthScoreScreen extends StatelessWidget {
  final bool hindi;
  const BusinessHealthScoreScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    return Scaffold(appBar:AppBar(title:Text(hi?'बिजनेस हेल्थ स्कोर':'Business Health Score')),
      body:FutureBuilder<List<dynamic>>(future:Future.wait([
        BusinessDatabase.instance.getTransactions(),BusinessDatabase.instance.getInvoices(),
        BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getCustomers(),
        BusinessDatabase.instance.getExpenses(),
      ]),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'डेटा लोड नहीं हुआ।':'Could not load business data.'));
        final tx=snap.data![0] as List<Map<String,Object?>>;
        final invoices=snap.data![1] as List<Map<String,Object?>>;
        final products=snap.data![2] as List<Map<String,Object?>>;
        final customers=snap.data![3] as List<Map<String,Object?>>;
        final expenses=snap.data![4] as List<Map<String,Object?>>;
        final received=tx.where((r)=>r['kind']=='payment_in').fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final paid=tx.where((r)=>r['kind']=='payment_out').fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final due=invoices.fold<double>(0,(v,r)=>v+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)).clamp(0,double.infinity).toDouble());
        final low=products.where((r)=>((r['quantity'] as num?)?.toInt()??0)<=5).length;
        final populated=customers.isNotEmpty&&products.isNotEmpty&&tx.isNotEmpty;
        final collectionRate=invoices.fold<double>(0,(v,r)=>v+((r['paid'] as num?)?.toDouble()??0));
        final invoiceTotal=invoices.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final collectionPct=invoiceTotal<=0?0:(collectionRate/invoiceTotal).clamp(0,1).toDouble();
        final score=(populated?20:0)+(customers.isNotEmpty?10:0)+(products.isNotEmpty?10:0)+(tx.isNotEmpty?10:0)+(due==0?15:due<5000?10:due<20000?5:0)+(low==0?10:low<=3?5:0)+(received>=paid?10:5)+(collectionPct*15).round();
        final metrics=< (String,String,int,Color)>[
          (hi?'ग्राहक रिकॉर्ड':'Customer records','${customers.length}',customers.isNotEmpty?10:0,const Color(0xFF1769C2)),
          (hi?'प्रोडक्ट रिकॉर्ड':'Product records','${products.length}',products.isNotEmpty?10:0,const Color(0xFF0F8294)),
          (hi?'पेमेंट एंट्री':'Payment entries','${tx.length}',tx.isNotEmpty?10:0,const Color(0xFF16865A)),
          (hi?'इनवॉइस कलेक्शन':'Invoice collection','${(collectionPct*100).round()}%',(collectionPct*15).round(),const Color(0xFF7C3AED)),
          (hi?'कम स्टॉक वाले प्रोडक्ट':'Low-stock products','$low',low==0?10:low<=3?5:0,const Color(0xFFD18A18)),
        ];
        return ListView(padding:const EdgeInsets.all(16),children:[
          Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
            Text(hi?'रिकॉर्ड-आधारित संकेतक':'Record-based indicator',style:const TextStyle(color:Color(0xFF718096))),
            const SizedBox(height:8),
            Text('$score / 100',style:const TextStyle(fontSize:36,fontWeight:FontWeight.w900,color:Color(0xFF1769C2))),
            Text(hi?'यह वित्तीय सलाह या प्रमाणित रेटिंग नहीं है।':'This is not financial advice or a certified rating.',style:const TextStyle(fontSize:11,color:Color(0xFF718096))),
          ]))),
          const SizedBox(height:12),
          ...metrics.map((m)=>Card(child:ListTile(leading:Icon(Icons.insights,color:m.$4),title:Text(m.$1),subtitle:Text(hi?'स्कोर योगदान: ${m.$3}':'Score contribution: ${m.$3}'),trailing:Text(m.$2,style:const TextStyle(fontWeight:FontWeight.w800))))),
          Card(child:ListTile(leading:const Icon(Icons.account_balance_wallet_outlined),title:Text(hi?'इनवॉइस बकाया':'Outstanding invoice balance'),trailing:Text('₹${due.toStringAsFixed(0)}'))),
          Card(child:ListTile(leading:const Icon(Icons.receipt_long_outlined),title:Text(hi?'कुल दर्ज खर्च':'Recorded expenses'),trailing:Text('₹${expenses.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0)).toStringAsFixed(0)}'))),
          Card(child:ListTile(leading:const Icon(Icons.payments_outlined),title:Text(hi?'प्राप्त − किए गए पेमेंट':'Received − outgoing payments'),trailing:Text('₹${(received-paid).toStringAsFixed(0)}'))),
          Padding(padding:const EdgeInsets.all(8),child:Text(hi?'स्कोर केवल रिकॉर्ड की उपलब्धता, इनवॉइस कलेक्शन और स्टॉक संकेतों का सरल सार है। इसे अकेले बिजनेस की सफलता या लाभ का माप न मानें।':'The score is a simple summary of record completeness, invoice collection and stock signals. Do not treat it alone as a measure of business success or profitability.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))),
        ]);
      }));
  }
}


class ProductsScreen extends StatefulWidget {
  final bool hindi;
  const ProductsScreen({super.key, required this.hindi});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late Future<List<Map<String, Object?>>> products;
  @override
  void initState() { super.initState(); products = BusinessDatabase.instance.getProducts(); }
  void reload() => setState(() => products = BusinessDatabase.instance.getProducts());

  Future<void> editProduct([Map<String, Object?>? row]) async {
    final name = TextEditingController(text: row?['name'] as String? ?? '');
    final qty = TextEditingController(text: row?['quantity']?.toString() ?? '0');
    final price = TextEditingController(text: row?['price']?.toString() ?? '0');
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(row == null ? (hi ? 'नया प्रोडक्ट' : 'Add product') : (hi ? 'प्रोडक्ट बदलें' : 'Edit product')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'प्रोडक्ट का नाम' : 'Product name')),
        TextField(controller: qty, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'मात्रा' : 'Quantity')),
        TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'कीमत (₹)' : 'Price (₹)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          if (name.text.trim().isEmpty || (int.tryParse(qty.text) ?? -1) < 0 || (double.tryParse(price.text) ?? -1) < 0) return;
          Navigator.pop(ctx, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) {
      final q = int.parse(qty.text.trim()); final p = double.parse(price.text.trim());
      if (row == null) { await BusinessDatabase.instance.addProduct(name.text, q, p); }
      else { await BusinessDatabase.instance.updateProduct(row['id'] as int, name.text, q, p); }
      reload();
    }
    name.dispose(); qty.dispose(); price.dispose();
  }

  Future<void> removeProduct(int id) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(widget.hindi ? 'प्रोडक्ट हटाएँ?' : 'Delete product?'),
      content: Text(widget.hindi ? 'यह प्रोडक्ट सूची से हट जाएगा।' : 'This product will be removed from the list.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.hindi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(widget.hindi ? 'हटाएँ' : 'Delete')),
      ],
    ));
    if (yes == true) { await BusinessDatabase.instance.deleteProduct(id); reload(); }
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'प्रोडक्ट और स्टॉक' : 'Products & Stock')),
      body: FutureBuilder<List<Map<String, Object?>>>(future: products, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        final low = rows.where((r) => ((r['quantity'] as num?)?.toInt() ?? 0) <= 5).length;
        return Column(children: [
          Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            Expanded(child: _stockSummary(hi ? 'कुल प्रोडक्ट' : 'Products', rows.length.toString(), Icons.inventory_2_outlined, const Color(0xFF1769C2))),
            const SizedBox(width: 10),
            Expanded(child: _stockSummary(hi ? 'कम स्टॉक' : 'Low stock', low.toString(), Icons.warning_amber_rounded, const Color(0xFFD97706))),
          ])),
          Expanded(child: rows.isEmpty ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.inventory_2_outlined, size: 54, color: Color(0xFF8AA0B8)),
            const SizedBox(height: 10),
            Text(hi ? 'अभी कोई प्रोडक्ट नहीं है' : 'No products yet'),
            Text(hi ? 'अपना पहला प्रोडक्ट जोड़ें।' : 'Add your first product.', style: const TextStyle(color: Color(0xFF718096))),
          ])) : ListView.builder(padding: const EdgeInsets.fromLTRB(12, 0, 12, 80), itemCount: rows.length, itemBuilder: (context, i) {
            final row = rows[i]; final q = (row['quantity'] as num).toInt();
            return Card(child: ListTile(
              leading: CircleAvatar(backgroundColor: const Color(0xFFEAF2FF), child: const Icon(Icons.inventory_2_outlined, color: Color(0xFF1769C2))),
              title: Text(row['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${hi ? 'मात्रा' : 'Qty'}: $q  •  ₹${(row['price'] as num).toStringAsFixed(2)}'),
              trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') editProduct(row); else removeProduct(row['id'] as int); }, itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(hi ? 'बदलें' : 'Edit')),
                PopupMenuItem(value: 'delete', child: Text(hi ? 'हटाएँ' : 'Delete')),
              ]),
            ));
          })),
        ]);
      }),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => editProduct(), icon: const Icon(Icons.add), label: Text(hi ? 'प्रोडक्ट जोड़ें' : 'Add product')),
    );
  }

  Widget _stockSummary(String label, String value, IconData icon, Color color) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color), const SizedBox(height: 8),
      Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
    ])),
  );
}

class PurchaseOrdersScreen extends StatefulWidget {
  final bool hindi;
  const PurchaseOrdersScreen({super.key, required this.hindi});
  @override
  State<PurchaseOrdersScreen> createState() => _PurchaseOrdersScreenState();
}
class _PurchaseOrdersScreenState extends State<PurchaseOrdersScreen> {
  late Future<List<Map<String, Object?>>> orders;
  @override
  void initState() { super.initState(); reload(); }
  void reload() => orders = BusinessDatabase.instance.getPurchaseOrders();

  Future<void> addOrder() async {
    final supplier = TextEditingController();
    final item = TextEditingController();
    final quantity = TextEditingController();
    final rate = TextEditingController();
    final notes = TextEditingController();
    final hi = widget.hindi;
    final orderNo = 'PO-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(hi ? 'नया खरीद ऑर्डर' : 'New purchase order'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(orderNo, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1769C2))),
        TextField(controller: supplier, decoration: InputDecoration(labelText: hi ? 'सप्लायर का नाम' : 'Supplier name')),
        TextField(controller: item, decoration: InputDecoration(labelText: hi ? 'प्रोडक्ट का नाम' : 'Product name')),
        TextField(controller: quantity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'ऑर्डर मात्रा' : 'Order quantity')),
        TextField(controller: rate, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'प्रति यूनिट रेट ₹' : 'Rate per unit ₹')),
        TextField(controller: notes, decoration: InputDecoration(labelText: hi ? 'नोट (वैकल्पिक)' : 'Notes (optional)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final q = int.tryParse(quantity.text) ?? 0, r = double.tryParse(rate.text) ?? -1;
          if (supplier.text.trim().isNotEmpty && item.text.trim().isNotEmpty && q > 0 && r >= 0) Navigator.pop(d, true);
        }, child: Text(hi ? 'ऑर्डर सेव करें' : 'Save order')),
      ],
    ));
    if (ok == true) {
      await BusinessDatabase.instance.addPurchaseOrder(orderNo, supplier.text, item.text, int.parse(quantity.text), double.parse(rate.text), notes.text);
    }
    supplier.dispose(); item.dispose(); quantity.dispose(); rate.dispose(); notes.dispose();
    if (mounted) setState(reload);
  }

  Future<void> updateOrder(Map<String, Object?> row) async {
    final total = (row['quantity'] as num).toInt();
    final oldReceived = (row['received_qty'] as num).toInt();
    String status = row['status'] as String;
    final received = TextEditingController(text: oldReceived.toString());
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, refresh) => AlertDialog(
      title: Text(hi ? 'ऑर्डर स्टेटस अपडेट' : 'Update order status'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: status,
          decoration: InputDecoration(labelText: hi ? 'स्टेटस' : 'Status'),
          items: [
            DropdownMenuItem(value: 'Pending', child: Text(hi ? 'पेंडिंग' : 'Pending')),
            DropdownMenuItem(value: 'Ordered', child: Text(hi ? 'ऑर्डर किया' : 'Ordered')),
            DropdownMenuItem(value: 'Partially Received', child: Text(hi ? 'कुछ सामान मिला' : 'Partially Received')),
            DropdownMenuItem(value: 'Received', child: Text(hi ? 'पूरा सामान मिला' : 'Received')),
          ],
          onChanged: (v) { if (v != null) refresh(() { status = v; if (v == 'Received') received.text = total.toString(); if (v == 'Pending' || v == 'Ordered') received.text = oldReceived.toString(); }); },
        ),
        const SizedBox(height: 10),
        TextField(controller: received, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'अब तक प्राप्त मात्रा (कुल $total में से)' : 'Total received quantity (of $total)')),
        const SizedBox(height: 6),
        Text(hi ? 'स्टॉक में केवल नई प्राप्त मात्रा का अंतर जोड़ा जाएगा।' : 'Only the newly received quantity difference will be added to stock.', style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द' : 'Cancel')),
        FilledButton(onPressed: () {
          final q = int.tryParse(received.text) ?? -1;
          final valid = q >= 0 && q <= total && (status != 'Received' || q == total) && (status != 'Partially Received' || (q > 0 && q < total)) && ((status != 'Pending' && status != 'Ordered') || q == oldReceived);
          if (valid) Navigator.pop(d, true);
        }, child: Text(hi ? 'अपडेट करें' : 'Update')),
      ],
    )));
    if (ok == true) {
      try {
        await BusinessDatabase.instance.updatePurchaseOrderProgress(row['id'] as int, status, int.parse(received.text));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    received.dispose();
    if (mounted) setState(reload);
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'खरीद ऑर्डर' : 'Purchase Orders')),
      floatingActionButton: FloatingActionButton.extended(onPressed: addOrder, icon: const Icon(Icons.add), label: Text(hi ? 'नया ऑर्डर' : 'New order')),
      body: FutureBuilder<List<Map<String, Object?>>>(future: orders, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        if (rows.isEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी कोई खरीद ऑर्डर नहीं है। नया ऑर्डर बनाने के लिए + दबाएँ।' : 'No purchase orders yet. Tap + to create one.')));
        final pending = rows.where((r) => r['status'] != 'Received').length;
        final received = rows.where((r) => r['status'] == 'Received').length;
        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            Expanded(child: _orderMetric(hi ? 'कुल ऑर्डर' : 'Orders', rows.length.toString(), Icons.assignment_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _orderMetric(hi ? 'बाकी' : 'Open', pending.toString(), Icons.pending_actions_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _orderMetric(hi ? 'पूरे मिले' : 'Received', received.toString(), Icons.task_alt)),
          ]),
          const SizedBox(height: 10),
          ...rows.map((r) {
            final qty = (r['quantity'] as num).toInt(), got = (r['received_qty'] as num).toInt();
            final status = r['status'] as String;
            final color = status == 'Received' ? Colors.green : status == 'Partially Received' ? Colors.orange : const Color(0xFF1769C2);
            return Card(child: ListTile(
              leading: CircleAvatar(backgroundColor: color.withOpacity(.10), child: Icon(Icons.inventory_2_outlined, color: color)),
              title: Text('${r['order_no']} • ${r['item_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${r['supplier']}\n${hi ? 'प्राप्त' : 'Received'}: $got/$qty • ${status == 'Pending' ? (hi ? 'पेंडिंग' : 'Pending') : status == 'Ordered' ? (hi ? 'ऑर्डर किया' : 'Ordered') : status == 'Partially Received' ? (hi ? 'कुछ सामान मिला' : 'Partially Received') : (hi ? 'पूरा मिला' : 'Received')}'),
              isThreeLine: true,
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('₹${((r['rate'] as num).toDouble() * qty).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Icon(Icons.edit_outlined, size: 18, color: color),
              ]),
              onTap: () => updateOrder(r),
            ));
          }),
        ]);
      }),
    );
  }

  Widget _orderMetric(String label, String value, IconData icon) => Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
    Icon(icon, color: const Color(0xFF1769C2)), const SizedBox(height: 5),
    Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
    Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
  ])));
}

class StockMovementScreen extends StatefulWidget {
  final bool hindi;
  const StockMovementScreen({super.key, required this.hindi});
  @override
  State<StockMovementScreen> createState() => _StockMovementScreenState();
}
class _StockMovementScreenState extends State<StockMovementScreen> {
  late Future<List<Map<String, Object?>>> movements;
  @override
  void initState() { super.initState(); movements = BusinessDatabase.instance.getStockMovements(); }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'स्टॉक मूवमेंट हिस्ट्री' : 'Stock Movement History')),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: movements,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final rows = snap.data ?? [];
          if (rows.isEmpty) return Center(child: Text(hi ? 'अभी कोई स्टॉक बदलाव दर्ज नहीं है।' : 'No stock movements recorded yet.'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final qty = (row['change_qty'] as num?)?.toInt() ?? 0;
              final date = DateTime.tryParse(row['created_at'] as String? ?? '');
              return Card(child: ListTile(
                leading: CircleAvatar(backgroundColor: (qty >= 0 ? Colors.green : Colors.red).withOpacity(.10), child: Icon(qty >= 0 ? Icons.add : Icons.remove, color: qty >= 0 ? Colors.green : Colors.red)),
                title: Text(row['product_name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${row['reason']} • ${date == null ? '' : date.toLocal().toString().substring(0, 16)}'),
                trailing: Text('${qty > 0 ? '+' : ''}$qty', style: TextStyle(fontWeight: FontWeight.w900, color: qty >= 0 ? Colors.green : Colors.red, fontSize: 16)),
              ));
            },
          );
        },
      ),
    );
  }
}

class SmartInventoryAlertsScreen extends StatelessWidget {
  final bool hindi;
  const SmartInventoryAlertsScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'स्मार्ट स्टॉक अलर्ट' : 'Smart Inventory Alerts')),
      body: FutureBuilder<List<Map<String,Object?>>>(
        future: BusinessDatabase.instance.getProducts(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
          if (snap.hasError) return Center(child:Text('${snap.error}'));
          final products = snap.data ?? [];
          final out = products.where((p) => ((p['quantity'] as num?)?.toInt() ?? 0) <= 0).toList();
          final low = products.where((p) { final q=(p['quantity'] as num?)?.toInt() ?? 0; return q > 0 && q <= 5; }).toList();
          return ListView(padding:const EdgeInsets.all(16), children:[
            Row(children:[
              Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                const Icon(Icons.warning_amber_rounded,color:Colors.red), const SizedBox(height:8),
                Text('${out.length}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),
                Text(hi?'स्टॉक खत्म':'Out of stock'),
              ])))),
              const SizedBox(width:10),
              Expanded(child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                const Icon(Icons.inventory_2_outlined,color:Color(0xFFD18A18)), const SizedBox(height:8),
                Text('${low.length}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),
                Text(hi?'कम स्टॉक (1–5)':'Low stock (1–5)'),
              ])))),
            ]),
            const SizedBox(height:12),
            Text(hi?'तुरंत ध्यान देने वाले प्रोडक्ट':'Products needing attention',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
            if(out.isEmpty && low.isEmpty) Padding(padding:const EdgeInsets.all(20),child:Text(hi?'अभी कोई कम स्टॉक अलर्ट नहीं है।':'No low-stock alerts right now.')),
            ...[...out,...low].map((p) {
              final q=(p['quantity'] as num?)?.toInt() ?? 0;
              final zero=q<=0;
              return Card(child:ListTile(
                leading:Icon(zero?Icons.error_outline:Icons.warning_amber_rounded,color:zero?Colors.red:Colors.orange),
                title:Text(p['name'] as String? ?? ''),
                subtitle:Text(zero?(hi?'स्टॉक उपलब्ध नहीं':'Out of stock'):(hi?'स्टॉक कम है — रीऑर्डर की जाँच करें':'Low stock — review reorder need')),
                trailing:Text('$q',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:zero?Colors.red:Colors.orange)),
              ));
            }),
            Padding(padding:const EdgeInsets.all(8),child:Text(hi?'अलर्ट की सीमा फिलहाल 5 या उससे कम यूनिट है।':'Alert threshold is currently 5 units or fewer.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))),
          ]);
        },
      ),
    );
  }
}

class CustomerPurchaseHistoryScreen extends StatefulWidget {
  final bool hindi;
  const CustomerPurchaseHistoryScreen({super.key, required this.hindi});
  @override
  State<CustomerPurchaseHistoryScreen> createState() => _CustomerPurchaseHistoryScreenState();
}
class _CustomerPurchaseHistoryScreenState extends State<CustomerPurchaseHistoryScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); data=Future.wait([BusinessDatabase.instance.getCustomers(),BusinessDatabase.instance.getInvoices()]); }
  @override
  Widget build(BuildContext context) {
    final hi=widget.hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'ग्राहक खरीद इतिहास':'Customer Purchase History')),
      body:FutureBuilder<List<dynamic>>(future:data,builder:(context,snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'रिकॉर्ड लोड नहीं हुए।':'Could not load records.'));
        final customers=snap.data![0] as List<Map<String,Object?>>;
        final invoices=snap.data![1] as List<Map<String,Object?>>;
        if(customers.isEmpty && invoices.isEmpty)return Center(child:Text(hi?'अभी कोई ग्राहक रिकॉर्ड नहीं है।':'No customer records yet.'));
        return ListView(padding:const EdgeInsets.all(12),children:[
          ...customers.map((c) {
            final name=c['name'] as String? ?? '';
            final rows=invoices.where((i)=>(i['customer'] as String? ?? '')==name).toList();
            final total=rows.fold<double>(0,(v,i)=>v+((i['amount'] as num?)?.toDouble()??0));
            final paid=rows.fold<double>(0,(v,i)=>v+((i['paid'] as num?)?.toDouble()??0));
            return Card(child:ExpansionTile(
              leading:const CircleAvatar(child:Icon(Icons.person_outline)),
              title:Text(name,style:const TextStyle(fontWeight:FontWeight.w800)),
              subtitle:Text('${rows.length} ${hi?'इनवॉइस':'invoices'} • ₹${total.toStringAsFixed(0)} ${hi?'कुल बिल':'billed'}'),
              children:[
                if(rows.isEmpty) Padding(padding:const EdgeInsets.all(12),child:Text(hi?'कोई इनवॉइस नहीं':'No invoices recorded')),
                ...rows.map((i) {
                  final amount=(i['amount'] as num?)?.toDouble()??0;
                  final received=(i['paid'] as num?)?.toDouble()??0;
                  final date=DateTime.tryParse(i['created_at'] as String? ?? '');
                  return ListTile(
                    dense:true,
                    title:Text('${i['invoice_no']} • ${i['description']}'),
                    subtitle:Text(date==null?'':date.toLocal().toString().substring(0,10)),
                    trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[
                      Text('₹${amount.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w800)),
                      Text('${hi?'बाकी':'Due'} ₹${(amount-received).clamp(0,double.infinity).toStringAsFixed(0)}',style:const TextStyle(fontSize:10,color:Color(0xFFB7791F))),
                    ]),
                  );
                }),
                if(rows.isNotEmpty) Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:Align(alignment:Alignment.centerRight,child:Text('${hi?'प्राप्त':'Received'} ₹${paid.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w700,color:Color(0xFF16865A))))),
              ],
            ));
          }),
        ]);
      }),
    );
  }
}

class ProfitAnalysisScreen extends StatelessWidget {
  final bool hindi;
  const ProfitAnalysisScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'कमाई और खर्च विश्लेषण':'Profit & Expense Analysis')),
      body:FutureBuilder<List<dynamic>>(future:Future.wait([
        BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getExpenses(),
      ]),builder:(context,snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'डेटा लोड नहीं हुआ।':'Could not load business data.'));
        final invoices=snap.data![0] as List<Map<String,Object?>>;
        final purchases=snap.data![1] as List<Map<String,Object?>>;
        final expenses=snap.data![2] as List<Map<String,Object?>>;
        final billed=invoices.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final received=invoices.fold<double>(0,(v,r)=>v+((r['paid'] as num?)?.toDouble()??0));
        final purchaseCost=purchases.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final expenseCost=expenses.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
        final outflow=purchaseCost+expenseCost;
        final estimate=billed-outflow;
        Widget metric(String label,double value,{Color color=const Color(0xFF1769C2)})=>Card(child:ListTile(title:Text(label),trailing:Text('₹${value.toStringAsFixed(0)}',style:TextStyle(fontWeight:FontWeight.w900,color:color))));
        return ListView(padding:const EdgeInsets.all(16),children:[
          Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(hi?'दर्ज बिल − खरीद − खर्च':'Recorded bills − purchases − expenses',style:const TextStyle(color:Color(0xFF718096))),
            const SizedBox(height:8),
            Text('₹${estimate.toStringAsFixed(2)}',style:TextStyle(fontSize:30,fontWeight:FontWeight.w900,color:estimate>=0?const Color(0xFF16865A):Colors.red)),
            Text(hi?'सरल अनुमान (प्रमाणित शुद्ध लाभ नहीं)':'Simple estimate (not certified net profit)',style:const TextStyle(fontSize:11,color:Color(0xFF718096))),
          ]))),
          const SizedBox(height:10),
          metric(hi?'कुल इनवॉइस बिल':'Total invoiced',billed),
          metric(hi?'इनवॉइस से प्राप्त':'Received against invoices',received,color:const Color(0xFF16865A)),
          metric(hi?'कुल खरीद':'Recorded purchases',purchaseCost,color:const Color(0xFFD18A18)),
          metric(hi?'अन्य दर्ज खर्च':'Other recorded expenses',expenseCost,color:Colors.red),
          metric(hi?'कुल दर्ज आउटफ्लो':'Total recorded outflow',outflow,color:Colors.red),
          Padding(padding:const EdgeInsets.all(8),child:Text(hi?'महत्वपूर्ण: यह केवल दर्ज इनवॉइस, खरीद और खर्च का सरल अंतर है। इसमें स्टॉक की वास्तविक लागत, बकाया वसूली, वेतन, टैक्स, रिटर्न और अन्य लागतें पूरी तरह शामिल नहीं हो सकतीं। इसे वास्तविक शुद्ध लाभ न मानें।':'Important: This is only the difference between recorded invoices, purchases and expenses. It may not fully include actual cost of goods sold, unpaid collections, salaries, taxes, returns or other costs. Do not treat it as actual net profit.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))),
        ]);
      }),
    );
  }
}


class InvoiceDueAgingScreen extends StatelessWidget {
  final bool hindi;
  const InvoiceDueAgingScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'इनवॉइस बकाया अवधि':'Invoice Due Aging')),
      body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load invoices'));
        final now=DateTime.now();
        final groups=<String,List<Map<String,Object?>>>{'0-7 days':[],'8-30 days':[],'31-60 days':[],'60+ days':[]};
        for(final row in snap.data??[]){
          final amount=(row['amount'] as num?)?.toDouble()??0;
          final paid=(row['paid'] as num?)?.toDouble()??0;
          final due=(amount-paid).clamp(0,double.infinity).toDouble();
          if(due<=0)continue;
          final date=DateTime.tryParse(row['created_at'] as String? ?? '');
          final age=date==null?0:now.difference(date).inDays.clamp(0,99999);
          final key=age<=7?'0-7 days':age<=30?'8-30 days':age<=60?'31-60 days':'60+ days';
          groups[key]!.add(row);
        }
        String label(String key)=>hi?({'0-7 days':'0–7 दिन','8-30 days':'8–30 दिन','31-60 days':'31–60 दिन','60+ days':'60+ दिन'}[key]??key):key;
        return ListView(padding:const EdgeInsets.all(12),children:[
          Card(child:Padding(padding:const EdgeInsets.all(14),child:Text(hi?'इनवॉइस की उम्र के आधार पर बकाया देखें। तारीख उपलब्ध न होने पर रिकॉर्ड 0–7 दिन समूह में दिखेगा।':'Review outstanding invoices by age. Records without a valid date are placed in the 0–7 day group.',style:const TextStyle(fontSize:12,color:Color(0xFF718096))))),
          ...groups.entries.map((entry){
            final rows=entry.value;
            final total=rows.fold<double>(0,(sum,r)=>sum+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)).clamp(0,double.infinity).toDouble());
            return Card(child:ExpansionTile(
              leading:const Icon(Icons.schedule,color:Color(0xFF1769C2)),
              title:Text(label(entry.key),style:const TextStyle(fontWeight:FontWeight.w800)),
              subtitle:Text('${rows.length} ${hi?'इनवॉइस':'invoices'}'),
              trailing:Text('₹${total.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFB7791F))),
              children:rows.map((r){
                final amount=(r['amount'] as num?)?.toDouble()??0;
                final paid=(r['paid'] as num?)?.toDouble()??0;
                return ListTile(title:Text('${r['customer']} • ${r['invoice_no']}'),subtitle:Text(r['created_at'] as String? ?? ''),trailing:Text('₹${(amount-paid).clamp(0,double.infinity).toStringAsFixed(0)}'));
              }).toList(),
            ));
          }),
        ]);
      }),
    );
  }
}

class SupplierPurchaseHistoryScreen extends StatelessWidget {
  final bool hindi;
  const SupplierPurchaseHistoryScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'सप्लायर खरीद इतिहास':'Supplier Purchase History')),
      body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getSuppliers(),BusinessDatabase.instance.getPurchases()]),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load supplier history'));
        final suppliers=snap.data![0] as List<Map<String,Object?>>;
        final purchases=snap.data![1] as List<Map<String,Object?>>;
        final names=<String>{...suppliers.map((r)=>(r['name'] as String? ?? '').trim()),...purchases.map((r)=>(r['supplier'] as String? ?? '').trim())}..removeWhere((v)=>v.isEmpty);
        if(names.isEmpty)return Center(child:Text(hi?'अभी सप्लायर खरीद रिकॉर्ड नहीं हैं':'No supplier purchase records yet'));
        final sortedNames=names.toList()..sort((a,b)=>a.toLowerCase().compareTo(b.toLowerCase()));
        return ListView(padding:const EdgeInsets.all(12),children:sortedNames.map((name){
          final rows=purchases.where((r)=>(r['supplier'] as String? ?? '').trim()==name).toList();
          final total=rows.fold<double>(0,(sum,r)=>sum+((r['amount'] as num?)?.toDouble()??0));
          return Card(child:ExpansionTile(leading:const Icon(Icons.local_shipping_outlined),title:Text(name,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${rows.length} ${hi?'खरीद रिकॉर्ड':'purchase records'}'),trailing:Text('₹${total.toStringAsFixed(0)}'),children:rows.map((r)=>ListTile(title:Text(r['title'] as String? ?? ''),subtitle:Text('${r['quantity']} • ${r['created_at']}'),trailing:Text('₹${((r['amount'] as num?)?.toDouble()??0).toStringAsFixed(0)}'))).toList()));
        }).toList());
      }),
    );
  }
}

class ExpenseCategorySummaryScreen extends StatelessWidget {
  final bool hindi;
  const ExpenseCategorySummaryScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final hi=hindi;
    return Scaffold(
      appBar:AppBar(title:Text(hi?'खर्च कैटेगरी सारांश':'Expense Category Summary')),
      body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getExpenses(),builder:(context,snap){
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load expenses'));
        final rows=snap.data??[];
        final totals=<String,double>{};
        for(final r in rows){final category=(r['category'] as String? ?? '').trim();final key=category.isEmpty?(hi?'अन्य':'Other'):category;totals[key]=(totals[key]??0)+((r['amount'] as num?)?.toDouble()??0);}
        final sorted=totals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
        final grand=sorted.fold<double>(0,(sum,e)=>sum+e.value);
        if(sorted.isEmpty)return Center(child:Text(hi?'अभी खर्च रिकॉर्ड नहीं हैं':'No expenses recorded yet'));
        return ListView(padding:const EdgeInsets.all(12),children:[
          Card(child:ListTile(title:Text(hi?'कुल दर्ज खर्च':'Total recorded expenses'),trailing:Text('₹${grand.toStringAsFixed(2)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900)))),
          ...sorted.map((e){final pct=grand<=0?0.0:e.value/grand;return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(e.key,style:const TextStyle(fontWeight:FontWeight.w800))),Text('₹${e.value.toStringAsFixed(2)}')]),const SizedBox(height:8),LinearProgressIndicator(value:pct),const SizedBox(height:4),Text('${(pct*100).toStringAsFixed(1)}% • ${rows.where((r)=>(r['category'] as String? ?? '').trim()==e.key).length} ${hi?'रिकॉर्ड':'records'}',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))])));}),
        ]);
      }),
    );
  }
}

class SuppliersScreen extends StatefulWidget {
  final bool hindi;
  const SuppliersScreen({super.key, required this.hindi});
  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  late Future<List<Map<String, Object?>>> suppliers;
  @override
  void initState() { super.initState(); suppliers = BusinessDatabase.instance.getSuppliers(); }
  void reload() => setState(() => suppliers = BusinessDatabase.instance.getSuppliers());

  Future<void> addSupplier() async {
    final name = TextEditingController(); final phone = TextEditingController(); final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'सप्लायर जोड़ें' : 'Add supplier'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'सप्लायर का नाम' : 'Supplier name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर' : 'Phone number')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () { if (name.text.trim().isNotEmpty) Navigator.pop(ctx, true); }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) { await BusinessDatabase.instance.addSupplier(name.text, phone.text); reload(); }
    name.dispose(); phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'सप्लायर' : 'Suppliers')),
      body: FutureBuilder<List<Map<String, Object?>>>(future: suppliers, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        return rows.isEmpty ? Center(child: Text(hi ? 'अभी कोई सप्लायर नहीं है।' : 'No suppliers yet.')) : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, i) {
          final r = rows[i];
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.local_shipping_outlined)),
            title: Text(r['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text((r['phone'] as String?)?.isNotEmpty == true ? r['phone'] as String : (hi ? 'फोन नंबर नहीं जोड़ा' : 'No phone added')),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierStatementScreen(hindi: hi, supplier: r['name'] as String))),
            trailing: const Icon(Icons.chevron_right),
          ));
        });
      }),
      floatingActionButton: FloatingActionButton.extended(onPressed: addSupplier, icon: const Icon(Icons.add), label: Text(hi ? 'सप्लायर जोड़ें' : 'Add supplier')),
    );
  }
}

class LedgerScreen extends StatefulWidget {
  final bool hindi;
  final String mode;
  const LedgerScreen({super.key, required this.hindi, required this.mode});
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  late Future<List<Map<String, Object?>>> records;
  bool get purchase => widget.mode == 'purchase';
  @override
  void initState() { super.initState(); reload(); }
  void reload() => setState(() => records = purchase ? BusinessDatabase.instance.getPurchases() : BusinessDatabase.instance.getExpenses());

  Future<void> addRecord() async {
    final title = TextEditingController(); final category = TextEditingController(); final supplier = TextEditingController();
    final quantity = TextEditingController(text: '1'); final amount = TextEditingController();
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(purchase ? (hi ? 'खरीद दर्ज करें' : 'Record purchase') : (hi ? 'खर्च दर्ज करें' : 'Add expense')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: InputDecoration(labelText: purchase ? (hi ? 'प्रोडक्ट/विवरण' : 'Product/description') : (hi ? 'खर्च का विवरण' : 'Expense description'))),
        if (purchase) ...[
          TextField(controller: supplier, decoration: InputDecoration(labelText: hi ? 'सप्लायर' : 'Supplier')),
          TextField(controller: quantity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'मात्रा' : 'Quantity')),
        ] else TextField(controller: category, decoration: InputDecoration(labelText: hi ? 'कैटेगरी' : 'Category')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'कुल रकम (₹)' : 'Total amount (₹)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final a = double.tryParse(amount.text.trim()) ?? 0;
          final q = int.tryParse(quantity.text.trim()) ?? 0;
          if (title.text.trim().isNotEmpty && a > 0 && (!purchase || q > 0)) Navigator.pop(ctx, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) {
      final a = double.parse(amount.text.trim());
      if (purchase) {
        await BusinessDatabase.instance.addPurchase(title.text, supplier.text, int.parse(quantity.text.trim()), a);
      } else {
        await BusinessDatabase.instance.addExpense(title.text, category.text.trim().isEmpty ? (hi ? 'अन्य' : 'Other') : category.text, a);
      }
      reload();
    }
    title.dispose(); category.dispose(); supplier.dispose(); quantity.dispose(); amount.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(purchase ? (hi ? 'खरीदारी' : 'Purchases') : (hi ? 'खर्च' : 'Expenses'))),
      body: FutureBuilder<List<Map<String, Object?>>>(future: records, builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final rows = snap.data ?? [];
        final total = rows.fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
        return Column(children: [
          Card(margin: const EdgeInsets.all(14), child: ListTile(
            leading: Icon(purchase ? Icons.shopping_bag_outlined : Icons.money_off_csred_outlined, color: const Color(0xFF1769C2), size: 30),
            title: Text(hi ? 'कुल रकम' : 'Total amount'),
            subtitle: Text('${rows.length} ${hi ? 'रिकॉर्ड' : 'records'}'),
            trailing: Text('₹${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFF1769C2))),
          )),
          Expanded(child: rows.isEmpty ? Center(child: Text(purchase ? (hi ? 'अभी खरीद रिकॉर्ड नहीं है।' : 'No purchases yet.') : (hi ? 'अभी खर्च रिकॉर्ड नहीं है।' : 'No expenses yet.'))) : ListView.builder(padding: const EdgeInsets.all(12), itemCount: rows.length, itemBuilder: (context, i) {
            final r = rows[i];
            final detail = purchase ? '${r['supplier'] ?? ''} • Qty: ${r['quantity']}' : (r['category'] as String);
            return Card(child: ListTile(
              leading: CircleAvatar(child: Icon(purchase ? Icons.shopping_bag_outlined : Icons.receipt_long_outlined)),
              title: Text(r['title'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(detail),
              trailing: Text('₹${(r['amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            ));
          })),
        ]);
      }),
      floatingActionButton: FloatingActionButton.extended(onPressed: addRecord, icon: const Icon(Icons.add), label: Text(purchase ? (hi ? 'खरीद जोड़ें' : 'Add purchase') : (hi ? 'खर्च जोड़ें' : 'Add expense'))),
    );
  }
}



class BusinessProfileScreen extends StatefulWidget {
  final bool hindi;
  const BusinessProfileScreen({super.key, required this.hindi});
  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}
class _BusinessProfileScreenState extends State<BusinessProfileScreen> {
  final name = TextEditingController(), type = TextEditingController(), phone = TextEditingController(), email = TextEditingController(), address = TextEditingController(), gstin = TextEditingController();
  bool loading = true, saving = false;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final row = await BusinessDatabase.instance.getBusinessProfile();
    if (row != null) {
      name.text = row['name'] as String? ?? ''; type.text = row['type'] as String? ?? '';
      phone.text = row['phone'] as String? ?? ''; email.text = row['email'] as String? ?? '';
      address.text = row['address'] as String? ?? ''; gstin.text = row['gstin'] as String? ?? '';
    }
    if (mounted) setState(() => loading = false);
  }
  @override
  void dispose() { name.dispose(); type.dispose(); phone.dispose(); email.dispose(); address.dispose(); gstin.dispose(); super.dispose(); }
  Future<void> _save() async {
    if (name.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.hindi ? 'बिजनेस का नाम लिखें।' : 'Enter your business name.'))); return; }
    setState(() => saving = true);
    await BusinessDatabase.instance.saveBusinessProfile(name: name.text, type: type.text, phone: phone.text, email: email.text, address: address.text, gstin: gstin.text);
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.hindi ? 'बिजनेस प्रोफाइल सेव हो गई।' : 'Business profile saved.')));
  }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'बिजनेस प्रोफाइल' : 'Business Profile')),
      body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(18), children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFF1769C2).withOpacity(.08), borderRadius: BorderRadius.circular(20)), child: Column(children: [
          const Icon(Icons.storefront_rounded, size: 42, color: Color(0xFF1769C2)), const SizedBox(height: 8),
          Text(hi ? 'अपने कारोबार की जानकारी भरें' : 'Add your business details', style: const TextStyle(fontWeight: FontWeight.w800)),
          Text(hi ? 'यह जानकारी आपके बिजनेस रिकॉर्ड के लिए सेव होगी।' : 'These details are saved locally for your business records.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF718096))),
        ])),
        const SizedBox(height: 16),
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'बिजनेस का नाम *' : 'Business name *', prefixIcon: const Icon(Icons.store))),
        const SizedBox(height: 10), DropdownButtonFormField<String>(
          value: type.text.isEmpty ? null : (['Retail / दुकान','Wholesale / थोक','Manufacturing / निर्माण','Service / सेवा','Restaurant / Food','E-commerce / Online','Freelancer / Professional','Distributor / सप्लायर','Other / अन्य'].contains(type.text) ? type.text : 'Other / अन्य'),
          decoration: InputDecoration(labelText: hi ? 'बिजनेस का प्रकार' : 'Business type', prefixIcon: const Icon(Icons.category_outlined)),
          items: ['Retail / दुकान','Wholesale / थोक','Manufacturing / निर्माण','Service / सेवा','Restaurant / Food','E-commerce / Online','Freelancer / Professional','Distributor / सप्लायर','Other / अन्य'].map((v)=>DropdownMenuItem<String>(value:v,child:Text(v))).toList(),
          onChanged: (v) { type.text = v == 'Other / अन्य' ? '' : (v ?? ''); },
        ),
        const SizedBox(height: 8),
        TextField(controller: type, decoration: InputDecoration(labelText: hi ? 'कस्टम प्रकार (यदि Other चुना है)' : 'Custom type (if Other selected)', prefixIcon: const Icon(Icons.edit_outlined))),
        const SizedBox(height: 10), TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'बिजनेस मोबाइल' : 'Business phone', prefixIcon: const Icon(Icons.phone_outlined))),
        const SizedBox(height: 10), TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
        const SizedBox(height: 10), TextField(controller: address, maxLines: 2, decoration: InputDecoration(labelText: hi ? 'पता' : 'Address', prefixIcon: const Icon(Icons.location_on_outlined))),
        const SizedBox(height: 10), TextField(controller: gstin, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'GSTIN (optional)', prefixIcon: Icon(Icons.receipt_long_outlined))),
        const SizedBox(height: 18),
        FilledButton.icon(onPressed: saving ? null : _save, icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined), label: Text(hi ? 'प्रोफाइल सेव करें' : 'Save profile')),
      ]));
  }
}

class EmployeeManagementScreen extends StatefulWidget {
  final bool hindi;
  const EmployeeManagementScreen({super.key, required this.hindi});
  @override
  State<EmployeeManagementScreen> createState() => _EmployeeManagementScreenState();
}
class _EmployeeManagementScreenState extends State<EmployeeManagementScreen> {
  late Future<List<Map<String, Object?>>> employees;
  late Future<List<Map<String, Object?>>> salaries;
  late Future<List<Map<String, Object?>>> attendance;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() {
    employees = BusinessDatabase.instance.getEmployees();
    salaries = BusinessDatabase.instance.getSalaryRecords();
    attendance = BusinessDatabase.instance.getAttendance();
  }
  Future<void> _addEmployee() async {
    final name = TextEditingController(), role = TextEditingController(), phone = TextEditingController(), pay = TextEditingController(text: '0');
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'कर्मचारी जोड़ें' : 'Add employee'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'नाम' : 'Name')),
        TextField(controller: role, decoration: InputDecoration(labelText: hi ? 'पद / काम' : 'Role')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल (वैकल्पिक)' : 'Phone (optional)')),
        TextField(controller: pay, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'मासिक वेतन ₹' : 'Monthly salary ₹')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final v = double.tryParse(pay.text.trim());
        if (name.text.trim().isNotEmpty && v != null && v >= 0) Navigator.pop(ctx, true);
      }, child: Text(hi ? 'सेव करें' : 'Save'))],
    ));
    if (ok == true) await BusinessDatabase.instance.addEmployee(name.text, role.text, phone.text, double.parse(pay.text.trim()));
    name.dispose(); role.dispose(); phone.dispose(); pay.dispose();
    if (mounted) setState(_reload);
  }

  Future<void> _editEmployee(Map<String, Object?> e) async {
    final name = TextEditingController(text: e['name'] as String? ?? '');
    final role = TextEditingController(text: e['role'] as String? ?? '');
    final phone = TextEditingController(text: e['phone'] as String? ?? '');
    final pay = TextEditingController(text: (e['monthly_salary'] as num? ?? 0).toString());
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'कर्मचारी जानकारी बदलें' : 'Edit employee'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: InputDecoration(labelText: hi ? 'नाम' : 'Name')),
        TextField(controller: role, decoration: InputDecoration(labelText: hi ? 'पद / काम' : 'Role')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल' : 'Phone')),
        TextField(controller: pay, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'मासिक वेतन ₹' : 'Monthly salary ₹')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () { final v=double.tryParse(pay.text); if(name.text.trim().isNotEmpty && v!=null && v>=0) Navigator.pop(ctx,true); }, child: Text(hi ? 'सेव' : 'Save'))],
    ));
    if (ok == true) await BusinessDatabase.instance.updateEmployee(e['id'] as int,name.text,role.text,phone.text,double.parse(pay.text));
    name.dispose(); role.dispose(); phone.dispose(); pay.dispose();
    if (mounted) setState(_reload);
  }
  Future<void> _deleteEmployee(Map<String, Object?> e) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(widget.hindi ? 'कर्मचारी हटाएँ?' : 'Delete employee?'),
      content: Text(widget.hindi ? 'पुराने सैलरी और उपस्थिति रिकॉर्ड बने रहेंगे।' : 'Existing salary and attendance history will be kept.'),
      actions: [TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(widget.hindi?'रद्द':'Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(widget.hindi?'हटाएँ':'Delete'))],
    ));
    if (ok == true) await BusinessDatabase.instance.deleteEmployee(e['id'] as int);
    if (mounted) setState(_reload);
  }
  Future<void> _recordSalary(Map<String, Object?> e) async {
    final amount = TextEditingController(text: (e['monthly_salary'] as num? ?? 0).toString());
    final month = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 7));
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(widget.hindi ? 'सैलरी पेमेंट दर्ज करें' : 'Record salary payment'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: widget.hindi ? 'भुगतान रकम ₹' : 'Paid amount ₹')),
        TextField(controller: month, decoration: InputDecoration(labelText: widget.hindi ? 'महीना (YYYY-MM)' : 'Month (YYYY-MM)')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.hindi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final v = double.tryParse(amount.text.trim());
        if (v != null && v > 0 && RegExp(r'^\d{4}-\d{2}$').hasMatch(month.text.trim())) Navigator.pop(ctx, true);
      }, child: Text(widget.hindi ? 'सेव करें' : 'Save'))],
    ));
    if (ok == true) await BusinessDatabase.instance.recordSalary(e['id'] as int, e['name'] as String, double.parse(amount.text.trim()), month.text.trim());
    amount.dispose(); month.dispose();
    if (mounted) setState(_reload);
  }
  Future<void> _markAttendance(Map<String, Object?> e) async {
    String status = 'Present';
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
      title: Text(hi ? 'आज की उपस्थिति' : 'Mark attendance'),
      content: DropdownButtonFormField<String>(
        value: status,
        items: [DropdownMenuItem(value: 'Present', child: Text(hi ? 'उपस्थित' : 'Present')), DropdownMenuItem(value: 'Absent', child: Text(hi ? 'अनुपस्थित' : 'Absent')), DropdownMenuItem(value: 'Leave', child: Text(hi ? 'छुट्टी' : 'Leave'))],
        onChanged: (v) => update(() => status = v ?? 'Present'),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(hi ? 'सेव करें' : 'Save'))],
    )));
    if (ok == true) await BusinessDatabase.instance.markAttendance(e['id'] as int, e['name'] as String, DateTime.now().toIso8601String().substring(0, 10), status);
    if (mounted) setState(_reload);
  }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return DefaultTabController(length: 3, child: Scaffold(
      appBar: AppBar(title: Text(hi ? 'कर्मचारी प्रबंधन' : 'Employee Management'), bottom: TabBar(tabs: [
        Tab(text: hi ? 'कर्मचारी' : 'Staff'), Tab(text: hi ? 'सैलरी' : 'Salary'), Tab(text: hi ? 'उपस्थिति' : 'Attendance'),
      ])),
      body: TabBarView(children: [
        FutureBuilder<List<Map<String, Object?>>>(future: employees, builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(children: [
            Padding(padding: const EdgeInsets.all(12), child: FilledButton.icon(onPressed: _addEmployee, icon: const Icon(Icons.person_add_alt_1), label: Text(hi ? 'कर्मचारी जोड़ें' : 'Add employee'))),
            if (rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी कर्मचारी नहीं जोड़े गए।' : 'No employees added yet.'))),
            ...rows.map((e) => Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.badge_outlined)),
              title: Text(e['name'] as String),
              subtitle: Text('${e['role'] ?? ''} • ₹${(e['monthly_salary'] as num).toStringAsFixed(0)} / month'),
              trailing: PopupMenuButton<String>(onSelected: (v) { if (v == 'salary') _recordSalary(e); if (v == 'attendance') _markAttendance(e); if (v == 'edit') _editEmployee(e); if (v == 'delete') _deleteEmployee(e); }, itemBuilder: (_) => [
                PopupMenuItem(value: 'salary', child: Text(hi ? 'सैलरी दर्ज करें' : 'Record salary')),
                PopupMenuItem(value: 'attendance', child: Text(hi ? 'उपस्थिति दर्ज करें' : 'Mark attendance')),
                PopupMenuItem(value: 'edit', child: Text(hi ? 'कर्मचारी एडिट करें' : 'Edit employee')),
                PopupMenuItem(value: 'delete', child: Text(hi ? 'कर्मचारी हटाएँ' : 'Delete employee')),
              ]),
            ))),
          ]);
        }),
        FutureBuilder<List<Map<String, Object?>>>(future: salaries, builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(padding: const EdgeInsets.all(12), children: [
            if (rows.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी सैलरी रिकॉर्ड नहीं है। कर्मचारी टैब से दर्ज करें।' : 'No salary records yet. Add one from the Staff tab.')),
            ...rows.map((r) => Card(child: ListTile(leading: const Icon(Icons.payments_outlined), title: Text(r['employee_name'] as String), subtitle: Text('${r['month']} • ${r['paid_at']}'), trailing: Text('₹${(r['amount'] as num).toStringAsFixed(2)}')))),
          ]);
        }),
        FutureBuilder<List<Map<String, Object?>>>(future: attendance, builder: (ctx, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          return ListView(padding: const EdgeInsets.all(12), children: [
            if (rows.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(hi ? 'अभी उपस्थिति रिकॉर्ड नहीं है। कर्मचारी टैब से दर्ज करें।' : 'No attendance records yet. Mark one from the Staff tab.')),
            ...rows.map((r) => Card(child: ListTile(leading: Icon(r['status'] == 'Present' ? Icons.check_circle_outline : Icons.event_busy_outlined), title: Text(r['employee_name'] as String), subtitle: Text(r['day'] as String), trailing: Text(r['status'] as String)))),
          ]);
        }),
      ]),
    ));
  }
}



class SupplierStatementScreen extends StatefulWidget {
  final bool hindi;
  final String supplier;
  const SupplierStatementScreen({super.key, required this.hindi, required this.supplier});
  @override
  State<SupplierStatementScreen> createState() => _SupplierStatementScreenState();
}
class _SupplierStatementScreenState extends State<SupplierStatementScreen> {
  late Future<List<dynamic>> data;
  @override
  void initState(){super.initState();reload();}
  void reload(){data=Future.wait([BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getSupplierPayments(widget.supplier)]);}
  Future<void> addPayment() async {
    final amount=TextEditingController(),note=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(d)=>AlertDialog(
      title:Text(widget.hindi?'सप्लायर भुगतान दर्ज करें':'Record supplier payment'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:widget.hindi?'भुगतान राशि ₹':'Payment amount ₹')),
        TextField(controller:note,decoration:InputDecoration(labelText:widget.hindi?'नोट (वैकल्पिक)':'Note (optional)')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:Text(widget.hindi?'रद्द':'Cancel')),FilledButton(onPressed:(){final v=double.tryParse(amount.text);if(v!=null&&v>0)Navigator.pop(d,true);},child:Text(widget.hindi?'सेव':'Save'))],
    ));
    if(ok==true) await BusinessDatabase.instance.addSupplierPayment(widget.supplier,double.parse(amount.text),note.text);
    amount.dispose();note.dispose();if(mounted)setState(reload);
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.hindi?'सप्लायर स्टेटमेंट':'Supplier statement')),
    floatingActionButton:FloatingActionButton.extended(onPressed:addPayment,icon:const Icon(Icons.payments_outlined),label:Text(widget.hindi?'भुगतान जोड़ें':'Add payment')),
    body:FutureBuilder<List<dynamic>>(future:data,builder:(context,snap){
      if(!snap.hasData)return const Center(child:CircularProgressIndicator());
      final allPurchases=snap.data![0] as List<Map<String,Object?>>, payments=snap.data![1] as List<Map<String,Object?>>;
      final purchases=allPurchases.where((r)=>(r['supplier'] as String? ?? '').trim().toLowerCase()==widget.supplier.trim().toLowerCase()).toList();
      final bought=purchases.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
      final paid=payments.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
      return ListView(padding:const EdgeInsets.all(14),children:[
        Card(child:Padding(padding:const EdgeInsets.all(16),child:Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[
          _supplierSum(widget.hindi?'खरीद':'Purchases',bought),_supplierSum(widget.hindi?'भुगतान':'Paid',paid),_supplierSum(widget.hindi?'बाकी':'Payable',bought-paid),
        ]))),
        const SizedBox(height:10),
        Text(widget.hindi?'खरीद रिकॉर्ड':'Purchase records',style:const TextStyle(fontWeight:FontWeight.bold)),
        ...purchases.map((r)=>Card(child:ListTile(title:Text(r['title'] as String),subtitle:Text(r['created_at'] as String),trailing:Text('₹${(r['amount'] as num).toStringAsFixed(2)}')))),
        Text(widget.hindi?'भुगतान इतिहास':'Payment history',style:const TextStyle(fontWeight:FontWeight.bold)),
        ...payments.map((r)=>Card(child:ListTile(leading:const Icon(Icons.payments_outlined),title:Text('₹${(r['amount'] as num).toStringAsFixed(2)}'),subtitle:Text('${r['paid_at']} • ${r['note'] ?? ''}')))),
      ]);
    }),
  );
  Widget _supplierSum(String label,double value)=>Column(children:[Text(label,style:const TextStyle(color:Colors.grey,fontSize:11)),Text('₹${value.toStringAsFixed(0)}',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15))]);
}

class InvoiceCenterScreen extends StatefulWidget {
  final bool hindi;
  final String? customer;
  final bool dueOnly;
  const InvoiceCenterScreen({super.key, required this.hindi, this.customer, this.dueOnly = false});
  @override
  State<InvoiceCenterScreen> createState() => _InvoiceCenterScreenState();
}

class _InvoiceCenterScreenState extends State<InvoiceCenterScreen> {
  late Future<List<Map<String, Object?>>> invoices;
  @override
  void initState() { super.initState(); reload(); }
  void reload() => invoices = BusinessDatabase.instance.getInvoices(customer: widget.customer);
  Future<void> addInvoice() async {
    final no = TextEditingController(text: 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final customer = TextEditingController(text: widget.customer ?? '');
    final phone = TextEditingController();
    final item = TextEditingController();
    final quantity = TextEditingController(text: '1');
    final rate = TextEditingController();
    final paid = TextEditingController(text: '0');
    final discount = TextEditingController(text: '0');
    final tax = TextEditingController(text: '0');
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(hi ? 'नया बिल बनाएँ' : 'Create new bill'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: no, decoration: InputDecoration(labelText: hi ? 'इनवॉइस नंबर' : 'Invoice number')),
        TextField(controller: customer, decoration: InputDecoration(labelText: hi ? 'ग्राहक का नाम' : 'Customer name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)')),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: Text(hi ? 'आइटम की जानकारी' : 'Item details', style: const TextStyle(fontWeight: FontWeight.bold))),
        TextField(controller: item, decoration: InputDecoration(labelText: hi ? 'प्रोडक्ट / सर्विस का नाम' : 'Product / service name')),
        TextField(controller: quantity, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: hi ? 'क्वांटिटी' : 'Quantity')),
        TextField(controller: rate, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'एक आइटम की कीमत ₹' : 'Price per item ₹')),
        TextField(controller: discount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'डिस्काउंट %' : 'Discount %')),
        TextField(controller: tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'GST / टैक्स %' : 'GST / tax %')),
        TextField(controller: paid, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'अभी प्राप्त राशि ₹' : 'Amount received now ₹')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द' : 'Cancel')),
        FilledButton(onPressed: () {
          final q = int.tryParse(quantity.text) ?? 0;
          final unit = double.tryParse(rate.text) ?? 0;
          final received = double.tryParse(paid.text) ?? -1;
          final disc = double.tryParse(discount.text) ?? -1;
          final taxRate = double.tryParse(tax.text) ?? -1;
          final subtotal = q * unit;
          final total = subtotal * (1 - disc / 100) * (1 + taxRate / 100);
          if (no.text.trim().isEmpty || customer.text.trim().isEmpty || item.text.trim().isEmpty ||
              q <= 0 || unit <= 0 || disc < 0 || disc > 100 || taxRate < 0 || taxRate > 100 ||
              received < 0 || received > total || phone.text.trim().isNotEmpty && phone.text.trim().length < 10) return;
          Navigator.pop(d, true);
        }, child: Text(hi ? 'बिल सेव करें' : 'Save bill')),
      ],
    ));
    if (ok == true) {
      final q = int.parse(quantity.text);
      final unit = double.parse(rate.text);
      final subtotal = q * unit;
      final disc = double.parse(discount.text);
      final taxRate = double.parse(tax.text);
      final discountAmount = subtotal * disc / 100;
      final taxable = subtotal - discountAmount;
      final taxAmount = taxable * taxRate / 100;
      final total = taxable + taxAmount;
      final description = '${item.text.trim()} × $q @ ₹${unit.toStringAsFixed(2)}';
      await BusinessDatabase.instance.addInvoice(no.text, customer.text, description, total, double.parse(paid.text),
        phone: phone.text, discount: discountAmount, taxRate: taxRate, taxAmount: taxAmount);
      if (mounted) setState(reload);
    }
    no.dispose(); customer.dispose(); phone.dispose(); item.dispose(); quantity.dispose();
    rate.dispose(); paid.dispose(); discount.dispose(); tax.dispose();
  }
  Future<void> shareInvoicePdf(Map<String, Object?> row) async {
    final profile = await BusinessDatabase.instance.getBusinessProfile();
    final total = (row['amount'] as num).toDouble();
    final received = (row['paid'] as num).toDouble();
    final due = total - received;
    final pdf = pw.Document();
    final businessName = (profile?['name'] as String?)?.trim();
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text((businessName == null || businessName.isEmpty) ? 'BHARAT BUSINESS SAATHI' : businessName,
            style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
          if ((profile?['address'] as String?)?.trim().isNotEmpty == true)
            pw.Text(profile!['address'] as String),
          if ((profile?['phone'] as String?)?.trim().isNotEmpty == true)
            pw.Text('Phone: ${profile!['phone']}'),
          if ((profile?['gstin'] as String?)?.trim().isNotEmpty == true)
            pw.Text('GSTIN: ${profile!['gstin']}'),
          pw.SizedBox(height: 22),
          pw.Text('INVOICE', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('Invoice No: ${row['invoice_no']}'),
          pw.Text('Date: ${row['created_at']}'),
          pw.SizedBox(height: 12),
          pw.Text('Bill To: ${row['customer']}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          if ((row['phone'] as String?)?.isNotEmpty == true) pw.Text('Mobile: ${row['phone']}'),
          pw.SizedBox(height: 18),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColor.fromHex('#B8C5D3')),
            columnWidths: {0: const pw.FlexColumnWidth(4), 1: const pw.FlexColumnWidth(1.5)},
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFEAF2FA)),
                children: [
                  pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                  pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('Amount', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                ]),
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('${row['description']}')),
                pw.Padding(padding: const pw.EdgeInsets.all(9), child: pw.Text('Rs. ${total.toStringAsFixed(2)}')),
              ]),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Align(alignment: pw.Alignment.centerRight, child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('Invoice Total: Rs. ${total.toStringAsFixed(2)}'),
              pw.Text('Received: Rs. ${received.toStringAsFixed(2)}'),
              pw.Text('Balance Due: Rs. ${due.toStringAsFixed(2)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
              pw.SizedBox(height: 8),
              pw.Text('Payment Status: ${due <= 0 ? 'PAID' : received > 0 ? 'PARTIALLY PAID' : 'UNPAID'}'),
            ],
          )),
          pw.Spacer(),
          pw.Divider(),
          pw.Text('Generated using Bharat Business Saathi', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromInt(0xFF808080))),
        ],
      ),
    ));
    await Printing.sharePdf(bytes: await pdf.save(), filename: 'Invoice_${row['invoice_no']}.pdf');
  }

  void showInvoiceDetails(Map<String, Object?> row) {
    final total = (row['amount'] as num).toDouble();
    final received = (row['paid'] as num).toDouble();
    final due = total - received;
    final hi = widget.hindi;
    showDialog<void>(context: context, builder: (d) => AlertDialog(
      title: Text('${hi ? 'बिल विवरण' : 'Invoice details'} • ${row['invoice_no']}'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${hi ? 'ग्राहक' : 'Customer'}: ${row['customer']}'),
        if ((row['phone'] as String?)?.isNotEmpty == true) Text('${hi ? 'मोबाइल' : 'Mobile'}: ${row['phone']}'),
        const SizedBox(height: 8),
        Text('${hi ? 'आइटम' : 'Item'}: ${row['description']}'),
        const Divider(),
        Text('${hi ? 'कुल बिल' : 'Bill total'}: ₹${total.toStringAsFixed(2)}'),
        Text('${hi ? 'प्राप्त' : 'Received'}: ₹${received.toStringAsFixed(2)}'),
        Text('${hi ? 'बाकी' : 'Due'}: ₹${due.toStringAsFixed(2)}'),
        const SizedBox(height: 8),
        Text(due <= 0 ? (hi ? 'स्थिति: पूरा भुगतान' : 'Status: Paid') : received > 0 ? (hi ? 'स्थिति: आंशिक भुगतान' : 'Status: Partially paid') : (hi ? 'स्थिति: भुगतान बाकी' : 'Status: Unpaid'),
          style: TextStyle(fontWeight: FontWeight.bold, color: due <= 0 ? Colors.green : Colors.orange)),
      ]),
      actions: [
        TextButton.icon(onPressed: () async { Navigator.pop(d); await shareInvoicePdf(row); }, icon: const Icon(Icons.picture_as_pdf_outlined), label: Text(hi ? 'PDF शेयर करें' : 'Share PDF')),
        FilledButton(onPressed: () => Navigator.pop(d), child: Text(hi ? 'बंद करें' : 'Close')),
      ],
    ));
  }
  Future<void> markPaid(Map<String, Object?> row) async {
    final total = (row['amount'] as num).toDouble();
    final controller = TextEditingController(text: total.toStringAsFixed(0));
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(widget.hindi ? 'प्राप्त भुगतान अपडेट करें' : 'Update received payment'),
      content: TextField(controller: controller, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.hindi ? 'कुल प्राप्त राशि ₹' : 'Total received ₹')),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text(widget.hindi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final v = double.tryParse(controller.text) ?? -1;
        if (v < 0 || v > total) return;
        Navigator.pop(d, true);
      }, child: Text(widget.hindi ? 'अपडेट' : 'Update'))],
    ));
    if (ok == true) {
      await BusinessDatabase.instance.updateInvoicePaid(row['id'] as int, double.parse(controller.text));
      if (mounted) setState(reload);
    }
    controller.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(widget.dueOnly ? (hi ? 'पेमेंट बाकी' : 'Payments due') : widget.customer == null ? (hi ? 'बिलिंग और इनवॉइस' : 'Billing & Invoices') : (hi ? 'ग्राहक स्टेटमेंट' : 'Customer statement'))),
      floatingActionButton: widget.customer == null && !widget.dueOnly ? FloatingActionButton.extended(onPressed: addInvoice, icon: const Icon(Icons.add), label: Text(hi ? 'नया बिल' : 'New bill')) : null,
      body: FutureBuilder<List<Map<String, Object?>>>(future: invoices, builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final allRows = snap.data!;
        final rows = widget.dueOnly ? allRows.where((r) => (r['amount'] as num).toDouble() > (r['paid'] as num).toDouble()).toList() : allRows;
        final total = rows.fold<double>(0, (v, r) => v + (r['amount'] as num).toDouble());
        final paid = rows.fold<double>(0, (v, r) => v + (r['paid'] as num).toDouble());
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _sum(hi ? 'कुल बिल' : 'Billed', total), _sum(hi ? 'प्राप्त' : 'Received', paid), _sum(hi ? 'बाकी' : 'Due', total-paid),
          ]))),
          const SizedBox(height: 10),
          if (rows.isEmpty) Padding(padding: const EdgeInsets.all(28), child: Text(hi ? 'अभी कोई इनवॉइस नहीं है। + बटन से पहला बिल बनाएँ।' : 'No invoices yet. Create your first bill with the + button.')),
          ...rows.map((r) {
            final due = (r['amount'] as num).toDouble() - (r['paid'] as num).toDouble();
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.receipt_long_outlined)),
              title: Text('${r['invoice_no']} • ${r['customer']}', maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${r['description']}\n₹${(r['amount'] as num).toStringAsFixed(2)}  |  ${hi ? 'बाकी' : 'Due'}: ₹${due.toStringAsFixed(2)}'),
              isThreeLine: true,
              trailing: due > 0 ? IconButton(tooltip: hi ? 'भुगतान अपडेट करें' : 'Update payment', onPressed: () => markPaid(r), icon: const Icon(Icons.payments_outlined, color: Colors.green)) : const Icon(Icons.check_circle, color: Colors.green),
              onTap: () => showInvoiceDetails(r),
            ));
          }),
        ]);
      }),
    );
  }
  Widget _sum(String label, double value) => Column(children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)), const SizedBox(height: 4), Text('₹${value.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]);
}

class BusinessReportsScreen extends StatefulWidget {
  final bool hindi;
  const BusinessReportsScreen({super.key, required this.hindi});
  @override
  State<BusinessReportsScreen> createState() => _BusinessReportsScreenState();
}

class _BusinessReportsScreenState extends State<BusinessReportsScreen> {
  String period = 'month';
  late Future<List<dynamic>> data;
  @override
  void initState() { super.initState(); reload(); }
  void reload() => data = Future.wait([
    BusinessDatabase.instance.getTransactions(),
    BusinessDatabase.instance.getPurchases(),
    BusinessDatabase.instance.getExpenses(),
    BusinessDatabase.instance.getInvoices(),
  ]);

  bool inPeriod(Object? raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    if (date == null) return false;
    final now = DateTime.now();
    if (period == 'all') return true;
    if (period == 'week') return !date.isBefore(DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)));
    return date.year == now.year && date.month == now.month;
  }

  double sum(List<Map<String,Object?>> rows, String key) =>
      rows.fold(0, (v,r) => v + ((r[key] as num?)?.toDouble() ?? 0));

  Future<void> shareReport(Map<String,double> totals) async {
    final hi = widget.hindi;
    final pdf = pw.Document();
    final profile = await BusinessDatabase.instance.getBusinessProfile();
    final periodName = period == 'week' ? (hi ? 'पिछले 7 दिन' : 'Last 7 days') : period == 'month' ? (hi ? 'इस महीने' : 'This month') : (hi ? 'सभी रिकॉर्ड' : 'All records');
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(34),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text((profile?['name'] as String?)?.trim().isNotEmpty == true ? profile!['name'] as String : 'BHARAT BUSINESS SAATHI',
          style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text(hi ? 'बिजनेस रिपोर्ट • $periodName' : 'Business Report • $periodName',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 20),
        ...[
          (hi ? 'बिक्री' : 'Sales', totals['sales']!),
          (hi ? 'प्राप्त पेमेंट' : 'Payments received', totals['payments']!),
          (hi ? 'खरीद' : 'Purchases', totals['purchases']!),
          (hi ? 'खर्च' : 'Expenses', totals['expenses']!),
          (hi ? 'कुल इनवॉइस' : 'Total invoiced', totals['billed']!),
          (hi ? 'इनवॉइस बकाया' : 'Invoice due', totals['due']!),
        ].map((item) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColor.fromInt(0xFFE0E6ED)))),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text(item.$1), pw.Text('Rs. ${item.$2.toStringAsFixed(2)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ]),
        )),
        pw.Spacer(),
        pw.Text('Generated using Bharat Business Saathi', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromInt(0xFF808080))),
      ]),
    ));
    await Printing.sharePdf(bytes: await pdf.save(), filename: 'Business_Report.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'बिजनेस रिपोर्ट' : 'Business reports')),
      body: FutureBuilder<List<dynamic>>(
        future: data,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final txAll = snap.data![0] as List<Map<String,Object?>>;
          final purchasesAll = snap.data![1] as List<Map<String,Object?>>;
          final expensesAll = snap.data![2] as List<Map<String,Object?>>;
          final invoicesAll = snap.data![3] as List<Map<String,Object?>>;
          final tx = txAll.where((r) => inPeriod(r['created_at'])).toList();
          final purchases = purchasesAll.where((r) => inPeriod(r['created_at'])).toList();
          final expenses = expensesAll.where((r) => inPeriod(r['created_at'])).toList();
          final invoices = invoicesAll.where((r) => inPeriod(r['created_at'])).toList();
          final totals = <String,double>{
            'sales': sum(tx.where((r) => r['kind'] == 'sale').toList(), 'amount'),
            'payments': sum(tx.where((r) => r['kind'] == 'payment_in').toList(), 'amount'),
            'purchases': sum(purchases, 'amount'),
            'expenses': sum(expenses, 'amount'),
            'billed': sum(invoices, 'amount'),
            'due': invoices.fold<double>(0, (v,r) => v + (((r['amount'] as num?)?.toDouble() ?? 0) - ((r['paid'] as num?)?.toDouble() ?? 0)).clamp(0, double.infinity).toDouble()),
          };
          return RefreshIndicator(
            onRefresh: () async { setState(reload); await data; },
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(hi ? 'रिपोर्ट की अवधि चुनें' : 'Choose report period', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'week', label: Text(hi ? '7 दिन' : '7 days')),
                  ButtonSegment(value: 'month', label: Text(hi ? 'महीना' : 'Month')),
                  ButtonSegment(value: 'all', label: Text(hi ? 'सभी' : 'All')),
                ],
                selected: {period},
                onSelectionChanged: (value) => setState(() => period = value.first),
              ),
              const SizedBox(height: 16),
              Text(hi ? 'चुनी गई अवधि का सार' : 'Summary for selected period', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 10),
              _report(hi ? 'बिक्री' : 'Sales', totals['sales']!),
              _report(hi ? 'प्राप्त पेमेंट' : 'Payments received', totals['payments']!),
              _report(hi ? 'खरीद' : 'Purchases', totals['purchases']!),
              _report(hi ? 'खर्च' : 'Expenses', totals['expenses']!),
              _report(hi ? 'कुल इनवॉइस' : 'Total invoiced', totals['billed']!),
              _report(hi ? 'इनवॉइस बकाया' : 'Invoice due', totals['due']!),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => shareReport(totals),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(hi ? 'PDF रिपोर्ट शेयर करें' : 'Share PDF report'),
              ),
              const SizedBox(height: 8),
              Card(child: ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: Text(hi ? 'CSV डेटा एक्सपोर्ट' : 'Export data as CSV'),
                subtitle: Text(hi ? 'सभी रिकॉर्ड कॉपी करके शीट में सेव करें' : 'Copy all records and save in a spreadsheet'),
                onTap: () async {
                  final b = StringBuffer('Type,Reference,Description,Amount,Received,Date\\n');
                  for (final r in invoicesAll) { b.writeln('Invoice,"${r['invoice_no']}","${r['customer']} - ${r['description']}",${r['amount']},${r['paid']},"${r['created_at']}"'); }
                  for (final r in txAll) { b.writeln('Transaction,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
                  for (final r in purchasesAll) { b.writeln('Purchase,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
                  for (final r in expensesAll) { b.writeln('Expense,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
                  final csv = b.toString();
                  await showDialog<void>(context: context, builder: (d) => AlertDialog(
                    title: Text(hi ? 'CSV डेटा तैयार है' : 'CSV data ready'),
                    content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: SelectableText(csv, style: const TextStyle(fontSize: 11)))),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d), child: Text(hi ? 'बंद करें' : 'Close')),
                      FilledButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: csv)); Navigator.pop(d); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hi ? 'CSV कॉपी हो गया' : 'CSV copied'))); }, icon: const Icon(Icons.copy), label: Text(hi ? 'कॉपी करें' : 'Copy')),
                    ],
                  ));
                },
              )),
            ]),
          );
        },
      ),
    );
  }

  Widget _report(String label, double value) => Card(child: ListTile(
    leading: const Icon(Icons.analytics_outlined, color: Color(0xFF1769C2)),
    title: Text(label),
    trailing: Text('₹${value.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800)),
  ));
}



class AiExpenseReviewScreen extends StatelessWidget {
  final bool hindi;
  const AiExpenseReviewScreen({super.key,required this.hindi});
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI खर्च समीक्षा':'AI Expense Review')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getExpenses(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'खर्च डेटा नहीं मिला।':'Expense data unavailable.'));
      final totals=<String,double>{};
      for(final row in snap.data!){final cat=(row['category']??'Other').toString();final amount=row['amount'] is num?(row['amount'] as num).toDouble():0.0;totals[cat]=(totals[cat]??0)+amount;}
      final sorted=totals.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
      final total=sorted.fold<double>(0,(v,e)=>v+e.value);
      return ListView(padding:const EdgeInsets.all(16),children:[
        _InsightTile(label:hindi?'कुल दर्ज खर्च':'Total recorded expenses',value:_aiMoney(total),icon:Icons.money_off_csred_outlined),
        _AiInsightCard(title:hindi?'सबसे बड़ा खर्च वर्ग':'Largest expense category',detail:sorted.isEmpty?(hindi?'अभी खर्च रिकॉर्ड नहीं हैं।':'No expense records yet.'): '${sorted.first.key} • ${_aiMoney(sorted.first.value)}',icon:Icons.insights_outlined),
        ...sorted.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text(total<=0?'0%':'${(e.value/total*100).toStringAsFixed(1)}% of recorded expenses'),trailing:Text(_aiMoney(e.value),style:const TextStyle(fontWeight:FontWeight.w800))))),
        Padding(padding:const EdgeInsets.all(10),child:Text(hindi?'यह रिकॉर्ड का सार है, अपने-आप खर्च घटाने की सलाह या टैक्स निर्णय नहीं।':'This summarizes saved records; it is not an automatic cost-cutting or tax recommendation.',style:const TextStyle(fontSize:12,color:Colors.grey))),
      ]);
    }),
  );
}

class BusinessAssistantScreen extends StatelessWidget {
  final bool hindi;
  const BusinessAssistantScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'बिजनेस AI सहायक' : 'Business Assistant')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getProducts(), BusinessDatabase.instance.getInvoices(), BusinessDatabase.instance.getExpenses(), BusinessDatabase.instance.getPurchases()]),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final tx = snap.data![0] as List<Map<String,Object?>>, products = snap.data![1] as List<Map<String,Object?>>, invoices = snap.data![2] as List<Map<String,Object?>>, expenses = snap.data![3] as List<Map<String,Object?>>, purchases = snap.data![4] as List<Map<String,Object?>>;
        final sales = tx.where((r) => r['kind'] == 'sale').fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
        final expense = expenses.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble());
        final low = products.where((r)=>(r['quantity'] as num).toInt() <= 5).length;
        final due = invoices.fold<double>(0,(v,r)=>v+((r['amount'] as num).toDouble()-(r['paid'] as num).toDouble()));
        final tips = <String>[
          if (low > 0) (hindi ? '$low प्रोडक्ट का स्टॉक 5 या उससे कम है। खरीद की जरूरत जाँचें।' : '$low products have stock of 5 or less. Review replenishment.'),
          if (due > 0) (hindi ? 'इनवॉइस में ₹${due.toStringAsFixed(2)} बाकी हैं। ग्राहक स्टेटमेंट देखकर फॉलो-अप करें।' : '₹${due.toStringAsFixed(2)} is outstanding on invoices. Review customer statements.'),
          if (sales > 0 && expense > sales) (hindi ? 'दर्ज खर्च बिक्री से अधिक हैं। सभी रिकॉर्ड और अवधि जाँचें।' : 'Recorded expenses exceed sales. Check entries and date ranges.'),
          if (low == 0 && due == 0 && !(sales > 0 && expense > sales)) (hindi ? 'अभी कोई खास चेतावनी नहीं। बिक्री, स्टॉक और बकाया नियमित जाँचते रहें।' : 'No major flags from current records. Keep reviewing sales, stock and dues.'),
        ];
        return ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED), size: 34), const SizedBox(height: 8),
            Text(hindi ? 'रिकॉर्ड-आधारित बिजनेस इनसाइट्स' : 'Insights based on your records', style: const TextStyle(fontWeight: FontWeight.w800,fontSize:17)),
            Text(hindi ? 'ये ऑटोमैटिक सुझाव हैं, अंतिम निर्णय आपके हैं।' : 'These are automated hints; you make the final decisions.', style: const TextStyle(color: Colors.grey,fontSize:12)),
          ]))),
          ...tips.map((t)=>Card(child: ListTile(leading: const Icon(Icons.lightbulb_outline,color: Color(0xFF7C3AED)),title: Text(t)))),
          Card(child: ListTile(title: Text(hindi ? 'कुल खरीद रिकॉर्ड' : 'Recorded purchases'), trailing: Text('₹${purchases.fold<double>(0,(v,r)=>v+(r['amount'] as num).toDouble()).toStringAsFixed(0)}'))),
        ]);
      },
    ),
  );
}

class BusinessKnowledgeScreen extends StatelessWidget {
  final bool hindi;
  const BusinessKnowledgeScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) {
    final topics = hindi ? <(String,String,IconData)>[
      ('दैनिक हिसाब','हर बिक्री, खरीद, खर्च और प्राप्त भुगतान उसी दिन दर्ज करें।',Icons.menu_book_outlined),
      ('स्टॉक नियंत्रण','कम स्टॉक की सूची नियमित देखें और खरीद रिकॉर्ड से मात्रा मिलाएँ।',Icons.inventory_2_outlined),
      ('ग्राहक उधारी','हर ग्राहक का बिल और प्राप्त भुगतान अलग दर्ज करें। बकाया का मिलान करें।',Icons.people_outline),
      ('GST रिकॉर्ड','GST लागू होने पर सही टैक्स दर और वैध विवरण रखें। रिटर्न से पहले योग्य टैक्स विशेषज्ञ से जाँच कराएँ।',Icons.account_balance_outlined),
      ('डेटा सुरक्षा','समय-समय पर रिकॉर्ड का बैकअप रखें और OTP/पासवर्ड किसी से साझा न करें।',Icons.security_outlined),
    ] : <(String,String,IconData)>[
      ('Daily bookkeeping','Record every sale, purchase, expense and payment on the same day.',Icons.menu_book_outlined),
      ('Stock control','Review low-stock items regularly and reconcile purchase quantities.',Icons.inventory_2_outlined),
      ('Customer credit','Record each customer invoice and payment separately, then reconcile dues.',Icons.people_outline),
      ('GST records','Use the applicable tax rate and valid details. Have filings checked by a qualified tax professional.',Icons.account_balance_outlined),
      ('Data safety','Keep regular backups and never share OTPs or passwords.',Icons.security_outlined),
    ];
    return Scaffold(appBar: AppBar(title: Text(hindi ? 'बिजनेस ज्ञान केंद्र' : 'Business Knowledge Center')),body: ListView(padding: const EdgeInsets.all(14),children: [
      Card(child: Padding(padding: const EdgeInsets.all(16),child: Text(hindi ? 'छोटे कारोबार के लिए काम की जानकारी' : 'Practical guidance for small businesses',style: const TextStyle(fontWeight: FontWeight.w800,fontSize:17)))),
      ...topics.map((t)=>Card(child: ListTile(leading: Icon(t.$3,color: const Color(0xFF1769C2)),title: Text(t.$1,style: const TextStyle(fontWeight: FontWeight.bold)),subtitle: Text(t.$2)))),
    ]));
  }
}


class SmartReminderCenterScreen extends StatelessWidget {
  final bool hindi;
  const SmartReminderCenterScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:Text(hindi?'स्मार्ट रिमाइंडर सेंटर':'Smart Reminder Center')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getProducts()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load reminders'));
      final invoices=snap.data![0] as List<Map<String,Object?>>;
      final products=snap.data![1] as List<Map<String,Object?>>;
      final now=DateTime.now();
      final cards=<Widget>[];
      for(final r in invoices){final due=((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0);final d=DateTime.tryParse(r['created_at']?.toString()??'');if(due>0&&d!=null&&now.difference(d).inDays>=7){cards.add(Card(child:ListTile(leading:const Icon(Icons.payments_outlined,color:Color(0xFFD97706)),title:Text(hindi?'भुगतान फॉलो-अप':'Payment follow-up'),subtitle:Text((r['customer']??'').toString()+' • '+(r['invoice_no']??'').toString()+' • ₹'+due.toStringAsFixed(2)+' '+(hindi?'बाकी':'due')))));}}
      for(final r in products){final q=(r['quantity'] as num?)?.toInt()??0;if(q<=5){cards.add(Card(child:ListTile(leading:Icon(Icons.inventory_2_outlined,color:q<=0?Colors.red:Colors.orange),title:Text(q<=0?(hindi?'स्टॉक खत्म':'Out of stock'):(hindi?'स्टॉक कम है':'Low stock')),subtitle:Text((r['name']??'').toString()+' • '+q.toString()))));}}
      return ListView(padding:const EdgeInsets.all(14),children:[Card(child:ListTile(leading:const Icon(Icons.notifications_active_outlined),title:Text(hindi?'सेव किए गए बिल और स्टॉक से रिमाइंडर':'Reminders from saved invoices and stock'))),if(cards.isEmpty)Padding(padding:const EdgeInsets.all(24),child:Text(hindi?'अभी कोई जरूरी रिमाइंडर नहीं है।':'No important reminders right now.')), ...cards,Padding(padding:const EdgeInsets.all(8),child:Text(hindi?'नोट: 7 दिन पुराने बकाया बिल दिखते हैं। यह इन-ऐप रिमाइंडर है, फोन नोटिफिकेशन नहीं।':'Note: unpaid invoices at least 7 days old are shown. These are in-app reminders, not phone notifications.',style:const TextStyle(fontSize:11,color:Color(0xFF718096))))]);
    }));
}

class CashFlowAnalysisScreen extends StatelessWidget {
  final bool hindi;
  const CashFlowAnalysisScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'कैश फ्लो विश्लेषण':'Cash Flow Analysis')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getTransactions(),BusinessDatabase.instance.getExpenses(),BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getSalaryRecords()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load data'));
      final tx=snap.data![0] as List<Map<String,Object?>>;
      final expenses=snap.data![1] as List<Map<String,Object?>>;
      final purchases=snap.data![2] as List<Map<String,Object?>>;
      final salaries=snap.data![3] as List<Map<String,Object?>>;
      final now=DateTime.now();
      bool month(Object? v){final d=DateTime.tryParse(v?.toString()??'');return d!=null&&d.year==now.year&&d.month==now.month;}
      double sum(List<Map<String,Object?>> rows,String field,String date)=>rows.where((r)=>month(r[date])).fold<double>(0,(a,r)=>a+((r[field] as num?)?.toDouble()??0));
      final incoming=tx.where((r)=>r['kind']=='payment_in'&&month(r['created_at'])).fold<double>(0,(a,r)=>a+((r['amount'] as num?)?.toDouble()??0));
      final outgoing=tx.where((r)=>r['kind']=='payment_out'&&month(r['created_at'])).fold<double>(0,(a,r)=>a+((r['amount'] as num?)?.toDouble()??0))+sum(expenses,'amount','created_at')+sum(purchases,'amount','created_at')+sum(salaries,'amount','paid_at');
      Widget metric(String title,double value,Color color,IconData icon)=>Card(child:ListTile(leading:Icon(icon,color:color),title:Text(title),trailing:Text('₹'+value.toStringAsFixed(2),style:TextStyle(fontWeight:FontWeight.w900,color:color))));
      return ListView(padding:const EdgeInsets.all(14),children:[Card(child:ListTile(title:Text(hindi?'इस महीने का दर्ज कैश फ्लो':'Recorded cash flow this month',style:const TextStyle(fontWeight:FontWeight.w800)))),metric(hindi?'प्राप्त पेमेंट':'Incoming payments',incoming,const Color(0xFF16865A),Icons.south_west),metric(hindi?'खर्च और भुगतान':'Outgoing payments',outgoing,const Color(0xFFD97706),Icons.north_east),metric(hindi?'अनुमानित नेट कैश फ्लो':'Estimated net cash flow',incoming-outgoing,incoming>=outgoing?const Color(0xFF16865A):Colors.red,Icons.account_balance_wallet_outlined),Text(hindi?'केवल ऐप में दर्ज लेन-देन, खरीद, खर्च और सैलरी शामिल हैं। यह बैंक बैलेंस नहीं है।':'Includes only recorded transactions, purchases, expenses and salaries. This is not a bank balance.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))]);
    }));
}

class QuotationMakerScreen extends StatefulWidget {
  final bool hindi;
  const QuotationMakerScreen({super.key,required this.hindi});
  @override
  State<QuotationMakerScreen> createState()=>_QuotationMakerScreenState();
}
class _QuotationMakerScreenState extends State<QuotationMakerScreen>{
  final customer=TextEditingController(),phone=TextEditingController(),item=TextEditingController(),qty=TextEditingController(text:'1'),rate=TextEditingController(),validity=TextEditingController(text:'7 days'),notes=TextEditingController();
  bool busy=false;
  @override
  void dispose(){customer.dispose();phone.dispose();item.dispose();qty.dispose();rate.dispose();validity.dispose();notes.dispose();super.dispose();}
  Future<void> share() async{
    final hi=widget.hindi;final q=int.tryParse(qty.text.trim());final p=double.tryParse(rate.text.trim());
    if(customer.text.trim().isEmpty||item.text.trim().isEmpty||q==null||q<=0||p==null||p<0){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(hi?'ग्राहक, आइटम, मात्रा और रेट भरें।':'Enter customer, item, quantity and rate.')));return;}
    setState(()=>busy=true);
    try{
      final profile=await BusinessDatabase.instance.getBusinessProfile();final total=q*p;final doc=pw.Document();
      doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,build:(ctx)=>pw.Padding(padding:const pw.EdgeInsets.all(28),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
        pw.Text((profile?['name']??'BHARAT BUSINESS SAATHI').toString(),style:pw.TextStyle(fontSize:22,fontWeight:pw.FontWeight.bold)),
        if((profile?['address']??'').toString().isNotEmpty)pw.Text(profile!['address'].toString()),
        if((profile?['phone']??'').toString().isNotEmpty)pw.Text('Phone: '+profile!['phone'].toString()),
        pw.SizedBox(height:24),pw.Text(hi?'मूल्य कोटेशन':'PRICE QUOTATION',style:pw.TextStyle(fontSize:19,fontWeight:pw.FontWeight.bold)),
        pw.SizedBox(height:12),pw.Text((hi?'ग्राहक: ':'Customer: ')+customer.text.trim()),
        if(phone.text.trim().isNotEmpty)pw.Text((hi?'मोबाइल: ':'Mobile: ')+phone.text.trim()),
        pw.SizedBox(height:16),pw.Table.fromTextArray(headers:[hi?'विवरण':'Description',hi?'मात्रा':'Qty',hi?'रेट':'Rate',hi?'कुल':'Total'],data:[[item.text.trim(),q.toString(),'Rs. '+p.toStringAsFixed(2),'Rs. '+total.toStringAsFixed(2)]]),
        pw.SizedBox(height:14),pw.Align(alignment:pw.Alignment.centerRight,child:pw.Text((hi?'कुल राशि: ':'Grand Total: ')+'Rs. '+total.toStringAsFixed(2),style:pw.TextStyle(fontSize:16,fontWeight:pw.FontWeight.bold))),
        pw.SizedBox(height:16),pw.Text((hi?'वैधता: ':'Validity: ')+(validity.text.trim().isEmpty?'7 days':validity.text.trim())),
        if(notes.text.trim().isNotEmpty)pw.Text((hi?'नोट: ':'Notes: ')+notes.text.trim()),
        pw.Spacer(),pw.Text(hi?'यह कोटेशन है, टैक्स इनवॉइस नहीं।':'This is a quotation, not a tax invoice.',style:const pw.TextStyle(fontSize:9))
      ]))));
      await Printing.sharePdf(bytes:await doc.save(),filename:'quotation_'+DateTime.now().millisecondsSinceEpoch.toString()+'.pdf');
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text((hi?'PDF नहीं बन पाया: ':'Could not create PDF: ')+e.toString())));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context){final hi=widget.hindi;InputDecoration dec(String en,String hn)=>InputDecoration(labelText:hi?hn:en,border:const OutlineInputBorder());
    return Scaffold(appBar:AppBar(title:Text(hi?'कोटेशन मेकर':'Quotation Maker')),body:ListView(padding:const EdgeInsets.all(16),children:[
      TextField(controller:customer,decoration:dec('Customer name','ग्राहक का नाम')),const SizedBox(height:10),
      TextField(controller:phone,keyboardType:TextInputType.phone,decoration:dec('Mobile (optional)','मोबाइल (वैकल्पिक)')),const SizedBox(height:10),
      TextField(controller:item,decoration:dec('Product / Service','प्रोडक्ट / सर्विस')),const SizedBox(height:10),
      Row(children:[Expanded(child:TextField(controller:qty,keyboardType:TextInputType.number,decoration:dec('Quantity','मात्रा'))),const SizedBox(width:10),Expanded(child:TextField(controller:rate,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:dec('Unit rate (₹)','प्रति यूनिट रेट (₹)')))]),const SizedBox(height:10),
      TextField(controller:validity,decoration:dec('Validity','वैधता')),const SizedBox(height:10),
      TextField(controller:notes,maxLines:3,decoration:dec('Notes / Terms','नोट / शर्तें')),const SizedBox(height:18),
      FilledButton.icon(onPressed:busy?null:share,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.picture_as_pdf),label:Text(hi?'PDF बनाकर शेयर करें':'Create & Share PDF')),
      const SizedBox(height:8),Text(hi?'PDF शेयर होगा; यह अभी इनवॉइस रिकॉर्ड में सेव नहीं होगा।':'The PDF is shareable; it is not saved as an invoice record.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))
    ]));
  }
}


class TopCustomerInsightsScreen extends StatelessWidget {
  final bool hindi;
  const TopCustomerInsightsScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'टॉप ग्राहक इनसाइट्स':'Top Customer Insights')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load customer data'));
      final map=<String,Map<String,double>>{};
      for(final r in snap.data!){final name=(r['customer']??'').toString().trim();if(name.isEmpty)continue;final v=map.putIfAbsent(name,()=>{'billed':0,'paid':0,'due':0,'count':0});final amount=(r['amount'] as num?)?.toDouble()??0;final paid=(r['paid'] as num?)?.toDouble()??0;v['billed']=(v['billed']??0)+amount;v['paid']=(v['paid']??0)+paid;v['due']=(v['due']??0)+(amount-paid).clamp(0,double.infinity);v['count']=(v['count']??0)+1;}
      final entries=map.entries.toList()..sort((a,b)=>(b.value['billed']??0).compareTo(a.value['billed']??0));
      if(entries.isEmpty)return Center(child:Text(hindi?'अभी ग्राहक इनवॉइस रिकॉर्ड नहीं हैं।':'No customer invoice records yet.'));
      return ListView(padding:const EdgeInsets.all(14),children:[Text(hindi?'कुल बिलिंग के आधार पर ग्राहक क्रम':'Customers ranked by total invoiced amount',style:const TextStyle(color:Color(0xFF718096))),const SizedBox(height:8),...entries.asMap().entries.map((e){final v=e.value.value;return Card(child:ListTile(leading:CircleAvatar(child:Text((e.key+1).toString())),title:Text(e.value.key,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text((hindi?'इनवॉइस: ':'Invoices: ')+(v['count']??0).toStringAsFixed(0)+' • '+(hindi?'प्राप्त: ₹':'Paid: ₹')+(v['paid']??0).toStringAsFixed(0)+' • '+(hindi?'बाकी: ₹':'Due: ₹')+(v['due']??0).toStringAsFixed(0)),trailing:Text('₹'+(v['billed']??0).toStringAsFixed(0),style:const TextStyle(fontWeight:FontWeight.w900))));})]);
    }));
}

class RepeatCustomerInsightsScreen extends StatelessWidget {
  final bool hindi;
  const RepeatCustomerInsightsScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'दोबारा आने वाले ग्राहक':'Repeat Customer Insights')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load customer data'));
      final counts=<String,int>{};final totals=<String,double>{};
      for(final r in snap.data!){final n=(r['customer']??'').toString().trim();if(n.isEmpty)continue;counts[n]=(counts[n]??0)+1;totals[n]=(totals[n]??0)+((r['amount'] as num?)?.toDouble()??0);}
      final repeated=counts.entries.where((e)=>e.value>1).toList()..sort((a,b)=>b.value.compareTo(a.value));
      final repeatInvoices=repeated.fold<int>(0,(sum,e)=>sum+e.value);
      return ListView(padding:const EdgeInsets.all(14),children:[
        Card(child:ListTile(title:Text(hindi?'कुल ग्राहक':'Customers with invoices'),trailing:Text(counts.length.toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)))),
        Card(child:ListTile(title:Text(hindi?'दो या अधिक इनवॉइस वाले ग्राहक':'Customers with 2+ invoices'),trailing:Text(repeated.length.toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)))),
        Card(child:ListTile(title:Text(hindi?'इन ग्राहकों के कुल इनवॉइस':'Invoices from repeat customers'),trailing:Text(repeatInvoices.toString(),style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18)))),
        const SizedBox(height:8),if(repeated.isEmpty)Text(hindi?'अभी दोबारा खरीद/बिलिंग का रिकॉर्ड नहीं है।':'No repeat invoice records yet.'),
        ...repeated.map((e)=>Card(child:ListTile(leading:const Icon(Icons.people_alt_outlined),title:Text(e.key),subtitle:Text((hindi?'इनवॉइस: ':'Invoices: ')+e.value.toString()),trailing:Text('₹'+(totals[e.key]??0).toStringAsFixed(0),style:const TextStyle(fontWeight:FontWeight.w800)))))
      ]);
    }));
}

class MonthlyComparisonScreen extends StatelessWidget {
  final bool hindi;
  const MonthlyComparisonScreen({super.key,required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'मासिक तुलना':'Monthly Comparison')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getTransactions(),BusinessDatabase.instance.getExpenses()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load comparison'));
      final invoices=snap.data![0] as List<Map<String,Object?>>;final tx=snap.data![1] as List<Map<String,Object?>>;final expenses=snap.data![2] as List<Map<String,Object?>>;
      final now=DateTime.now();final current=DateTime(now.year,now.month);final previous=DateTime(now.year,now.month-1);
      bool isMonth(Object? value,DateTime m){final d=DateTime.tryParse(value?.toString()??'');return d!=null&&d.year==m.year&&d.month==m.month;}
      double total(List<Map<String,Object?>> rows,String date,String field,DateTime m)=>rows.where((r)=>isMonth(r[date],m)).fold<double>(0,(a,r)=>a+((r[field] as num?)?.toDouble()??0));
      final curBill=total(invoices,'created_at','amount',current);final prevBill=total(invoices,'created_at','amount',previous);
      final curPaid=total(tx,'created_at','amount',current);final prevPaid=total(tx,'created_at','amount',previous);
      final curExp=total(expenses,'created_at','amount',current);final prevExp=total(expenses,'created_at','amount',previous);
      String delta(double a,double b){if(b==0)return a==0?'0%':(hindi?'पिछले महीने डेटा नहीं':'No previous month data');final p=(a-b).abs()/b*100;return (a>=b?'↑ ':'↓ ')+p.toStringAsFixed(1)+'%';}
      Widget pair(String label,double a,double b)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:8),Row(children:[Expanded(child:Text((hindi?'पिछला: ₹':'Previous: ₹')+b.toStringAsFixed(0))),Expanded(child:Text((hindi?'वर्तमान: ₹':'Current: ₹')+a.toStringAsFixed(0),style:const TextStyle(fontWeight:FontWeight.w800))),Text(delta(a,b),style:const TextStyle(fontWeight:FontWeight.w800))]) ])));
      return ListView(padding:const EdgeInsets.all(14),children:[Text(hindi?'वर्तमान महीना बनाम पिछला महीना':'Current month compared with previous month',style:const TextStyle(color:Color(0xFF718096))),pair(hindi?'इनवॉइस बिलिंग':'Invoice billing',curBill,prevBill),pair(hindi?'दर्ज लेन-देन राशि':'Recorded transactions',curPaid,prevPaid),pair(hindi?'दर्ज खर्च':'Recorded expenses',curExp,prevExp),Text(hindi?'नोट: लेन-देन में सभी प्रकार शामिल हैं; यह केवल तुलना है, लाभ का प्रमाण नहीं।':'Note: transactions include all transaction types; this is a comparison, not proof of profit.',style:const TextStyle(fontSize:11,color:Color(0xFF718096)))]);
    }));
}

class DashboardScreen extends StatefulWidget {
  final bool hindi;
  const DashboardScreen({super.key, required this.hindi});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class StockMovementInsightsScreen extends StatelessWidget {
 final bool hindi; const StockMovementInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'स्टॉक मूवमेंट इनसाइट्स':'Stock Movement Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getStockMovements(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load stock movements'));
 final rows=snap.data!;final added=rows.where((r)=>((r['change_qty'] as num?)?.toInt()??0)>0).fold<int>(0,(v,r)=>v+((r['change_qty'] as num?)?.toInt()??0));final reduced=rows.where((r)=>((r['change_qty'] as num?)?.toInt()??0)<0).fold<int>(0,(v,r)=>v+((r['change_qty'] as num?)?.toInt().abs()??0));
 return ListView(padding:const EdgeInsets.all(14),children:[Row(children:[Expanded(child:_InsightTile(label:hindi?'स्टॉक जोड़ा':'Units added',value:'$added',icon:Icons.add_box_outlined)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'स्टॉक घटा':'Units reduced',value:'$reduced',icon:Icons.remove_circle_outline))]),const SizedBox(height:12),Text(hindi?'हाल के बदलाव':'Recent movements',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(rows.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी कोई स्टॉक बदलाव दर्ज नहीं है।':'No stock movements recorded yet.')),...rows.map((r){final q=(r['change_qty'] as num?)?.toInt()??0;final d=DateTime.tryParse(r['created_at']?.toString()??'');final date=d==null?'':d.toLocal().toString().substring(0,16);return Card(child:ListTile(leading:Icon(q>=0?Icons.trending_up:Icons.trending_down,color:q>=0?Colors.green:Colors.red),title:Text((r['product_name']??'').toString()),subtitle:Text((r['reason']??'').toString()+' • '+date),trailing:Text((q>0?'+':'')+q.toString(),style:TextStyle(fontWeight:FontWeight.w800,color:q>=0?Colors.green:Colors.red))));})]);
 }));
}
class PurchaseOrderInsightsScreen extends StatelessWidget {
 final bool hindi; const PurchaseOrderInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'खरीद ऑर्डर इनसाइट्स':'Purchase Order Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getPurchaseOrders(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load purchase orders'));
 final rows=snap.data!;final pending=rows.where((r)=>r['status']=='Pending'||r['status']=='Ordered').length;final partial=rows.where((r)=>r['status']=='Partially Received').length;final received=rows.where((r)=>r['status']=='Received').length;final value=rows.fold<double>(0,(v,r)=>v+((r['quantity'] as num?)?.toDouble()??0)*((r['rate'] as num?)?.toDouble()??0));
 return ListView(padding:const EdgeInsets.all(14),children:[Row(children:[Expanded(child:_InsightTile(label:hindi?'कुल ऑर्डर':'Total orders',value:rows.length.toString(),icon:Icons.assignment_outlined)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'ऑर्डर वैल्यू':'Order value',value:'₹'+value.toStringAsFixed(0),icon:Icons.currency_rupee))]),_InsightTile(label:hindi?'पेंडिंग':'Pending',value:pending.toString(),icon:Icons.hourglass_empty),_InsightTile(label:hindi?'आंशिक प्राप्त':'Partially received',value:partial.toString(),icon:Icons.pending_actions),_InsightTile(label:hindi?'पूरी तरह प्राप्त':'Received',value:received.toString(),icon:Icons.task_alt),Text(hindi?'ऑर्डर सूची':'Order list',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(rows.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी कोई खरीद ऑर्डर नहीं है।':'No purchase orders yet.')),...rows.map((r)=>Card(child:ListTile(title:Text((r['order_no']??'').toString()+' • '+(r['item_name']??'').toString()),subtitle:Text((r['supplier']??'').toString()+' • '+(r['received_qty']??0).toString()+'/'+(r['quantity']??0).toString()),trailing:Text((r['status']??'').toString(),style:const TextStyle(fontWeight:FontWeight.w700)))))]);
 }));
}
class EmployeeAttendanceInsightsScreen extends StatelessWidget {
 final bool hindi; const EmployeeAttendanceInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'कर्मचारी अटेंडेंस इनसाइट्स':'Employee Attendance Insights')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getEmployees(),BusinessDatabase.instance.getAttendance()]),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load attendance'));
 final employees=snap.data![0] as List<Map<String,Object?>>;final rows=snap.data![1] as List<Map<String,Object?>>;final present=rows.where((r)=>r['status']=='Present').length;final absent=rows.where((r)=>r['status']=='Absent').length;final map=<String,Map<String,int>>{};
 for(final r in rows){final name=(r['employee_name']??'').toString();final m=map.putIfAbsent(name,()=>{'Present':0,'Absent':0,'Leave':0});final st=(r['status']??'').toString();if(m.containsKey(st))m[st]=(m[st]??0)+1;}
 return ListView(padding:const EdgeInsets.all(14),children:[Row(children:[Expanded(child:_InsightTile(label:hindi?'कर्मचारी':'Employees',value:employees.length.toString(),icon:Icons.groups_outlined)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'कुल एंट्री':'Attendance entries',value:rows.length.toString(),icon:Icons.event_note_outlined))]),Row(children:[Expanded(child:_InsightTile(label:hindi?'उपस्थित':'Present',value:present.toString(),icon:Icons.check_circle_outline)),const SizedBox(width:8),Expanded(child:_InsightTile(label:hindi?'अनुपस्थित':'Absent',value:absent.toString(),icon:Icons.cancel_outlined))]),Text(hindi?'कर्मचारी के अनुसार':'By employee',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(map.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी अटेंडेंस रिकॉर्ड नहीं है।':'No attendance records yet.')),...map.entries.map((e)=>Card(child:ListTile(title:Text(e.key),subtitle:Text((hindi?'उपस्थित':'Present')+': '+e.value['Present'].toString()+' • '+(hindi?'अनुपस्थित':'Absent')+': '+e.value['Absent'].toString()+' • '+(hindi?'छुट्टी':'Leave')+': '+e.value['Leave'].toString()))))]);
 }));
}
class _InsightTile extends StatelessWidget {
 final String label,value;final IconData icon;const _InsightTile({required this.label,required this.value,required this.icon});
 @override Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:const Color(0xFF2563A6)),const SizedBox(height:8),Text(value,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),Text(label,style:const TextStyle(fontSize:11,color:Colors.grey))])));
}



class SupplierPaymentInsightsScreen extends StatelessWidget {
 final bool hindi; const SupplierPaymentInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'सप्लायर पेमेंट इनसाइट्स':'Supplier Payment Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getAllSupplierPayments(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load supplier payments'));
 final rows=snap.data!;final total=rows.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));final bySupplier=<String,double>{};for(final r in rows){final n=(r['supplier']??'').toString();bySupplier[n]=(bySupplier[n]??0)+((r['amount'] as num?)?.toDouble()??0);}final ranked=bySupplier.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'कुल सप्लायर पेमेंट':'Total supplier payments',value:'₹'+total.toStringAsFixed(2),icon:Icons.payments_outlined),_InsightTile(label:hindi?'पेमेंट एंट्री':'Payment entries',value:rows.length.toString(),icon:Icons.receipt_long_outlined),Text(hindi?'सप्लायर के अनुसार':'By supplier',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(ranked.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Text(hindi?'अभी कोई पेमेंट दर्ज नहीं है।':'No supplier payments recorded yet.')),...ranked.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('₹'+e.value.toStringAsFixed(2),style:const TextStyle(fontWeight:FontWeight.w800))))),Text(hindi?'हाल के पेमेंट':'Recent payments',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),...rows.take(30).map((r)=>Card(child:ListTile(title:Text((r['supplier']??'').toString()),subtitle:Text((r['note']??'').toString()),trailing:Text('₹'+((r['amount'] as num?)?.toStringAsFixed(2)??'0.00')))))]);
 }));
}
class SalaryPaymentInsightsScreen extends StatelessWidget {
 final bool hindi; const SalaryPaymentInsightsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'सैलरी पेमेंट इनसाइट्स':'Salary Payment Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getSalaryRecords(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load salary records'));
 final rows=snap.data!;final total=rows.fold<double>(0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));final months=<String,double>{};for(final r in rows){final m=(r['month']??'').toString();months[m]=(months[m]??0)+((r['amount'] as num?)?.toDouble()??0);}final sorted=months.entries.toList()..sort((a,b)=>b.key.compareTo(a.key));
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'कुल भुगतान की गई सैलरी':'Total salary paid',value:'₹'+total.toStringAsFixed(2),icon:Icons.account_balance_wallet_outlined),_InsightTile(label:hindi?'पेमेंट रिकॉर्ड':'Salary payment records',value:rows.length.toString(),icon:Icons.receipt_long_outlined),Text(hindi?'महीने के अनुसार':'Monthly summary',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),if(sorted.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Text(hindi?'अभी सैलरी पेमेंट दर्ज नहीं है।':'No salary payments recorded yet.')),...sorted.map((e)=>Card(child:ListTile(title:Text(e.key),trailing:Text('₹'+e.value.toStringAsFixed(2),style:const TextStyle(fontWeight:FontWeight.w800))))),Text(hindi?'हाल के भुगतान':'Recent payments',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),...rows.take(40).map((r)=>Card(child:ListTile(title:Text((r['employee_name']??'').toString()),subtitle:Text((r['month']??'').toString()),trailing:Text('₹'+((r['amount'] as num?)?.toStringAsFixed(2)??'0.00')))))]);
 }));
}
class BusinessActivityTimelineScreen extends StatelessWidget {
 final bool hindi; const BusinessActivityTimelineScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'बिजनेस एक्टिविटी टाइमलाइन':'Business Activity Timeline')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getBusinessActivity(),builder:(context,snap){
 if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ':'Could not load business activity'));
 final rows=snap.data!;return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'कुल गतिविधियाँ':'Total activities',value:rows.length.toString(),icon:Icons.timeline_outlined),if(rows.isEmpty)Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'अभी कोई गतिविधि दर्ज नहीं है।':'No business activity recorded yet.')),...rows.map((r){final d=DateTime.tryParse((r['activity_at']??'').toString());final date=d==null?'':d.toLocal().toString().substring(0,16);final kind=(r['kind']??'').toString();return Card(child:ListTile(leading:const Icon(Icons.circle,color:Color(0xFF2563A6),size:12),title:Text((r['title']??'').toString()),subtitle:Text(kind+' • '+date),trailing:Text(kind=='Stock movement'?'0':'₹'+((r['amount'] as num?)?.toStringAsFixed(2)??'0.00'),style:const TextStyle(fontWeight:FontWeight.w700))));})]);
 }));
}


class ProductPerformanceInsightsScreen extends StatelessWidget {
  final bool hindi;
  const ProductPerformanceInsightsScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'प्रोडक्ट परफॉर्मेंस' : 'Product Performance Insights')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getProducts(), BusinessDatabase.instance.getStockMovements()]),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(hindi ? 'डेटा लोड नहीं हुआ।' : 'Could not load product data.'));
        final products = snap.data![0] as List<Map<String,Object?>>;
        final movements = snap.data![1] as List<Map<String,Object?>>;
        final stockValue = products.fold<double>(0, (v,r) => v + ((r['quantity'] as num?)?.toDouble() ?? 0) * ((r['price'] as num?)?.toDouble() ?? 0));
        final ranked = [...products]..sort((a,b) => (((b['quantity'] as num?)?.toInt() ?? 0) * ((b['price'] as num?)?.toDouble() ?? 0)).compareTo(((a['quantity'] as num?)?.toInt() ?? 0) * ((a['price'] as num?)?.toDouble() ?? 0)));
        return ListView(padding: const EdgeInsets.all(14), children: [
          _InsightTile(label: hindi ? 'कुल प्रोडक्ट' : 'Products tracked', value: products.length.toString(), icon: Icons.inventory_2_outlined),
          _InsightTile(label: hindi ? 'मौजूदा स्टॉक वैल्यू' : 'Current stock value', value: '₹${stockValue.toStringAsFixed(2)}', icon: Icons.price_check_outlined),
          _InsightTile(label: hindi ? 'स्टॉक मूवमेंट एंट्री' : 'Stock movement entries', value: movements.length.toString(), icon: Icons.swap_vert_circle_outlined),
          Text(hindi ? 'स्टॉक वैल्यू के अनुसार' : 'By current stock value', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          if (ranked.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(hindi ? 'अभी कोई प्रोडक्ट दर्ज नहीं है।' : 'No products recorded yet.')),
          ...ranked.map((r) { final q=(r['quantity'] as num?)?.toInt() ?? 0; final p=(r['price'] as num?)?.toDouble() ?? 0; return Card(child: ListTile(title: Text((r['name']??'').toString()), subtitle: Text('${hindi ? 'मात्रा' : 'Qty'}: $q • ₹${p.toStringAsFixed(2)} / unit'), trailing: Text('₹${(q*p).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800)))); }),
          Padding(padding: const EdgeInsets.all(8), child: Text(hindi ? 'नोट: यह मौजूदा स्टॉक वैल्यू है, बिक्री का आंकड़ा नहीं।' : 'Note: This is current inventory value, not sales performance.', style: const TextStyle(fontSize: 11, color: Colors.grey))),
        ]);
      },
    ),
  );
}

class CustomerBalanceInsightsScreen extends StatelessWidget {
  final bool hindi;
  const CustomerBalanceInsightsScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'ग्राहक बकाया इनसाइट्स' : 'Customer Balance Insights')),
    body: FutureBuilder<List<Map<String,Object?>>>(
      future: BusinessDatabase.instance.getInvoices(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(hindi ? 'डेटा लोड नहीं हुआ।' : 'Could not load customer balances.'));
        final dueByCustomer=<String,double>{}; final countByCustomer=<String,int>{};
        for(final r in snap.data!) { final due=((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0); if(due>0.009){final name=(r['customer']??'').toString().trim();dueByCustomer[name]=(dueByCustomer[name]??0)+due;countByCustomer[name]=(countByCustomer[name]??0)+1;}}
        final ranked=dueByCustomer.entries.toList()..sort((a,b)=>b.value.compareTo(a.value));
        final total=ranked.fold<double>(0,(v,e)=>v+e.value);
        return ListView(padding: const EdgeInsets.all(14), children: [
          _InsightTile(label: hindi ? 'कुल ग्राहक बकाया' : 'Total customer due', value: '₹${total.toStringAsFixed(2)}', icon: Icons.account_balance_wallet_outlined),
          _InsightTile(label: hindi ? 'बकाया वाले ग्राहक' : 'Customers with due', value: ranked.length.toString(), icon: Icons.people_outline),
          if(ranked.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(hindi ? 'कोई इनवॉइस बकाया दर्ज नहीं है।' : 'No outstanding invoice balances found.')),
          ...ranked.map((e)=>Card(child:ListTile(leading:const Icon(Icons.person_outline,color:Color(0xFF2563A6)),title:Text(e.key.isEmpty?(hindi?'नाम नहीं दिया':'Unnamed customer'):e.key),subtitle:Text('${countByCustomer[e.key]??0} ${hindi?'बकाया इनवॉइस':'unpaid invoices'}'),trailing:Text('₹${e.value.toStringAsFixed(2)}',style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFFD97706)))))),
        ]);
      },
    ),
  );
}

class SmartFraudErrorDetectionScreen extends StatelessWidget {
  final bool hindi;
  const SmartFraudErrorDetectionScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'स्मार्ट एरर डिटेक्शन' : 'Smart Fraud & Error Detection')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getInvoices(), BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getProducts()]),
      builder: (context, snap) {
        if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'डेटा लोड नहीं हुआ।':'Could not inspect records.'));
        final invoices=snap.data![0] as List<Map<String,Object?>>; final tx=snap.data![1] as List<Map<String,Object?>>; final products=snap.data![2] as List<Map<String,Object?>>;
        final issues=<String>[];
        final seen=<String>{}; var duplicate=0; var invalidInvoice=0; var invalidPayment=0; var negativeStock=0;
        for(final r in invoices){final no=(r['invoice_no']??'').toString().trim();if(no.isNotEmpty&&!seen.add(no))duplicate++;final amount=(r['amount'] as num?)?.toDouble()??0;final paid=(r['paid'] as num?)?.toDouble()??0;if(amount<0||paid<0||paid>amount+0.01)invalidInvoice++;}
        for(final r in tx){if(((r['amount'] as num?)?.toDouble()??0)<0)invalidPayment++;}
        for(final r in products){if(((r['quantity'] as num?)?.toInt()??0)<0)negativeStock++;}
        void add(String label,int count,String detail){if(count>0)issues.add('$label: $count — $detail');}
        add(hindi?'दोहराए गए इनवॉइस नंबर':'Duplicate invoice numbers',duplicate,hindi?'एक ही नंबर एक से अधिक बार मिला':'Same invoice number appears more than once');
        add(hindi?'इनवॉइस राशि की गड़बड़ी':'Invoice amount inconsistencies',invalidInvoice,hindi?'राशि/भुगतान सीमा जांचें':'Check negative or overpaid invoice values');
        add(hindi?'नेगेटिव पेमेंट एंट्री':'Negative payment entries',invalidPayment,hindi?'पेमेंट रिकॉर्ड जांचें':'Review transaction amounts');
        add(hindi?'नेगेटिव स्टॉक':'Negative stock quantities',negativeStock,hindi?'प्रोडक्ट स्टॉक जांचें':'Review product quantities');
        return ListView(padding:const EdgeInsets.all(14),children:[
          _InsightTile(label:hindi?'जांचे गए रिकॉर्ड':'Records checked',value:(invoices.length+tx.length+products.length).toString(),icon:Icons.fact_check_outlined),
          _InsightTile(label:hindi?'जांच में मिले संकेत':'Potential issues found',value:issues.length.toString(),icon:issues.isEmpty?Icons.verified_outlined:Icons.warning_amber_rounded),
          if(issues.isEmpty) Card(child:ListTile(leading:const Icon(Icons.check_circle,color:Color(0xFF16865A)),title:Text(hindi?'कोई तय नियम वाली गड़बड़ी नहीं मिली।':'No rule-based inconsistencies found.'),subtitle:Text(hindi?'यह धोखाधड़ी न होने की गारंटी नहीं है।':'This does not guarantee that fraud is absent.'))),
          ...issues.map((e)=>Card(child:ListTile(leading:const Icon(Icons.warning_amber_rounded,color:Color(0xFFD97706)),title:Text(e),subtitle:Text(hindi?'रिकॉर्ड को मैन्युअली सत्यापित करें।':'Please verify the affected records manually.')))),
          Padding(padding:const EdgeInsets.all(8),child:Text(hindi?'यह स्क्रीन केवल स्पष्ट डेटा असंगतियां खोजती है; किसी व्यक्ति पर धोखाधड़ी का आरोप नहीं लगाती।':'This screen flags data inconsistencies only; it does not determine or accuse anyone of fraud.',style:const TextStyle(fontSize:11,color:Colors.grey))),
        ]);
      },
    ),
  );
}



DateTime? _aiParseDate(Object? value) => DateTime.tryParse((value ?? '').toString());
double _aiNum(Object? value) => value is num ? value.toDouble() : double.tryParse((value ?? '').toString()) ?? 0;
String _aiMoney(double value) => '₹' + value.toStringAsFixed(0);

class _AiInsightCard extends StatelessWidget {
  final String title, detail;
  final IconData icon;
  final Color color;
  const _AiInsightCard({required this.title, required this.detail, required this.icon, this.color = const Color(0xFF2563A6)});
  @override
  Widget build(BuildContext context) => Card(child: ListTile(
    leading: CircleAvatar(backgroundColor: color.withOpacity(.10), child: Icon(icon, color: color)),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text(detail)),
    isThreeLine: true,
  ));
}

class AiSalesForecastScreen extends StatelessWidget {
  final bool hindi;
  const AiSalesForecastScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(hindi ? 'AI बिक्री अनुमान' : 'AI Sales Forecast')),
    body: FutureBuilder<List<Map<String,Object?>>>(future: BusinessDatabase.instance.getInvoices(), builder: (context,snap) {
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'बिक्री डेटा लोड नहीं हुआ।':'Could not load invoice data.'));
      final now=DateTime.now(); final start=now.subtract(const Duration(days:30));
      final recent=snap.data!.where((r){final d=_aiParseDate(r['created_at']);return d!=null&&!d.isBefore(start)&&!d.isAfter(now);}).toList();
      final total=recent.fold<double>(0,(s,r)=>s+_aiNum(r['amount']));
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'पिछले 30 दिन की बिलिंग':'Billing in last 30 days',value:_aiMoney(total),icon:Icons.receipt_long_outlined),
        _InsightTile(label:hindi?'अगले 7 दिन का रन-रेट अनुमान':'Next 7-day run-rate estimate',value:_aiMoney(total/30*7),icon:Icons.trending_up),
        _AiInsightCard(title:hindi?'अनुमान कैसे निकला':'How it is calculated',detail:hindi?'पिछले 30 दिनों की इनवॉइस राशि ÷ 30 × 7। यह साधारण रन-रेट अनुमान है, पक्का वादा नहीं।':'Last 30 days invoice total ÷ 30 × 7. This is a simple run-rate estimate, not a guarantee.',icon:Icons.calculate_outlined),
        if(recent.isEmpty)_AiInsightCard(title:hindi?'अभी पर्याप्त डेटा नहीं':'Not enough data yet',detail:hindi?'उपयोगी अनुमान के लिए पिछले 30 दिनों में इनवॉइस रिकॉर्ड करें।':'Record invoices over the last 30 days to produce an estimate.',icon:Icons.info_outline,color:Colors.orange),
      ]);
    }),
  );
}

class AiCustomerWinbackScreen extends StatelessWidget {
  final bool hindi;
  const AiCustomerWinbackScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI ग्राहक वापसी संकेत':'AI Customer Win-back Signals')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'ग्राहक डेटा लोड नहीं हुआ।':'Could not load customer data.'));
      final grouped=<String,List<DateTime>>{};
      for(final r in snap.data!){final name=(r['customer']??'').toString().trim();final date=_aiParseDate(r['created_at']);if(name.isNotEmpty&&date!=null)(grouped[name]??=<DateTime>[]).add(date);}
      final cutoff=DateTime.now().subtract(const Duration(days:30));
      final inactive=grouped.entries.where((e)=>e.value.length>=2&&e.value.reduce((a,b)=>a.isAfter(b)?a:b).isBefore(cutoff)).toList();
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'फिर संपर्क करने योग्य ग्राहक':'Customers to consider contacting',value:inactive.length.toString(),icon:Icons.person_search_outlined),
        _AiInsightCard(title:hindi?'पहचान का नियम':'Signal rule',detail:hindi?'कम-से-कम 2 इनवॉइस और आखिरी इनवॉइस 30 दिन से पुराना। यह केवल फॉलो-अप संकेत है।':'At least 2 invoices and latest invoice older than 30 days. This is a follow-up signal only.',icon:Icons.rule_outlined),
        if(inactive.isEmpty)_AiInsightCard(title:hindi?'कोई ग्राहक सूची में नहीं':'No customers matched',detail:hindi?'दर्ज डेटा में अभी कोई ग्राहक इस नियम से मेल नहीं खाता।':'No saved customer currently matches this rule.',icon:Icons.check_circle_outline,color:Colors.green),
        ...inactive.map((e){final last=e.value.reduce((a,b)=>a.isAfter(b)?a:b);final days=DateTime.now().difference(last).inDays;return _AiInsightCard(title:e.key,detail:e.value.length.toString()+(hindi?' इनवॉइस • आखिरी बिल ':' invoices • last invoice ')+days.toString()+(hindi?' दिन पहले':' days ago'),icon:Icons.person_outline);}),
      ]);
    }),
  );
}

class AiExpenseSpikeScreen extends StatelessWidget {
  final bool hindi;
  const AiExpenseSpikeScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI खर्च असामान्यता संकेत':'AI Expense Spike Signals')),
    body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getExpenses(),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'खर्च डेटा लोड नहीं हुआ।':'Could not load expense data.'));
      final rows=snap.data!;final groups=<String,List<double>>{};
      for(final r in rows){final c=(r['category']??'').toString().trim();(groups[c]??=<double>[]).add(_aiNum(r['amount']));}
      final flagged=<String>[];
      for(final r in rows){final c=(r['category']??'').toString().trim();final values=groups[c]??[];final amount=_aiNum(r['amount']);final others=values.where((v)=>v!=amount).toList();if(others.length<3)continue;final avg=others.fold<double>(0,(s,v)=>s+v)/others.length;if(avg>0&&amount>avg*2)flagged.add((r['title']??(hindi?'खर्च':'Expense')).toString()+' • '+c+' • '+_aiMoney(amount));}
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'जाँचे गए खर्च रिकॉर्ड':'Expense records checked',value:rows.length.toString(),icon:Icons.fact_check_outlined),
        _InsightTile(label:hindi?'ज्यादा राशि वाले संकेत':'High-amount signals',value:flagged.length.toString(),icon:Icons.warning_amber_rounded),
        _AiInsightCard(title:hindi?'जाँच का नियम':'Detection rule',detail:hindi?'एक कैटेगरी के कम-से-कम 3 दूसरे रिकॉर्ड के औसत से 2 गुना अधिक खर्च दिखाया जाता है।':'Flags an expense over 2× the average of at least 3 other records in its category.',icon:Icons.info_outline),
        if(flagged.isEmpty)_AiInsightCard(title:hindi?'कोई संकेत नहीं मिला':'No spikes detected',detail:hindi?'इस नियम से कोई खर्च नहीं मिला। हर खर्च फिर भी मैन्युअली जाँचें।':'No expense matched this rule. Still review records manually.',icon:Icons.check_circle_outline,color:Colors.green),
        ...flagged.map((e)=>_AiInsightCard(title:e,detail:hindi?'रसीद और खर्च रिकॉर्ड मैन्युअली जाँचें।':'Review the receipt and expense record manually.',icon:Icons.warning_amber_rounded,color:Colors.orange)),
      ]);
    }),
  );
}

class AiStockReorderScreen extends StatelessWidget {
  final bool hindi;
  const AiStockReorderScreen({super.key, required this.hindi});
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hindi?'AI स्टॉक रीऑर्डर सलाह':'AI Stock Reorder Advisor')),
    body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getStockMovements()]),builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError||!snap.hasData)return Center(child:Text(hindi?'स्टॉक डेटा लोड नहीं हुआ।':'Could not load stock data.'));
      final products=snap.data![0] as List<Map<String,Object?>>;final moves=snap.data![1] as List<Map<String,Object?>>;final cutoff=DateTime.now().subtract(const Duration(days:30));
      final outflow=<String,int>{};
      for(final r in moves){final d=_aiParseDate(r['created_at']);final q=(r['change_qty'] as num?)?.toInt()??0;final name=(r['product_name']??'').toString();if(d!=null&&!d.isBefore(cutoff)&&q<0)outflow[name]=(outflow[name]??0)+q.abs();}
      final suggestions=<Map<String,Object?>>[];
      for(final p in products){final name=(p['name']??'').toString();final qty=(p['quantity'] as num?)?.toInt()??0;final used=outflow[name]??0;if(used<=0)continue;final days=qty/(used/30);if(days<=7)suggestions.add({'name':name,'qty':qty,'days':days});}
      suggestions.sort((a,b)=>(a['days'] as double).compareTo(b['days'] as double));
      return ListView(padding:const EdgeInsets.all(14),children:[
        _InsightTile(label:hindi?'रीऑर्डर जाँच के संकेत':'Reorder review signals',value:suggestions.length.toString(),icon:Icons.inventory_2_outlined),
        _AiInsightCard(title:hindi?'गणना का आधार':'Calculation basis',detail:hindi?'पिछले 30 दिनों के दर्ज नेगेटिव स्टॉक मूवमेंट से दैनिक निकासी निकाली गई है। 7 दिन से कम अनुमानित कवरेज पर समीक्षा संकेत दिखता है।':'Uses recorded negative stock movements over 30 days. Products with estimated coverage under 7 days are flagged for review.',icon:Icons.calculate_outlined),
        if(suggestions.isEmpty)_AiInsightCard(title:hindi?'अभी रीऑर्डर संकेत नहीं':'No reorder signals yet',detail:hindi?'पर्याप्त स्टॉक मूवमेंट डेटा नहीं है या कोई उत्पाद 7 दिन से कम कवरेज पर नहीं है।':'Not enough stock movement data, or no product is below 7 days coverage.',icon:Icons.check_circle_outline,color:Colors.green),
        ...suggestions.map((e)=>_AiInsightCard(title:e['name'].toString(),detail:(hindi?'मौजूदा स्टॉक: ':'Current stock: ')+e['qty'].toString()+(hindi?' • कवरेज: ':' • coverage: ')+(e['days'] as double).toStringAsFixed(1)+(hindi?' दिन':' days'),icon:Icons.shopping_cart_outlined,color:Colors.orange)),
      ]);
    }),
  );
}



class AccountingJournalScreen extends StatefulWidget {
 final bool hindi;const AccountingJournalScreen({super.key,required this.hindi});
 @override State<AccountingJournalScreen> createState()=>_AccountingJournalScreenState();
}
class _AccountingJournalScreenState extends State<AccountingJournalScreen> {
 final memo=TextEditingController();final amount=TextEditingController();final reference=TextEditingController();
 String debit='1000',credit='4000';bool saving=false;
 final names=<String,String>{'1000':'Cash','1010':'Bank','1100':'Accounts Receivable','1200':'Inventory','2000':'Accounts Payable','2100':'Tax Payable','3000':'Owner Capital','3100':'Owner Drawings','4000':'Sales Revenue','4100':'Other Income','5000':'Purchases / Cost of Goods','5100':'Rent Expense','5200':'Salary Expense','5300':'Other Expense'};
 @override void initState(){super.initState();BusinessDatabase.instance.ensureAccountingAccounts();}
 @override void dispose(){memo.dispose();amount.dispose();reference.dispose();super.dispose();}
 String label(String code)=>widget.hindi?({'1000':'नकद','1010':'बैंक','1100':'ग्राहक से लेना','1200':'स्टॉक','2000':'सप्लायर को देना','2100':'टैक्स देय','3000':'मालिक की पूँजी','3100':'मालिक की निकासी','4000':'बिक्री आय','4100':'अन्य आय','5000':'खरीद / लागत','5100':'किराया खर्च','5200':'वेतन खर्च','5300':'अन्य खर्च'}[code]??names[code]!):names[code]!;
 Future<void> save() async {final v=double.tryParse(amount.text.trim());if(memo.text.trim().isEmpty||v==null||v<=0||debit==credit){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'विवरण, सही राशि और अलग Debit/Credit खाते भरें।':'Enter a description, valid amount and different debit/credit accounts.')));return;}setState(()=>saving=true);try{await BusinessDatabase.instance.addJournalEntry(memo:memo.text,debitCode:debit,creditCode:credit,amount:v,reference:reference.text);memo.clear();amount.clear();reference.clear();if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'दोनों पक्षों की एंट्री सेव हुई।':'Balanced journal entry saved.')));setState(()=>saving=false);}}catch(e){if(mounted)setState(()=>saving=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.hindi?'डबल-एंट्री अकाउंटिंग':'Double-Entry Accounting')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getJournalEntries(),BusinessDatabase.instance.getTrialBalance()]),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return Center(child:Text(widget.hindi?'लेजर लोड नहीं हुआ':'Could not load ledger'));
 final entries=s.data![0] as List<Map<String,Object?>>;final balances=s.data![1] as List<Map<String,Object?>>;final debitTotal=balances.fold<double>(0,(v,r)=>v+((r['debit_total'] as num?)?.toDouble()??0));final creditTotal=balances.fold<double>(0,(v,r)=>v+((r['credit_total'] as num?)?.toDouble()??0));
 Widget accountPicker(String title,String value,ValueChanged<String?> changed)=>DropdownButtonFormField<String>(value:value,decoration:InputDecoration(labelText:title,border:const OutlineInputBorder()),items:names.keys.map((k)=>DropdownMenuItem(value:k,child:Text(label(k),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>changed(v)));
 return ListView(padding:const EdgeInsets.all(14),children:[
 _AiInsightCard(title:widget.hindi?'हर एंट्री संतुलित':'Every entry stays balanced',detail:widget.hindi?'हर रिकॉर्ड में Debit और Credit बराबर राशि से सेव होते हैं।':'Each journal entry saves equal debit and credit amounts.',icon:Icons.balance_outlined),
 Card(child:ListTile(title:Text(widget.hindi?'कुल Debit':'Total debit'),trailing:Text('₹'+debitTotal.toStringAsFixed(2)))),Card(child:ListTile(title:Text(widget.hindi?'कुल Credit':'Total credit'),trailing:Text('₹'+creditTotal.toStringAsFixed(2)))),
 Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text(widget.hindi?'नई जर्नल एंट्री':'New journal entry',style:Theme.of(context).textTheme.titleLarge),
 const SizedBox(height:10),TextField(controller:memo,decoration:InputDecoration(labelText:widget.hindi?'विवरण':'Description',border:const OutlineInputBorder())),
 const SizedBox(height:10),TextField(controller:reference,decoration:InputDecoration(labelText:widget.hindi?'रेफरेंस (वैकल्पिक)':'Reference (optional)',border:const OutlineInputBorder())),
 const SizedBox(height:10),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:widget.hindi?'राशि ₹':'Amount ₹',border:const OutlineInputBorder())),
 const SizedBox(height:10),accountPicker(widget.hindi?'Debit खाता':'Debit account',debit,(v){if(v!=null)debit=v;}),
 const SizedBox(height:10),accountPicker(widget.hindi?'Credit खाता':'Credit account',credit,(v){if(v!=null)credit=v;}),
 const SizedBox(height:12),FilledButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save),label:Text(widget.hindi?'एंट्री सेव करें':'Save entry')),
 ]))),
 Text(widget.hindi?'जर्नल हिस्ट्री':'Journal history',style:Theme.of(context).textTheme.titleLarge),
 ...entries.map((e)=>Card(child:ListTile(title:Text((e['memo']??'').toString()),subtitle:Text((e['entry_date']??'').toString().split('T').first+' • '+(e['id']??'').toString()),trailing:Text('₹'+((e['debit_total'] as num?)?.toDouble()??0).toStringAsFixed(2))))),
 Text(widget.hindi?'ट्रायल बैलेंस':'Trial balance',style:Theme.of(context).textTheme.titleLarge),
 ...balances.map((a){final d=(a['debit_total'] as num?)?.toDouble()??0;final cr=(a['credit_total'] as num?)?.toDouble()??0;return Card(child:ListTile(title:Text(label((a['code']??'').toString())),subtitle:Text((a['type']??'').toString()),trailing:Text('Dr ₹'+d.toStringAsFixed(0)+'\nCr ₹'+cr.toStringAsFixed(0),textAlign:TextAlign.end)));}),
 ]);
 }));
}

class MerchantCatalogScreen extends StatelessWidget {
 final bool hindi; const MerchantCatalogScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'डिजिटल प्रोडक्ट कैटलॉग':'Digital Product Catalog')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getBusinessProfile(),BusinessDatabase.instance.getProducts()]),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
 if(s.hasError||!s.hasData)return Center(child:Text(hindi?'कैटलॉग लोड नहीं हुआ।':'Could not load catalog.'));
 final p=s.data![0] as Map<String,Object?>?;final products=s.data![1] as List<Map<String,Object?>>;final name=(p?['name']??'My Business').toString();final phone=(p?['phone']??'').toString();
 final lines=<String>[name,hindi?'उत्पाद सूची':'Product Catalog',''];for(final x in products){lines.add((x['name']??'').toString()+' — ₹'+_aiNum(x['price']).toStringAsFixed(2));}if(phone.isNotEmpty)lines.add((hindi?'संपर्क: ':'Contact: ')+phone);
 return ListView(padding:const EdgeInsets.all(14),children:[_AiInsightCard(title:name,detail:hindi?'सेव किए गए उत्पादों से शेयर करने योग्य टेक्स्ट कैटलॉग।':'Shareable text catalog from saved products.',icon:Icons.storefront_outlined),_InsightTile(label:hindi?'कैटलॉग में उत्पाद':'Products in catalog',value:products.length.toString(),icon:Icons.inventory_2_outlined),...products.map((x)=>Card(child:ListTile(title:Text((x['name']??'').toString()),trailing:Text('₹'+_aiNum(x['price']).toStringAsFixed(2))))),FilledButton.icon(onPressed:products.isEmpty?null:()async{await Clipboard.setData(ClipboardData(text:lines.join('\n')));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(hindi?'कैटलॉग कॉपी हो गया। WhatsApp में पेस्ट करें।':'Catalog copied. Paste it into WhatsApp.')));},icon:const Icon(Icons.copy),label:Text(hindi?'कैटलॉग कॉपी करें':'Copy catalog text'))]);
 }));
}

class CustomerLoyaltyScreen extends StatelessWidget {
 final bool hindi;const CustomerLoyaltyScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'ग्राहक लॉयल्टी इनसाइट्स':'Customer Loyalty Insights')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return Center(child:Text('Could not load customer records.'));
 final g=<String,List<Map<String,Object?>>>{};for(final r in s.data!){final n=(r['customer']??'').toString().trim();if(n.isNotEmpty)(g[n]??=<Map<String,Object?>>[]).add(r);}
 final ranked=g.entries.toList()..sort((a,b)=>b.value.fold<double>(0,(v,r)=>v+_aiNum(r['amount'])).compareTo(a.value.fold<double>(0,(v,r)=>v+_aiNum(r['amount']))));
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'पहचाने गए ग्राहक':'Customers identified',value:ranked.length.toString(),icon:Icons.loyalty_outlined),_AiInsightCard(title:hindi?'लॉयल्टी का आधार':'How loyalty is measured',detail:hindi?'इनवॉइस की संख्या और कुल बिलिंग से क्रम। यह रिवॉर्ड पॉइंट बैलेंस नहीं है।':'Ranks customers by invoice count and total billed. This is not a reward-points balance.',icon:Icons.info_outline),...ranked.map((e){final total=e.value.fold<double>(0,(v,r)=>v+_aiNum(r['amount']));return _AiInsightCard(title:e.key,detail:e.value.length.toString()+(hindi?' इनवॉइस • कुल बिल ':' invoices • total billed ')+_aiMoney(total),icon:Icons.workspace_premium_outlined,color:e.value.length>=5?const Color(0xFF16865A):const Color(0xFF2563A6));})]);
 }));
}

class CustomerSegmentsScreen extends StatelessWidget {
 final bool hindi;const CustomerSegmentsScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'ग्राहक सेगमेंट':'Customer Segments')),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getInvoices(),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return const Center(child:Text('Could not load data.'));
 final data=<String,Map<String,Object?>>{};for(final r in s.data!){final n=(r['customer']??'').toString().trim();if(n.isEmpty)continue;final x=data.putIfAbsent(n,()=>{'count':0,'total':0.0,'last':DateTime(2000)});x['count']=(x['count'] as int)+1;x['total']=(x['total'] as double)+_aiNum(r['amount']);final d=_aiParseDate(r['created_at']);if(d!=null&&d.isAfter(x['last'] as DateTime))x['last']=d;}
 final vip=<String>[],regular=<String>[],other=<String>[];for(final e in data.entries){final count=e.value['count'] as int;final total=e.value['total'] as double;final days=DateTime.now().difference(e.value['last'] as DateTime).inDays;if(count>=5||total>=10000)vip.add(e.key);else if(days<=30&&count>=2)regular.add(e.key);else other.add(e.key);}
 Widget group(String title,List<String> names)=>Card(child:ExpansionTile(title:Text(title),trailing:Text(names.length.toString()),children:names.isEmpty?[const ListTile(title:Text('No customers'))]:names.map((n)=>ListTile(title:Text(n))).toList()));
 return ListView(padding:const EdgeInsets.all(14),children:[_AiInsightCard(title:hindi?'सेगमेंट नियम':'Segment rules',detail:hindi?'VIP: 5+ इनवॉइस या ₹10,000+ बिलिंग। नियमित: 30 दिनों में सक्रिय और 2+ इनवॉइस। बाकी नए/निष्क्रिय।':'VIP: 5+ invoices or ₹10,000+ billed. Regular: active within 30 days and 2+ invoices. Others are new/inactive.',icon:Icons.info_outline),group(hindi?'प्रीमियम ग्राहक':'VIP customers',vip),group(hindi?'नियमित ग्राहक':'Regular customers',regular),group(hindi?'नए / निष्क्रिय ग्राहक':'New / inactive customers',other)]);
 }));
}

class GstReadinessScreen extends StatelessWidget {
 final bool hindi;const GstReadinessScreen({super.key,required this.hindi});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(hindi?'GST रिकॉर्ड तैयारी चेक':'GST Record Readiness Check')),body:FutureBuilder<List<dynamic>>(future:Future.wait([BusinessDatabase.instance.getBusinessProfile(),BusinessDatabase.instance.getInvoices()]),builder:(context,s){
 if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError||!s.hasData)return const Center(child:Text('Could not load records.'));
 final p=s.data![0] as Map<String,Object?>?;final inv=s.data![1] as List<Map<String,Object?>>;final checks=<String,bool>{'Business name':(p?['name']??'').toString().trim().isNotEmpty,'Business address':(p?['address']??'').toString().trim().isNotEmpty,'Contact number':(p?['phone']??'').toString().trim().isNotEmpty,'Email':(p?['email']??'').toString().trim().isNotEmpty,'GSTIN entered':(p?['gstin']??'').toString().trim().isNotEmpty,'Invoice records available':inv.isNotEmpty};final done=checks.values.where((v)=>v).length;
 return ListView(padding:const EdgeInsets.all(14),children:[_InsightTile(label:hindi?'पूरे चेक':'Checks completed',value:done.toString()+'/'+checks.length.toString(),icon:Icons.fact_check_outlined),_AiInsightCard(title:hindi?'यह कानूनी GST सलाह नहीं है':'Not GST or legal advice',detail:hindi?'यह केवल सेव प्रोफाइल और इनवॉइस रिकॉर्ड की पूर्णता जाँचता है। GST पंजीकरण या रिटर्न की सही स्थिति तय नहीं करता।':'Checks only saved profile and invoice completeness. It does not determine GST registration requirements or filing correctness.',icon:Icons.info_outline,color:Colors.orange),...checks.entries.map((e)=>Card(child:ListTile(leading:Icon(e.value?Icons.check_circle:Icons.radio_button_unchecked,color:e.value?Colors.green:Colors.orange),title:Text(e.key),trailing:Text(e.value?'Present':'Add'))))]);
 }));
}



class BusinessInsightsScreen extends StatelessWidget {
  final bool hindi; final String kind;
  const BusinessInsightsScreen({super.key,required this.hindi,required this.kind});
  @override Widget build(BuildContext context) {
    final hi=hindi;
    final titles={'returns':hi?'सेल्स रिटर्न एनालिसिस':'Sales Return Analysis','supplier':hi?'सप्लायर परफॉर्मेंस':'Supplier Performance Insights','planning':hi?'परचेज प्लानिंग असिस्टेंट':'Purchase Planning Assistant','performance':hi?'बिजनेस परफॉर्मेंस डैशबोर्ड':'Business Performance Dashboard','followup':hi?'कस्टमर ड्यू फॉलोअप':'Customer Due Follow-up','cashday':hi?'डेली कैश समरी':'Daily Cash Summary','stockhealth':hi?'स्टॉक हेल्थ डैशबोर्ड':'Stock Health Dashboard','collection':hi?'इनवॉइस कलेक्शन इनसाइट्स':'Invoice Collection Insights'};
    return Scaffold(appBar:AppBar(title:Text(titles[kind]??'Business Insights')),body:FutureBuilder<List<dynamic>>(
      future:Future.wait([BusinessDatabase.instance.getPurchases(),BusinessDatabase.instance.getInvoices(),BusinessDatabase.instance.getExpenses(),BusinessDatabase.instance.getProducts(),BusinessDatabase.instance.getBusinessRecords('return'),BusinessDatabase.instance.getAllSupplierPayments(),BusinessDatabase.instance.getTransactions()]),
      builder:(context,snap){
        if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(snap.hasError)return Center(child:Text(hi?'डेटा लोड नहीं हुआ':'Could not load data'));
        final purchases=(snap.data![0] as List).cast<Map<String,Object?>>();
        final invoices=(snap.data![1] as List).cast<Map<String,Object?>>();
        final expenses=(snap.data![2] as List).cast<Map<String,Object?>>();
        final products=(snap.data![3] as List).cast<Map<String,Object?>>();
        final returns=(snap.data![4] as List).cast<Map<String,Object?>>();
        final supplierPays=(snap.data![5] as List).cast<Map<String,Object?>>();
        final transactions=(snap.data![6] as List).cast<Map<String,Object?>>();
        double total(List<Map<String,Object?>> rows,String key)=>rows.fold(0.0,(v,r)=>v+((r[key] as num?)?.toDouble()??0));
        Widget metric(String label,String value,{String? note})=>Card(child:ListTile(title:Text(label),subtitle:note==null?null:Text(note),trailing:Text(value,style:const TextStyle(fontWeight:FontWeight.w800,color:Color(0xFF1769C2)))));
        final sales=total(invoices,'amount'),buy=total(purchases,'amount'),expense=total(expenses,'amount');
        final due=invoices.fold(0.0,(v,r)=>v+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)));
        final low=products.where((p)=>((p['quantity'] as num?)?.toInt()??0)<=5).toList();
        final zero=products.where((p)=>((p['quantity'] as num?)?.toInt()??0)<=0).length;
        final stockValue=products.fold(0.0,(v,p)=>v+(((p['quantity'] as num?)?.toDouble()??0)*((p['price'] as num?)?.toDouble()??0)));
        final bought=<String,double>{},paid=<String,double>{};
        for(final p in purchases){final n=(p['supplier']??'').toString().trim();if(n.isNotEmpty)bought[n]=(bought[n]??0)+((p['amount'] as num?)?.toDouble()??0);}
        for(final p in supplierPays){final n=(p['supplier']??'').toString().trim();if(n.isNotEmpty)paid[n]=(paid[n]??0)+((p['amount'] as num?)?.toDouble()??0);}
        final widgets=<Widget>[];
        if(kind=='returns'){
          widgets.add(metric(hi?'कुल रिटर्न रिकॉर्ड':'Return records',returns.length.toString()));
          final statuses=<String,int>{};for(final r in returns){final st=(r['status']??'Unknown').toString();statuses[st]=(statuses[st]??0)+1;}
          for(final e in statuses.entries)widgets.add(metric(e.key,e.value.toString()));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'रिटर्न राशि अलग अकाउंटिंग फील्ड में सेव नहीं होती; यहाँ रिकॉर्ड और स्टेटस की गिनती है।':'Return value is not stored in a dedicated accounting field; this view counts records and statuses only.')));
        } else if(kind=='supplier'){
          final names={...bought.keys,...paid.keys}.toList()..sort();
          widgets.add(metric(hi?'सप्लायर रिकॉर्ड':'Suppliers with activity',names.length.toString()));
          for(final n in names){
            final b=bought[n]??0,p=paid[n]??0;
            final paidLabel=hi?'भुगतान':'Paid';
            final balanceLabel=hi?'अनुमानित बाकी':'Estimated balance';
            widgets.add(metric(n,'₹${b.toStringAsFixed(0)}',
              note:'$paidLabel: ₹${p.toStringAsFixed(0)} • $balanceLabel: ₹${(b-p).toStringAsFixed(0)}'));
          }
          if(names.isEmpty)widgets.add(metric(hi?'अभी खरीद डेटा नहीं':'No purchase data','—'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'खरीद और सप्लायर भुगतान पर आधारित; गुणवत्ता/डिलीवरी स्कोर शामिल नहीं।':'Based on purchases and supplier payments; quality and delivery scores are not included.')));
        } else if(kind=='planning'){
          widgets.add(metric(hi?'कम स्टॉक प्रोडक्ट (5 या कम)':'Low-stock products (≤5)',low.length.toString()));
          for(final p in low){final q=(p['quantity'] as num?)?.toInt()??0;widgets.add(metric((p['name']??'').toString(),hi?'मौजूदा स्टॉक: $q':'Current stock: $q',note:hi?'खरीद की जरूरत जाँचें':'Review replenishment need'));}
          if(low.isEmpty)widgets.add(metric(hi?'कम स्टॉक अलर्ट नहीं':'No low-stock items','✓'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'सुझाव मौजूदा स्टॉक पर आधारित है; बिक्री की गति और सप्लायर लीड टाइम शामिल नहीं।':'Uses current stock only; sales velocity and supplier lead times are not included.')));
        } else if(kind=='performance'){
          widgets.add(metric(hi?'कुल इनवॉइस बिक्री':'Invoice sales','₹\${sales.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कुल खरीद':'Purchases','₹\${buy.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कुल खर्च':'Expenses','₹\${expense.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'इनवॉइस बकाया':'Invoice due','₹\${due.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कम स्टॉक प्रोडक्ट':'Low-stock products',low.length.toString()));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'ये सेव रिकॉर्ड के कुल आंकड़े हैं, टैक्स-समायोजित या प्रमाणित नेट प्रॉफिट नहीं।':'Totals from saved records, not tax-adjusted or certified net profit.')));
        } else if(kind=='followup'){
          final byCustomer=<String,double>{};final count=<String,int>{};
          for(final inv in invoices){final amount=(inv['amount'] as num?)?.toDouble()??0,paidAmt=(inv['paid'] as num?)?.toDouble()??0;final date=DateTime.tryParse((inv['created_at']??'').toString());if(amount<=paidAmt||date==null||DateTime.now().difference(date).inDays<7)continue;final name=(inv['customer']??'').toString().trim();if(name.isEmpty)continue;byCustomer[name]=(byCustomer[name]??0)+(amount-paidAmt);count[name]=(count[name]??0)+1;}
          widgets.add(metric(hi?'फॉलोअप योग्य ग्राहक':'Customers for follow-up',byCustomer.length.toString()));
          final invoiceLabel=hi?'बकाया इनवॉइस (7+ दिन)':'outstanding invoice(s), 7+ days';
          for(final e in byCustomer.entries.toList()..sort((a,b)=>b.value.compareTo(a.value))){
            widgets.add(metric(e.key,'₹${e.value.toStringAsFixed(0)}',
              note:'${count[e.key]} $invoiceLabel'));
          }
          if(byCustomer.isEmpty)widgets.add(metric(hi?'अभी कोई 7+ दिन पुराना बकाया नहीं':'No 7+ day outstanding invoices','✓'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'इनवॉइस बनने की तारीख से 7 दिन गिने गए हैं; यह केवल फॉलोअप सूची है।':'Age is calculated from invoice creation date; this is a follow-up list only.')));
        } else if(kind=='cashday'){
          final now=DateTime.now();bool today(Object? raw){final d=DateTime.tryParse(raw?.toString()??'');return d!=null&&d.year==now.year&&d.month==now.month&&d.day==now.day;}
          final dayTx=transactions.where((r)=>today(r['created_at'])).toList();
          final dayBuy=purchases.where((r)=>today(r['created_at'])).toList(),dayExp=expenses.where((r)=>today(r['created_at'])).toList();
          double kindSum(String k)=>dayTx.where((r)=>(r['kind']??'').toString()==k).fold(0.0,(v,r)=>v+((r['amount'] as num?)?.toDouble()??0));
          final sale=kindSum('sale'),received=kindSum('payment_in'),paidOut=kindSum('payment_out'),purchaseToday=total(dayBuy,'amount'),expenseToday=total(dayExp,'amount');
          widgets.add(metric(hi?'आज की दर्ज बिक्री':'Sales recorded today','₹\${sale.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज प्राप्त पेमेंट':'Payments received today','₹\${received.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज किए पेमेंट':'Payments made today','₹\${paidOut.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज की खरीद':'Purchases today','₹\${purchaseToday.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'आज के खर्च':'Expenses today','₹\${expenseToday.toStringAsFixed(0)}'));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'यह रिकॉर्ड-आधारित सारांश है, बैंक बैलेंस या मिलान किया हुआ कैश बुक नहीं।':'Record-based summary, not a bank balance or reconciled cash book.')));
        } else if(kind=='stockhealth'){
          widgets.add(metric(hi?'कुल प्रोडक्ट':'Total products',products.length.toString()));
          widgets.add(metric(hi?'शून्य स्टॉक':'Out of stock',zero.toString()));
          widgets.add(metric(hi?'कम स्टॉक':'Low stock (≤5)',low.length.toString()));
          widgets.add(metric(hi?'स्टॉक की अनुमानित कीमत':'Estimated stock value','₹\${stockValue.toStringAsFixed(0)}'));
          for(final p in low){final q=(p['quantity'] as num?)?.toInt()??0;widgets.add(metric((p['name']??'').toString(),'$q',note:hi?'मौजूदा मात्रा':'Current quantity'));}
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'स्टॉक वैल्यू मौजूदा मात्रा × सेव बिक्री कीमत से अनुमानित है।':'Stock value is estimated as current quantity × saved product price.')));
        } else if(kind=='collection'){
          final paidTotal=total(invoices,'paid'),balance=invoices.fold(0.0,(v,r)=>v+(((r['amount'] as num?)?.toDouble()??0)-((r['paid'] as num?)?.toDouble()??0)));
          final ratio=sales>0?(paidTotal/sales*100):0;
          widgets.add(metric(hi?'कुल इनवॉइस राशि':'Total invoiced','₹\${sales.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'प्राप्त राशि':'Amount collected','₹\${paidTotal.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'बाकी राशि':'Outstanding','₹\${balance.toStringAsFixed(0)}'));
          widgets.add(metric(hi?'कलेक्शन प्रतिशत':'Collection rate','\${ratio.toStringAsFixed(1)}%'));
          widgets.add(metric(hi?'बकाया इनवॉइस':'Invoices with due',invoices.where((r)=>((r['amount'] as num?)?.toDouble()??0)>((r['paid'] as num?)?.toDouble()??0)).length.toString()));
          widgets.add(Padding(padding:const EdgeInsets.all(12),child:Text(hi?'यह अनुपात सेव इनवॉइस में प्राप्त राशि ÷ कुल इनवॉइस राशि है।':'Calculated as paid amount ÷ total invoice amount from saved invoices.')));
        }
        return ListView(padding:const EdgeInsets.all(12),children:widgets);
      }));
  }
}

class BusinessRecordsScreen extends StatefulWidget {
  final bool hindi; final String type;
  const BusinessRecordsScreen({super.key,required this.hindi,required this.type});
  @override State<BusinessRecordsScreen> createState()=>_BusinessRecordsScreenState();
}
class _BusinessRecordsScreenState extends State<BusinessRecordsScreen> {
  final title=TextEditingController(),detail=TextEditingController(),extra=TextEditingController();
  final searchController=TextEditingController();
  String searchText='';
  String statusFilter='All';
  String dateFilter='All';
  bool saving=false;
  String get kind=>widget.type;
  String get heading=>{'task':widget.hindi?'बिजनेस टास्क मैनेजर':'Business Task Manager','appointment':widget.hindi?'सर्विस और अपॉइंटमेंट':'Service & Appointment Manager','document':widget.hindi?'बिजनेस डॉक्यूमेंट वॉल्ट':'Business Document Vault','warranty':widget.hindi?'वारंटी और आफ्टर-सेल्स':'Warranty & After-Sales','order':widget.hindi?'ऑनलाइन ऑर्डर मैनेजर':'Online Order Manager','delivery':widget.hindi?'डिलीवरी ट्रैकर':'Delivery Tracker','return':widget.hindi?'रिटर्न और रिफंड मैनेजर':'Returns & Refunds Manager','staffrole':widget.hindi?'स्टाफ रोल मैनेजर':'Staff Role Manager','complaint':widget.hindi?'ग्राहक शिकायत मैनेजर':'Customer Complaint Manager','campaign':widget.hindi?'मार्केटिंग कैंपेन ट्रैकर':'Marketing Campaign Tracker','goal':widget.hindi?'बिजनेस लक्ष्य और टारगेट':'Business Goals & Targets','asset':widget.hindi?'बिजनेस एसेट रजिस्टर':'Business Asset Register','contract':widget.hindi?'वेंडर कॉन्ट्रैक्ट ट्रैकर':'Vendor Contract Tracker','recurring':widget.hindi?'रेकरिंग पेमेंट ट्रैकर':'Recurring Payment Tracker','purchaseorder':widget.hindi?'परचेज ऑर्डर मैनेजर':'Purchase Order Manager','supplierquote':widget.hindi?'सप्लायर कोटेशन ट्रैकर':'Supplier Quotation Tracker','lead':widget.hindi?'सेल्स लीड और CRM':'Sales Leads & CRM','stocktransfer':widget.hindi?'स्टॉक ट्रांसफर लॉग':'Stock Transfer Log','feedback':widget.hindi?'ग्राहक फीडबैक और रिव्यू':'Customer Feedback & Reviews','supplierissue':widget.hindi?'सप्लायर इश्यू ट्रैकर':'Supplier Issue Tracker','shift':widget.hindi?'स्टाफ शिफ्ट प्लानर':'Staff Shift Planner','checklist':widget.hindi?'बिजनेस चेकलिस्ट':'Business Checklist'}[kind]??'Business Records';
  String get hint1=>{'task':widget.hindi?'काम का नाम':'Task name','appointment':widget.hindi?'ग्राहक का नाम':'Customer name','document':widget.hindi?'दस्तावेज का नाम':'Document name','warranty':widget.hindi?'प्रोडक्ट का नाम':'Product name','order':widget.hindi?'ऑर्डर नंबर / ग्राहक':'Order number / customer','delivery':widget.hindi?'ऑर्डर नंबर / ग्राहक':'Order number / customer','return':widget.hindi?'ऑर्डर नंबर / ग्राहक':'Order number / customer','staffrole':widget.hindi?'कर्मचारी का नाम':'Staff member name','complaint':widget.hindi?'ग्राहक का नाम / शिकायत नंबर':'Customer name / complaint ID','campaign':widget.hindi?'कैंपेन का नाम':'Campaign name','goal':widget.hindi?'लक्ष्य का नाम':'Goal name','asset':widget.hindi?'एसेट का नाम':'Asset name','contract':widget.hindi?'वेंडर का नाम':'Vendor name','recurring':widget.hindi?'पेमेंट / सर्विस का नाम':'Payment / service name','purchaseorder':widget.hindi?'PO नंबर / सप्लायर':'PO number / supplier','supplierquote':widget.hindi?'सप्लायर / कोटेशन नंबर':'Supplier / quote number','lead':widget.hindi?'संभावित ग्राहक का नाम':'Prospective customer name','stocktransfer':widget.hindi?'प्रोडक्ट / SKU':'Product / SKU','feedback':widget.hindi?'ग्राहक का नाम':'Customer name','supplierissue':widget.hindi?'सप्लायर / इश्यू नंबर':'Supplier / issue ID','shift':widget.hindi?'कर्मचारी का नाम':'Staff member name','checklist':widget.hindi?'चेकलिस्ट आइटम':'Checklist item'}[kind]??'Name';
  String get hint2=>{'task':widget.hindi?'प्राथमिकता: High / Medium / Low':'Priority: High / Medium / Low','appointment':widget.hindi?'सर्विस का नाम':'Service name','document':widget.hindi?'दस्तावेज का प्रकार':'Document type','warranty':widget.hindi?'ग्राहक का नाम':'Customer name','order':widget.hindi?'आइटम और कुल राशि':'Items and total amount','delivery':widget.hindi?'कूरियर / ट्रैकिंग नंबर':'Courier / tracking number','return':widget.hindi?'रिटर्न का कारण':'Return reason','staffrole':widget.hindi?'भूमिका / जिम्मेदारी':'Role / responsibility','complaint':widget.hindi?'शिकायत का विवरण':'Complaint details','campaign':widget.hindi?'चैनल / बजट':'Channel / budget','goal':widget.hindi?'टारगेट राशि / संख्या':'Target amount / quantity','asset':widget.hindi?'सीरियल नंबर / कीमत':'Serial number / value','contract':widget.hindi?'कॉन्ट्रैक्ट का विवरण':'Contract details','recurring':widget.hindi?'राशि / भुगतान अंतराल':'Amount / billing interval','purchaseorder':widget.hindi?'आइटम / मात्रा / अनुमानित लागत':'Items / quantity / estimated cost','supplierquote':widget.hindi?'आइटम / कीमत / शर्तें':'Items / price / terms','lead':widget.hindi?'जरूरत / अनुमानित बजट':'Need / estimated budget','stocktransfer':widget.hindi?'मात्रा / किस लोकेशन से':'Quantity / source location','feedback':widget.hindi?'रेटिंग (1–5) / फीडबैक':'Rating (1–5) / feedback','supplierissue':widget.hindi?'समस्या का विवरण / प्राथमिकता':'Issue details / priority','shift':widget.hindi?'शिफ्ट का समय / जिम्मेदारी':'Shift time / responsibility','checklist':widget.hindi?'विवरण / जिम्मेदार व्यक्ति':'Details / assigned person'}[kind]??'Details';
  String get hint3=>{'task':widget.hindi?'डेडलाइन (YYYY-MM-DD)':'Deadline (YYYY-MM-DD)','appointment':widget.hindi?'बुकिंग तारीख और समय':'Booking date and time','document':widget.hindi?'रेफरेंस / नोट':'Reference / note','warranty':widget.hindi?'वारंटी समाप्ति तारीख':'Warranty expiry date','order':widget.hindi?'ऑर्डर तारीख / नोट':'Order date / note','delivery':widget.hindi?'डिलीवरी तारीख / नोट':'Delivery date / note','return':widget.hindi?'रिफंड राशि / तारीख':'Refund amount / date','staffrole':widget.hindi?'मोबाइल / शिफ्ट / नोट':'Mobile / shift / note','complaint':widget.hindi?'तारीख / फॉलोअप नोट':'Date / follow-up note','campaign':widget.hindi?'शुरू / समाप्ति तारीख':'Start / end date','goal':widget.hindi?'समय सीमा':'Target deadline','asset':widget.hindi?'खरीद तारीख / स्थान':'Purchase date / location','contract':widget.hindi?'समाप्ति तारीख / रिन्यूअल':'Expiry date / renewal','recurring':widget.hindi?'अगली देय तारीख':'Next due date','purchaseorder':widget.hindi?'ऑर्डर तारीख / अपेक्षित डिलीवरी':'Order date / expected delivery','supplierquote':widget.hindi?'कोटेशन तारीख / वैधता':'Quote date / validity','lead':widget.hindi?'फॉलोअप तारीख / संपर्क':'Follow-up date / contact','stocktransfer':widget.hindi?'गंतव्य लोकेशन / ट्रांसफर तारीख':'Destination location / transfer date','feedback':widget.hindi?'तारीख / फॉलोअप नोट':'Date / follow-up note','supplierissue':widget.hindi?'रिपोर्ट तारीख / अगला कदम':'Reported date / next action','shift':widget.hindi?'तारीख / नोट':'Date / note','checklist':widget.hindi?'डेडलाइन / नोट':'Deadline / note'}[kind]??'Notes';
  String get defaultStatus=>{'task':'Pending','appointment':'Booked','document':'Saved','warranty':'Active','order':'New','delivery':'Packed','return':'Requested','staffrole':'Active','complaint':'Open','campaign':'Planned','goal':'In Progress','asset':'Active','contract':'Active','recurring':'Upcoming','purchaseorder':'Draft','supplierquote':'Received','lead':'New','stocktransfer':'Pending','feedback':'New','supplierissue':'Open','shift':'Planned','checklist':'Pending'}[kind]??'Open';
  List<String> get statuses=>{'task':['Pending','In Progress','Completed'],'appointment':['Booked','In Service','Completed','Cancelled'],'document':['Saved','Needs Update'],'warranty':['Active','Service Due','Expired'],'order':['New','Confirmed','Packed','Shipped','Delivered','Cancelled'],'delivery':['Packed','Dispatched','In Transit','Delivered','Failed'],'return':['Requested','Approved','Refunded','Rejected'],'staffrole':['Active','On Leave','Inactive'],'complaint':['Open','In Progress','Resolved','Closed'],'campaign':['Planned','Running','Paused','Completed'],'goal':['Not Started','In Progress','Achieved','Missed'],'asset':['Active','Under Repair','Disposed'],'contract':['Active','Renewal Due','Expired','Closed'],'recurring':['Upcoming','Paid','Overdue','Cancelled'],'purchaseorder':['Draft','Sent','Partially Received','Received','Cancelled'],'supplierquote':['Received','Shortlisted','Accepted','Rejected'],'lead':['New','Contacted','Qualified','Converted','Lost'],'stocktransfer':['Pending','In Transit','Received','Cancelled'],'feedback':['New','Reviewed','Follow-up','Closed'],'supplierissue':['Open','Waiting Supplier','Resolved','Closed'],'shift':['Planned','Confirmed','Completed','Cancelled'],'checklist':['Pending','In Progress','Completed','Skipped']}[kind]??['Open','Completed'];
  @override void dispose(){title.dispose();detail.dispose();extra.dispose();searchController.dispose();super.dispose();}
  Future<void> add() async {
    if(title.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'पहला विवरण भरें।':'Enter the main name first.')));return;}
    setState(()=>saving=true);
    try{await BusinessDatabase.instance.addBusinessRecord(type:kind,title:title.text,detail:detail.text,extra:extra.text,status:defaultStatus);title.clear();detail.clear();extra.clear();if(mounted)setState((){});}
    finally{if(mounted)setState(()=>saving=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(heading)),body:FutureBuilder<List<Map<String,Object?>>>(future:BusinessDatabase.instance.getBusinessRecords(kind),builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError||!s.hasData)return Center(child:Text(widget.hindi?'रिकॉर्ड लोड नहीं हुए':'Could not load records'));
    final allRows=s.data!;
    final q=searchText.trim().toLowerCase();
    final now=DateTime.now();
    final rows=allRows.where((r){
      final matchesSearch=q.isEmpty||['title','detail','extra','status'].any((k)=>(r[k]??'').toString().toLowerCase().contains(q));
      final recordStatus=(r['status']??'').toString();
      final matchesStatus=statusFilter=='All'||recordStatus==statusFilter;
      final created=DateTime.tryParse((r['created_at']??'').toString());
      var matchesDate=true;
      if(dateFilter!='All'){
        if(created==null){matchesDate=false;}
        else if(dateFilter=='Today'){matchesDate=created.year==now.year&&created.month==now.month&&created.day==now.day;}
        else if(dateFilter=='7 days'){matchesDate=!created.isBefore(now.subtract(const Duration(days:7)));}
        else if(dateFilter=='30 days'){matchesDate=!created.isBefore(now.subtract(const Duration(days:30)));}
      }
      return matchesSearch&&matchesStatus&&matchesDate;
    }).toList();
    return ListView(padding:const EdgeInsets.all(14),children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(widget.hindi?'नया रिकॉर्ड जोड़ें':'Add new record',style:Theme.of(context).textTheme.titleMedium),
        const SizedBox(height:10),
        TextField(controller:title,decoration:InputDecoration(labelText:hint1,border:const OutlineInputBorder())),
        const SizedBox(height:8),TextField(controller:detail,decoration:InputDecoration(labelText:hint2,border:const OutlineInputBorder())),
        const SizedBox(height:8),TextField(controller:extra,decoration:InputDecoration(labelText:hint3,border:const OutlineInputBorder())),
        const SizedBox(height:10),FilledButton.icon(onPressed:saving?null:add,icon:const Icon(Icons.add),label:Text(widget.hindi?'सेव करें':'Save record')),
      ]))),
      const SizedBox(height:12),
      TextField(controller:searchController,decoration:InputDecoration(prefixIcon:const Icon(Icons.search),labelText:widget.hindi?'रिकॉर्ड खोजें':'Search records',hintText:widget.hindi?'नाम, विवरण या स्थिति':'Name, details or status',border:const OutlineInputBorder(),suffixIcon:searchText.isEmpty?null:IconButton(icon:const Icon(Icons.clear),onPressed:(){searchController.clear();setState(()=>searchText='');})),onChanged:(v)=>setState(()=>searchText=v)),
      const SizedBox(height:10),
      Row(children:[
        Expanded(child:DropdownButtonFormField<String>(value:statusFilter,decoration:InputDecoration(labelText:widget.hindi?'स्थिति':'Status',border:const OutlineInputBorder()),items:[DropdownMenuItem(value:'All',child:Text(widget.hindi?'सभी स्थितियाँ':'All statuses')),...statuses.map((v)=>DropdownMenuItem(value:v,child:Text(v)))],onChanged:(v)=>setState(()=>statusFilter=v??'All'))),
        const SizedBox(width:8),
        Expanded(child:DropdownButtonFormField<String>(value:dateFilter,decoration:InputDecoration(labelText:widget.hindi?'तारीख':'Date',border:const OutlineInputBorder()),items:[DropdownMenuItem(value:'All',child:Text(widget.hindi?'सभी तारीखें':'All dates')),DropdownMenuItem(value:'Today',child:Text(widget.hindi?'आज':'Today')),const DropdownMenuItem(value:'7 days',child:Text('Last 7 days')),const DropdownMenuItem(value:'30 days',child:Text('Last 30 days'))],onChanged:(v)=>setState(()=>dateFilter=v??'All'))),
      ]),
      const SizedBox(height:10),
      _InsightTile(label:widget.hindi?'दिखाए गए रिकॉर्ड':'Records shown',value:'${rows.length} / ${allRows.length}',icon:Icons.folder_open_outlined),
      if(rows.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Text(allRows.isEmpty?(widget.hindi?'अभी कोई रिकॉर्ड नहीं है।':'No records yet.'):(widget.hindi?'इस खोज से कोई रिकॉर्ड नहीं मिला।':'No records match this search.'))),
      ...rows.map((r)=>Card(child:ListTile(
        leading:Icon(kind=='task'?Icons.task_alt:kind=='appointment'?Icons.event_available_outlined:kind=='document'?Icons.folder_outlined:Icons.verified_outlined,color:const Color(0xFF1769C2)),
        title:Text((r['title']??'').toString()),
        subtitle:Text(['${r['detail']??''}','${r['extra']??''}','${r['status']??''}'].where((v)=>v.trim().isNotEmpty).join(' • ')),
        isThreeLine:true,
        trailing:PopupMenuButton<String>(onSelected:(v)async{
          final id=(r['id'] as num).toInt();
          if(v=='delete'){
            final confirm=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
              title:Text(widget.hindi?'रिकॉर्ड हटाएँ?':'Delete record?'),
              content:Text(widget.hindi?'यह रिकॉर्ड इस बिजनेस से हट जाएगा। क्या आप जारी रखना चाहते हैं?':'This record will be removed from this business. Do you want to continue?'),
              actions:[
                TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),
                FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:Text(widget.hindi?'हटाएँ':'Delete')),
              ],
            ));
            if(confirm==true)await BusinessDatabase.instance.deleteBusinessRecord(id);
          }
          else if(v=='edit'){
            final editTitle=TextEditingController(text:(r['title']??'').toString());
            final editDetail=TextEditingController(text:(r['detail']??'').toString());
            final editExtra=TextEditingController(text:(r['extra']??'').toString());
            final ok=await showDialog<bool>(context:context,builder:(dialogContext)=>AlertDialog(
              title:Text(widget.hindi?'रिकॉर्ड एडिट करें':'Edit record'),
              content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
                TextField(controller:editTitle,decoration:InputDecoration(labelText:hint1)),
                TextField(controller:editDetail,decoration:InputDecoration(labelText:hint2)),
                TextField(controller:editExtra,decoration:InputDecoration(labelText:hint3)),
              ])),
              actions:[
                TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:Text(widget.hindi?'रद्द करें':'Cancel')),
                FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:Text(widget.hindi?'सेव करें':'Save')),
              ],
            ));
            if(ok==true && editTitle.text.trim().isNotEmpty){
              await BusinessDatabase.instance.updateBusinessRecord(id,title:editTitle.text,detail:editDetail.text,extra:editExtra.text);
            } else if(ok==true){
              if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'नाम खाली नहीं हो सकता।':'Name cannot be empty.')));
            }
            editTitle.dispose();editDetail.dispose();editExtra.dispose();
          } else {
            final next=statuses[(statuses.indexOf((r['status']??'').toString())+1)%statuses.length];
            await BusinessDatabase.instance.updateBusinessRecordStatus(id,next);
          }
          if(mounted)setState((){});
        },itemBuilder:(_)=>[
          PopupMenuItem(value:'edit',child:Text(widget.hindi?'एडिट करें':'Edit')),
          PopupMenuItem(value:'status',child:Text(widget.hindi?'स्थिति बदलें':'Change status')),
          PopupMenuItem(value:'delete',child:Text(widget.hindi?'हटाएँ':'Delete')),
        ]),
      ))),
      if(kind=='document')Padding(padding:const EdgeInsets.all(8),child:Text(widget.hindi?'यहाँ दस्तावेज का नाम और रेफरेंस सेव होता है; फाइल अपलोड अभी शामिल नहीं है।':'This stores document names and references; file upload is not included yet.',style:const TextStyle(fontSize:11,color:Colors.grey))),
    ]);
  }));
}

class CompetitorMarketInsightsScreen extends StatefulWidget {
  final bool hindi;
  const CompetitorMarketInsightsScreen({super.key, required this.hindi});
  @override
  State<CompetitorMarketInsightsScreen> createState() => _CompetitorMarketInsightsScreenState();
}
class _CompetitorMarketInsightsScreenState extends State<CompetitorMarketInsightsScreen> {
  final competitor = TextEditingController();
  final item = TextEditingController();
  final category = TextEditingController();
  final price = TextEditingController();
  final note = TextEditingController();
  bool saving = false;
  @override
  void dispose() { competitor.dispose(); item.dispose(); category.dispose(); price.dispose(); note.dispose(); super.dispose(); }
  Future<void> addObservation() async {
    final amount = double.tryParse(price.text.trim());
    if (competitor.text.trim().isEmpty || item.text.trim().isEmpty || amount == null || amount < 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.hindi ? 'प्रतिस्पर्धी, प्रोडक्ट और सही कीमत भरें।' : 'Enter competitor, product and a valid price.')));
      return;
    }
    setState(() => saving = true);
    try {
      await BusinessDatabase.instance.addCompetitorObservation(competitor.text, item.text, category.text, amount, note.text);
      competitor.clear(); item.clear(); category.clear(); price.clear(); note.clear();
      if (mounted) setState(() {});
    } finally { if (mounted) setState(() => saving = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.hindi ? 'प्रतिस्पर्धी और मार्केट इनसाइट्स' : 'Competitor & Market Insights')),
    body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getCompetitorObservations(), BusinessDatabase.instance.getProducts()]),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError || !snap.hasData) return Center(child: Text(widget.hindi ? 'मार्केट डेटा लोड नहीं हुआ।' : 'Could not load market data.'));
        final observations = snap.data![0] as List<Map<String,Object?>>;
        final products = snap.data![1] as List<Map<String,Object?>>;
        final ownPrices = <String,double>{};
        for (final p in products) { ownPrices[(p['name'] ?? '').toString().trim().toLowerCase()] = (p['price'] as num?)?.toDouble() ?? 0; }
        final compared = observations.where((o) => ownPrices.containsKey((o['item_name'] ?? '').toString().trim().toLowerCase())).toList();
        final avgGap = compared.isEmpty ? 0.0 : compared.fold<double>(0,(s,o) => s + (((o['market_price'] as num?)?.toDouble() ?? 0) - (ownPrices[(o['item_name'] ?? '').toString().trim().toLowerCase()] ?? 0))) / compared.length;
        return ListView(padding: const EdgeInsets.all(14), children: [
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.hindi ? 'नई मार्केट जानकारी जोड़ें' : 'Add a market observation', style: const TextStyle(fontWeight: FontWeight.w800,fontSize:16)),
            const SizedBox(height: 10),
            TextField(controller: competitor, decoration: InputDecoration(labelText: widget.hindi ? 'प्रतिस्पर्धी / दुकान का नाम' : 'Competitor / shop name', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: item, decoration: InputDecoration(labelText: widget.hindi ? 'प्रोडक्ट / सेवा का नाम' : 'Product / service name', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: category, decoration: InputDecoration(labelText: widget.hindi ? 'कैटेगरी (वैकल्पिक)' : 'Category (optional)', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: widget.hindi ? 'मार्केट कीमत (₹)' : 'Market price (₹)', border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: note, maxLines: 2, decoration: InputDecoration(labelText: widget.hindi ? 'नोट / जानकारी (वैकल्पिक)' : 'Note / observation (optional)', border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: saving ? null : addObservation, icon: const Icon(Icons.add), label: Text(widget.hindi ? 'जानकारी सेव करें' : 'Save observation'))),
          ]))),
          Row(children: [
            Expanded(child: _InsightTile(label: widget.hindi ? 'सेव मार्केट रिकॉर्ड' : 'Saved observations', value: '${observations.length}', icon: Icons.storefront_outlined)),
            const SizedBox(width: 8),
            Expanded(child: _InsightTile(label: widget.hindi ? 'तुलना वाले रिकॉर्ड' : 'Comparable records', value: '${compared.length}', icon: Icons.compare_arrows)),
          ]),
          if (compared.isNotEmpty) Card(child: ListTile(
            leading: const Icon(Icons.insights_outlined,color: Color(0xFF1769C2)),
            title: Text(widget.hindi ? 'औसत मार्केट-आपकी कीमत अंतर' : 'Average market vs your price gap'),
            subtitle: Text(widget.hindi ? 'सिर्फ समान नाम वाले सेव प्रोडक्ट की तुलना' : 'Only saved products with matching names are compared'),
            trailing: Text('₹${avgGap.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900)),
          )),
          Padding(padding: const EdgeInsets.fromLTRB(4,12,4,6), child: Text(widget.hindi ? 'सेव की गई मार्केट जानकारी' : 'Saved market observations', style: const TextStyle(fontSize:16,fontWeight:FontWeight.w800))),
          if (observations.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(widget.hindi ? 'अभी कोई मार्केट जानकारी सेव नहीं है।' : 'No market observations saved yet.')),
          ...observations.map((o) {
            final name = (o['item_name'] ?? '').toString();
            final key = name.trim().toLowerCase();
            final own = ownPrices[key];
            final market = (o['market_price'] as num?)?.toDouble() ?? 0;
            final date = DateTime.tryParse((o['observed_at'] ?? '').toString());
            return Card(child: ListTile(
              leading: const Icon(Icons.store_mall_directory_outlined,color:Color(0xFF1769C2)),
              title: Text('${o['competitor']} • $name', maxLines:2, overflow:TextOverflow.ellipsis),
              subtitle: Text('${widget.hindi ? 'मार्केट कीमत' : 'Market price'}: ₹${market.toStringAsFixed(2)}${own == null ? '' : '  •  ${widget.hindi ? 'आपकी कीमत' : 'Your price'}: ₹${own.toStringAsFixed(2)}'}${(o['note'] ?? '').toString().isEmpty ? '' : '\n${o['note']}'}${date == null ? '' : '\n${date.day}/${date.month}/${date.year}'}'),
              isThreeLine: true,
              trailing: IconButton(tooltip: widget.hindi ? 'हटाएँ' : 'Delete', icon: const Icon(Icons.delete_outline,color:Colors.red), onPressed: () async { await BusinessDatabase.instance.deleteCompetitorObservation((o['id'] as num).toInt()); if(mounted) setState(() {}); }),
            ));
          }),
          Padding(padding: const EdgeInsets.all(8), child: Text(widget.hindi ? 'नोट: कीमतें आप स्वयं दर्ज करते हैं। यह लाइव इंटरनेट मार्केट स्कैन नहीं है; तुलना केवल समान नाम वाले आपके सेव प्रोडक्ट से होती है।' : 'Note: Prices are entered by you. This is not a live internet market scan; comparisons use only your saved products with matching names.', style: const TextStyle(fontSize:11,color:Colors.grey))),
        ]);
      },
    ),
  );
}



class BusinessExportCenterScreen extends StatefulWidget {
  final bool hindi;
  const BusinessExportCenterScreen({super.key, required this.hindi});
  @override State<BusinessExportCenterScreen> createState()=>_BusinessExportCenterScreenState();
}
class _BusinessExportCenterScreenState extends State<BusinessExportCenterScreen> {
  bool busy=false;
  String _cell(Object? value) => '"${(value??'').toString().replaceAll('"','""')}"';
  Future<void> _exportXlsx() async {
    setState(()=>busy=true);
    try {
      final decoded=jsonDecode(await BusinessDatabase.instance.exportBackupJson()) as Map<String,dynamic>;
      final tables=decoded['tables'] as Map<String,dynamic>;
      final book=Excel.createExcel();
      var first=true;
      for(final entry in tables.entries) {
        var name=entry.key.replaceAll(RegExp(r'[\\/?*:\\[\\]]'),'_');
        if(name.length>28) name=name.substring(0,28);
        if(name.isEmpty) name='Data';
        if(book.sheets.containsKey(name)) name='${name}_${tables.keys.toList().indexOf(entry.key)}';
        final sheet=first?book['Sheet1']:book[name];
        if(first){book.rename('Sheet1',name);first=false;}
        final data=entry.value;
        if(data is! List || data.isEmpty) {
          sheet.appendRow([TextCellValue('No records')]);
          continue;
        }
        final rows=data.whereType<Map>().toList();
        if(rows.isEmpty){sheet.appendRow([TextCellValue('No records')]);continue;}
        final headers=rows.first.keys.map((e)=>e.toString()).toList();
        sheet.appendRow(headers.map((e)=>TextCellValue(e)).toList());
        for(final row in rows){
          sheet.appendRow(headers.map((key)=>TextCellValue((row[key]??'').toString())).toList());
        }
      }
      final bytes=book.save();
      if(bytes==null) throw StateError('Excel workbook could not be generated.');
      final dir=await getTemporaryDirectory();
      final file=File('${dir.path}/Bharat_Business_Saathi_Export.xlsx');
      await file.writeAsBytes(bytes,flush:true);
      await Share.shareXFiles([XFile(file.path,mimeType:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],text:widget.hindi?'Bharat Business Saathi बिजनेस डेटा':'Bharat Business Saathi business data');
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Excel export failed: $e')));
    } finally {if(mounted)setState(()=>busy=false);}
  }

  Future<void> _exportCsv() async {
    setState(()=>busy=true);
    try {
      final decoded=jsonDecode(await BusinessDatabase.instance.exportBackupJson()) as Map<String,dynamic>;
      final tables=decoded['tables'] as Map<String,dynamic>;
      final rows=<String>['table,record_id,field,value'];
      for(final entry in tables.entries) {
        if(entry.value is! List) continue;
        for(final row in (entry.value as List)) {
          if(row is! Map) continue;
          final id=row['id']??'';
          for(final field in row.entries) {
            rows.add([_cell(entry.key),_cell(id),_cell(field.key),_cell(field.value)].join(','));
          }
        }
      }
      await Clipboard.setData(ClipboardData(text:rows.join('\n')));
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.hindi?'CSV डेटा कॉपी हो गया। इसे Excel या Sheets में पेस्ट करें।':'CSV data copied. Paste it into Excel or Sheets.')));
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Export failed: $e')));
    } finally { if(mounted)setState(()=>busy=false); }
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.hindi?'डेटा एक्सपोर्ट सेंटर':'Data Export Center')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Card(child:ListTile(leading:const Icon(Icons.picture_as_pdf,color:Color(0xFFB45309)),title:Text(widget.hindi?'PDF रिपोर्ट':'PDF Reports'),subtitle:Text(widget.hindi?'बिजनेस रिपोर्ट सेक्शन में PDF रिपोर्ट बनाएं।':'Create printable PDF reports from Business Reports.'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BusinessReportsScreen(hindi:widget.hindi))))),
      Card(child:ListTile(leading:const Icon(Icons.table_chart,color:Color(0xFF16865A)),title:Text(widget.hindi?'CSV / Excel-compatible डेटा':'CSV / Excel-compatible data'),subtitle:Text(widget.hindi?'सभी टेबल का डेटा CSV में कॉपी करें; Excel में खोला जा सकता है।':'Copy all table data as CSV; it can be opened in Excel.'),trailing:const Icon(Icons.copy),onTap:busy?null:_exportCsv)),
      Card(child:ListTile(leading:const Icon(Icons.grid_on,color:Color(0xFF16865A)),title:Text(widget.hindi?'Excel फाइल (.xlsx) बनाएं':'Create Excel file (.xlsx)'),subtitle:Text(widget.hindi?'हर बिजनेस टेबल अलग शीट में और फाइल शेयर करें।':'Each business table in a separate sheet; share the file.'),trailing:const Icon(Icons.share_outlined),onTap:busy?null:_exportXlsx)),
      Card(child:ListTile(leading:const Icon(Icons.backup_outlined,color:Color(0xFF7C3AED)),title:Text(widget.hindi?'पूरा JSON बैकअप':'Complete JSON backup'),subtitle:Text(widget.hindi?'सभी सपोर्टेड बिजनेस टेबल का बैकअप और रीस्टोर।':'Backup and restore all supported business tables.'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BusinessBackupScreen(hindi:widget.hindi))))),
      if(busy) const Center(child:Padding(padding:EdgeInsets.all(16),child:CircularProgressIndicator())),
      Padding(padding:const EdgeInsets.all(12),child:Text(widget.hindi?'नोट: CSV कॉपी भी कर सकते हैं और ऊपर से असली .xlsx फाइल भी बना सकते हैं।':'Note: CSV copy and native .xlsx file export are both available.',style:const TextStyle(fontSize:12,color:Colors.grey))),
    ]),
  );
}

class LoginActivityScreen extends StatelessWidget {
  final bool hindi;
  const LoginActivityScreen({super.key,required this.hindi});
  @override Widget build(BuildContext context) {
    final user=FirebaseAuth.instance.currentUser;
    if(user==null)return Scaffold(appBar:AppBar(title:Text(hindi?'लॉगिन एक्टिविटी':'Login Activity')),body:Center(child:Text(hindi?'पहले लॉगिन करें।':'Please sign in first.')));
    final stream=FirebaseFirestore.instance.collection('users').doc(user.uid).collection('login_activity').orderBy('created_at',descending:true).limit(30).snapshots();
    return Scaffold(appBar:AppBar(title:Text(hindi?'लॉगिन एक्टिविटी':'Login Activity')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,snap){
      if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(snap.hasError)return Center(child:Padding(padding:const EdgeInsets.all(20),child:Text(hindi?'लॉगिन हिस्ट्री लोड नहीं हुई। Firestore rules और इंटरनेट जाँचें।':'Could not load sign-in history. Check Firestore rules and internet.')));
      final docs=snap.data?.docs??[];
      if(docs.isEmpty)return Center(child:Text(hindi?'अभी कोई लॉगिन रिकॉर्ड नहीं है।':'No sign-in records yet.'));
      return ListView(padding:const EdgeInsets.all(12),children:docs.map((d){
        final data=d.data(); final stamp=data['created_at']; final date=stamp is Timestamp?stamp.toDate():null;
        return Card(child:ListTile(leading:const Icon(Icons.phone_android,color:Color(0xFF16865A)),title:Text((data['method']??'Account sign-in').toString()),subtitle:Text(date==null?'—':'${date.toLocal()}')));
      }).toList());
    }));
  }
}

class TeamAccessSetupScreen extends StatefulWidget {
  final bool hindi;
  const TeamAccessSetupScreen({super.key,required this.hindi});
  @override State<TeamAccessSetupScreen> createState()=>_TeamAccessSetupScreenState();
}
class _TeamAccessSetupScreenState extends State<TeamAccessSetupScreen> {
  String role='Manager';
  final permissions=<String,bool>{'View dashboard':true,'Create invoices':true,'Edit invoices':false,'Record payments':true,'Manage stock':false,'View reports':true,'Manage employees':false,'Manage settings':false};
  @override Widget build(BuildContext context) {
    final hi=widget.hindi;
    final labels=<String,String>{'View dashboard':hi?'डैशबोर्ड देखना':'View dashboard','Create invoices':hi?'इनवॉइस बनाना':'Create invoices','Edit invoices':hi?'इनवॉइस बदलना':'Edit invoices','Record payments':hi?'पेमेंट दर्ज करना':'Record payments','Manage stock':hi?'स्टॉक मैनेज करना':'Manage stock','View reports':hi?'रिपोर्ट देखना':'View reports','Manage employees':hi?'कर्मचारी मैनेज करना':'Manage employees','Manage settings':hi?'सेटिंग्स बदलना':'Manage settings'};
    return Scaffold(appBar:AppBar(title:Text(hi?'टीम रोल और परमिशन':'Team Roles & Permissions')),body:ListView(padding:const EdgeInsets.all(16),children:[
      Text(hi?'रोल चुनें':'Choose a role',style:const TextStyle(fontWeight:FontWeight.w800)),
      DropdownButtonFormField<String>(value:role,items:['Owner','Manager','Employee'].map((v)=>DropdownMenuItem<String>(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>role=v??'Manager')),
      const SizedBox(height:12),
      ...permissions.keys.map((key)=>SwitchListTile(title:Text(labels[key]!),value:permissions[key]!,onChanged:(v)=>setState(()=>permissions[key]=v))),
      FilledButton.icon(onPressed:()async{
        final policy=jsonEncode({'role':role,'permissions':permissions});
        await BusinessDatabase.instance.addBusinessRecord(type:'access_policy',title:'$role permission profile',detail:policy,extra:'Local permission template',status:'Configured');
        if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(hi?'परमिशन प्रोफाइल लोकल सेव हुई।':'Permission profile saved locally.')));
      },icon:const Icon(Icons.save_outlined),label:Text(hi?'परमिशन प्रोफाइल सेव करें':'Save permission profile')),
      const SizedBox(height:8),
      Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(hi?'महत्वपूर्ण: यह अभी लोकल परमिशन टेम्पलेट है। यह अलग-अलग स्टाफ लॉगिन पर वास्तविक सुरक्षा लागू नहीं करता। वास्तविक enforcement के लिए अलग Firebase user accounts और प्रकाशित Firestore security rules आवश्यक हैं।':'Important: This is currently a local permission template. It does not enforce security across separate staff logins. Real enforcement requires individual Firebase user accounts and published Firestore security rules.',style:const TextStyle(fontSize:12,color:Colors.deepOrange)))),
    ]));
  }
}

class BusinessSettingsHubScreen extends StatelessWidget {
  final bool hindi;
  const BusinessSettingsHubScreen({super.key, required this.hindi});

  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    final entries = <(String,String,IconData,Color,Widget)>[
      (hi ? 'बिजनेस प्रोफाइल' : 'Business Profile', hi ? 'नाम, पता, संपर्क और GSTIN' : 'Name, address, contact and GSTIN', Icons.storefront_outlined, const Color(0xFF2563A6), BusinessProfileScreen(hindi: hi)),
      (hi ? 'मेरे बिजनेस' : 'My Businesses', hi ? 'अलग-अलग कारोबार और उनका डेटा' : 'Separate businesses and their data', Icons.store_mall_directory_outlined, const Color(0xFF16865A), BusinessManagerScreen(hindi: hi)),
      (hi ? 'बैकअप और रीस्टोर' : 'Backup & Restore', hi ? 'लोकल डेटा का JSON बैकअप' : 'Local data JSON backup', Icons.backup_outlined, const Color(0xFF7C3AED), BusinessBackupScreen(hindi: hi)),
      (hi ? 'क्लाउड सिंक' : 'Cloud Sync', hi ? 'मैनुअल क्लाउड अपलोड और रीस्टोर' : 'Manual cloud upload and restore', Icons.cloud_sync_outlined, const Color(0xFF0F8294), CloudSyncScreen(hindi: hi)),
      (hi ? 'डबल-एंट्री अकाउंटिंग' : 'Double-Entry Accounting', hi ? 'जर्नल एंट्री और ट्रायल बैलेंस' : 'Journal entries and trial balance', Icons.account_balance_outlined, const Color(0xFFD18A18), AccountingJournalScreen(hindi: hi)),
      (hi ? 'डेटा एक्सपोर्ट सेंटर' : 'Data Export Center', hi ? 'CSV, Excel-compatible CSV और JSON बैकअप' : 'CSV, Excel-compatible CSV and JSON backup', Icons.file_download_outlined, const Color(0xFF0F8294), BusinessExportCenterScreen(hindi: hi)),
      (hi ? 'लॉगिन एक्टिविटी' : 'Login Activity', hi ? 'अकाउंट के हाल के लॉगिन' : 'Recent account sign-ins', Icons.devices_outlined, const Color(0xFF16865A), LoginActivityScreen(hindi: hi)),
      (hi ? 'टीम रोल और परमिशन सेटअप' : 'Team Roles & Permission Setup', hi ? 'स्टाफ रोल और अनुमति प्रोफाइल' : 'Staff roles and permission profiles', Icons.admin_panel_settings_outlined, const Color(0xFF7C3AED), TeamAccessSetupScreen(hindi: hi)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'सभी सेटिंग्स' : 'Settings Center')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.tune_rounded, size: 34, color: Color(0xFF2563A6)),
          const SizedBox(height: 8),
          Text(hi ? 'बिजनेस और डेटा कंट्रोल' : 'Business & data controls', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(hi ? 'प्रोफाइल, बिजनेस, बैकअप और अकाउंटिंग के विकल्प एक जगह।' : 'Profile, businesses, backup and accounting options in one place.', style: const TextStyle(color: Colors.grey)),
        ]))),
        const SizedBox(height: 8),
        ...entries.map((e) => Card(child: ListTile(
          leading: CircleAvatar(backgroundColor: e.$4.withOpacity(.10), child: Icon(e.$3, color: e.$4)),
          title: Text(e.$1, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(e.$2),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => e.$5)),
        ))),
        const SizedBox(height: 8),
        Card(child: ListTile(
          leading: const Icon(Icons.info_outline, color: Colors.blueGrey),
          title: Text(hi ? 'टीम एक्सेस और मल्टी-डिवाइस लॉगिन' : 'Team access & multi-device login'),
          subtitle: Text(hi ? 'Owner, Manager और Employee permissions अगली सुरक्षित सेटअप प्रक्रिया में जोड़ी जाएँगी।' : 'Owner, Manager and Employee permissions need a secure access setup before activation.'),
        )),
      ]),
    );
  }
}

class _DashboardScreenState extends State<DashboardScreen> {
  int tab = 0;
  final Color blue = const Color(0xFF1769C2);

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    final labels = hi ? ['होम', 'बिक्री', 'पेमेंट', 'स्टॉक', 'ग्राहक'] : ['Home', 'Sales', 'Payments', 'Stock', 'Customers'];
    final pages = [
      _home(hi),
      TransactionManagerScreen(hindi: hi, mode: 'sale'),
      TransactionManagerScreen(hindi: hi, mode: 'payment'),
      ProductsScreen(hindi: hi),
      CustomerManagerScreen(hindi: hi),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('BHARAT BUSINESS SAATHI', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: blue)),
        actions: [
          IconButton(tooltip: hi ? 'खोजें' : 'Search', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartBusinessSearchScreen(hindi: hi))), icon: const Icon(Icons.search)),
          IconButton(tooltip: hi ? 'सूचनाएँ' : 'Notifications', onPressed: () => _notice(hi ? 'अभी कोई नई सूचना नहीं है।' : 'No new notifications.'), icon: const Icon(Icons.notifications_none)),
          IconButton(tooltip: hi ? 'मेरे बिजनेस' : 'My Businesses', onPressed: () async { final changed=await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => BusinessManagerScreen(hindi: hi))); if(changed==true&&mounted)setState((){}); }, icon: const Icon(Icons.store_mall_directory_outlined)),
        ],
      ),
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: [
          for (int i = 0; i < 5; i++)
            NavigationDestination(
              icon: Icon([Icons.home_outlined, Icons.point_of_sale_outlined, Icons.account_balance_wallet_outlined, Icons.inventory_2_outlined, Icons.people_outline][i]),
              selectedIcon: Icon([Icons.home_rounded, Icons.point_of_sale_rounded, Icons.account_balance_wallet_rounded, Icons.inventory_2_rounded, Icons.people_rounded][i]),
              label: labels[i],
            ),
        ],
      ),
    );
  }

  Widget _home(bool hi) => FutureBuilder<List<dynamic>>(
    future: Future.wait([
      BusinessDatabase.instance.getTransactions(),
      BusinessDatabase.instance.getInvoices(),
      BusinessDatabase.instance.getCustomers(),
      BusinessDatabase.instance.getProducts(),
      BusinessDatabase.instance.getExpenses(),
      BusinessDatabase.instance.getBusinessProfile(),
    ]),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Center(child: Text(hi ? 'डैशबोर्ड डेटा लोड नहीं हो पाया।' : 'Could not load dashboard data.'));
      }
      final tx = snapshot.data![0] as List<Map<String, Object?>>;
      final invoices = snapshot.data![1] as List<Map<String, Object?>>;
      final customers = snapshot.data![2] as List<Map<String, Object?>>;
      final products = snapshot.data![3] as List<Map<String, Object?>>;
      final expenses = snapshot.data![4] as List<Map<String, Object?>>;
      final profile = snapshot.data![5] as Map<String, Object?>?;
      final now = DateTime.now();
      bool isToday(Object? value) {
        final date = DateTime.tryParse(value?.toString() ?? '');
        return date != null && date.year == now.year && date.month == now.month && date.day == now.day;
      }
      final todaySales = tx.where((r) => r['kind'] == 'sale' && isToday(r['created_at']))
          .fold<double>(0, (sum, r) => sum + ((r['amount'] as num?)?.toDouble() ?? 0));
      final todayExpenses = expenses.where((r) => isToday(r['created_at']))
          .fold<double>(0, (sum, r) => sum + ((r['amount'] as num?)?.toDouble() ?? 0));
      final due = invoices.fold<double>(0, (sum, r) {
        final amount = (r['amount'] as num?)?.toDouble() ?? 0;
        final paid = (r['paid'] as num?)?.toDouble() ?? 0;
        return sum + (amount - paid).clamp(0, double.infinity).toDouble();
      });
      final lowProducts = products.where((r) => ((r['quantity'] as num?)?.toInt() ?? 0) <= 5).toList();
      final money = (double value) => '₹${value.toStringAsFixed(0)}';
      final businessName = (profile?['name'] as String?)?.trim();
      final tips = <String>[
        if (lowProducts.isNotEmpty)
          (hi ? '${lowProducts.length} प्रोडक्ट का स्टॉक 5 या उससे कम है। खरीदने से पहले उनकी वास्तविक जरूरत जाँचें।' : '${lowProducts.length} products have stock of 5 or less. Review demand before restocking.'),
        if (due > 0)
          (hi ? 'ग्राहकों से ${money(due)} लेना बाकी है। बकाया इनवॉइस देखकर फॉलो-अप करें।' : '${money(due)} is outstanding from customers. Review unpaid invoices and follow up.'),
        if (todaySales == 0 && todayExpenses == 0 && tx.isEmpty && invoices.isEmpty)
          (hi ? 'अपनी पहली बिक्री, ग्राहक और खर्च दर्ज करें। फिर यहाँ आपका दैनिक बिजनेस विश्लेषण दिखेगा।' : 'Add your first sale, customer and expense to start seeing daily business insights here.'),
        if (todaySales > 0)
          (hi ? 'आज दर्ज बिक्री ${money(todaySales)} है। सभी बिक्री एंट्री दिन के अंत में मिलाएँ।' : 'Recorded sales today are ${money(todaySales)}. Reconcile entries at the end of the day.'),
        if (todayExpenses > 0)
          (hi ? 'आज दर्ज खर्च ${money(todayExpenses)} है। रसीदों से मिलान कर लें।' : 'Recorded expenses today are ${money(todayExpenses)}. Reconcile them with receipts.'),
        if (lowProducts.isEmpty && due <= 0 && todaySales <= 0 && todayExpenses <= 0 && tx.isNotEmpty)
          (hi ? 'मौजूदा रिकॉर्ड में कोई बड़ी चेतावनी नहीं दिख रही। नियमित रूप से एंट्री अपडेट करते रहें।' : 'No major flags in the current records. Keep entries up to date.'),
      ];
      return RefreshIndicator(
        onRefresh: () async { setState(() {}); await Future<void>.delayed(const Duration(milliseconds: 250)); },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1769C2), Color(0xFF0B3B73)]),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: blue.withOpacity(.20), blurRadius: 18, offset: const Offset(0, 8))],
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(hi ? 'नमस्ते! 👋' : 'Welcome! 👋', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Colors.white))),
                  const Icon(Icons.storefront_rounded, color: Colors.white, size: 30),
                ]),
                const SizedBox(height: 5),
                Text(hi ? 'आज अपने कारोबार की सही स्थिति देखें।' : 'See what is happening in your business today.', style: TextStyle(color: Colors.white.withOpacity(.86), fontSize: 12)),
                const SizedBox(height: 14),
                Text(businessName == null || businessName.isEmpty ? (hi ? 'मेरा बिजनेस' : 'My Business') : businessName,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                Text(hi ? 'आपके सेव किए गए रिकॉर्ड के आधार पर' : 'Based on your saved records',
                    style: TextStyle(color: Colors.white.withOpacity(.78), fontSize: 11)),
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _metric(hi ? 'आज की बिक्री' : "Today's sales", money(todaySales), Icons.trending_up, const Color(0xFF1769C2))),
              const SizedBox(width: 10),
              Expanded(child: _metric(hi ? 'आज का खर्च' : "Today's expenses", money(todayExpenses), Icons.receipt_long_outlined, const Color(0xFFE49A25))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _metric(hi ? 'लेना बाकी' : 'To collect', money(due), Icons.account_balance_wallet_outlined, const Color(0xFF16865A))),
              const SizedBox(width: 10),
              Expanded(child: _metric(hi ? 'कम स्टॉक' : 'Low stock', '${lowProducts.length}', Icons.inventory_2_outlined, const Color(0xFF8B63B5))),
            ]),
            const SizedBox(height: 10),
            _metric(hi ? 'कुल ग्राहक' : 'Total customers', '${customers.length}', Icons.people_outline, const Color(0xFF4778C7)),
            const SizedBox(height: 20),
            Row(children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED)),
              const SizedBox(width: 8),
              Expanded(child: Text(hi ? 'आपका Daily Business Intelligence' : 'Your Daily Business Intelligence', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF142B4A)))),
            ]),
            const SizedBox(height: 4),
            Text(hi ? 'रिकॉर्ड से मिले संकेत और काम के अगले कदम' : 'Practical next steps based on your records', style: const TextStyle(fontSize: 11, color: Color(0xFF718096))),
            const SizedBox(height: 8),
            ...tips.map((tip) => Card(
              margin: const EdgeInsets.only(bottom: 7),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.lightbulb_outline, color: Color(0xFF7C3AED)),
                title: Text(tip, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            )),
            Card(child: ListTile(
              leading: const Icon(Icons.auto_awesome, color: Color(0xFF7C3AED)),
              title: Text(hi ? 'पूरा बिजनेस AI विश्लेषण' : 'Full Business AI Insights', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(hi ? 'बिक्री, स्टॉक, खर्च और बकाया की जाँच करें' : 'Review sales, stock, expenses and dues'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessAssistantScreen(hindi: hi))),
            )),
            const SizedBox(height: 12),
            Text(hi ? 'क्विक एक्शन' : 'Quick actions', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF142B4A))),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 9, crossAxisSpacing: 9, childAspectRatio: 2.2,
              children: [
                _action(hi ? 'नया ग्राहक' : 'Add customer', Icons.person_add_alt_1, () => setState(() => tab = 4)),
                _action(hi ? 'बिक्री एंट्री' : 'Add sale', Icons.add_shopping_cart, () => setState(() => tab = 1)),
                _action(hi ? 'पेमेंट एंट्री' : 'Add payment', Icons.payments_outlined, () => setState(() => tab = 2)),
                _action(hi ? 'स्टॉक देखें' : 'View stock', Icons.inventory_2_outlined, () => setState(() => tab = 3)),
              ],
            ),
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: Icon(Icons.more_horiz, color: blue),
              title: Text(hi ? 'More सुविधाएँ' : 'More features', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(hi ? 'रिपोर्ट, सप्लायर, बिलिंग और सेटिंग्स' : 'Reports, suppliers, billing and settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showMore(hi),
            )),
          ],
        ),
      );
    },
  );

  Widget _metric(String label, String value, IconData icon, Color color) => Card(
    margin: EdgeInsets.zero,
    elevation: 1.2,
    shadowColor: color.withOpacity(.10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: color.withOpacity(.12))),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withOpacity(.10), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 21)),
          const Spacer(),
          Icon(Icons.more_horiz, color: color.withOpacity(.55), size: 20),
        ]),
        const SizedBox(height: 13),
        Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF142B4A))),
        const SizedBox(height: 3),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
      ]),
    ),
  );

  Widget _action(String label, IconData icon, VoidCallback onTap) => Card(
    clipBehavior: Clip.antiAlias,
    elevation: 1.5,
    shadowColor: blue.withOpacity(.10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: blue.withOpacity(.08))),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFEAF3FF), Color(0xFFDCEBFF)]),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: blue, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF183452)))),
          Icon(Icons.arrow_forward_ios_rounded, size: 13, color: blue.withOpacity(.65)),
        ]),
      ),
    ),
  );

  Widget _module(String title, String subtitle, IconData icon) => Center(
    child: Padding(padding: const EdgeInsets.all(26), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 58, color: blue),
      const SizedBox(height: 14),
      Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF718096))),
      const SizedBox(height: 12),
      const Text('Phase 1 foundation', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
    ])),
  );

  
void _showMore(bool hi) {
    final items = <(String, String, IconData, Color)>[
      (hi ? 'पेमेंट बाकी' : 'Payments Due', hi ? 'ग्राहकों से लेना बाकी' : 'Outstanding customer invoices', Icons.pending_actions_outlined, const Color(0xFFD97706)),
      (hi ? 'स्मार्ट पेमेंट डैशबोर्ड' : 'Smart Payment Dashboard', hi ? 'प्राप्त, किए गए पेमेंट और बकाया का विश्लेषण' : 'Received, outgoing and due payment insights', Icons.account_balance_wallet_rounded, const Color(0xFF16865A)),
      (hi ? 'स्मार्ट बिजनेस सर्च' : 'Smart Business Search', hi ? 'ग्राहक, पेमेंट, स्टॉक और बिल खोजें' : 'Find customers, payments, stock and bills', Icons.search_rounded, const Color(0xFF2563A6)),
      (hi ? 'ग्राहक फॉलो-अप' : 'Customer Follow-up', hi ? 'बकाया इनवॉइस वाले ग्राहक' : 'Customers with unpaid invoices', Icons.person_search_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस हेल्थ स्कोर' : 'Business Health Score', hi ? 'रिकॉर्ड और बिजनेस संकेतक' : 'Record and business indicators', Icons.health_and_safety_outlined, const Color(0xFF0F8294)),
      (hi ? 'स्मार्ट स्टॉक अलर्ट' : 'Smart Inventory Alerts', hi ? 'कम और खत्म होते स्टॉक की चेतावनी' : 'Low and out-of-stock product alerts', Icons.notification_important_outlined, const Color(0xFFD18A18)),
      (hi ? 'ग्राहक खरीद इतिहास' : 'Customer Purchase History', hi ? 'हर ग्राहक के इनवॉइस और खरीद रिकॉर्ड' : 'Invoices and purchase records by customer', Icons.history_rounded, const Color(0xFF2563A6)),
      (hi ? 'कमाई विश्लेषण' : 'Profit Analysis', hi ? 'दर्ज बिल, खरीद और खर्च का अंतर' : 'Compare recorded invoices, purchases and expenses', Icons.query_stats_rounded, const Color(0xFF16865A)),
      (hi ? 'इनवॉइस बकाया अवधि' : 'Invoice Due Aging', hi ? 'कितने दिनों से भुगतान बाकी है' : 'Group unpaid invoices by age', Icons.timelapse_rounded, const Color(0xFFD18A18)),
      (hi ? 'सप्लायर खरीद इतिहास' : 'Supplier Purchase History', hi ? 'सप्लायर के अनुसार खरीद रिकॉर्ड' : 'Purchases grouped by supplier', Icons.local_shipping_outlined, const Color(0xFF2563A6)),
      (hi ? 'खर्च कैटेगरी सारांश' : 'Expense Category Summary', hi ? 'किस कैटेगरी में कितना खर्च' : 'See spending by category', Icons.pie_chart_outline_rounded, const Color(0xFF16865A)),
      (hi ? 'स्टॉक वैल्यूएशन' : 'Stock Valuation', hi ? 'मौजूदा स्टॉक की अनुमानित कीमत' : 'Estimated value of current stock', Icons.price_check_outlined, const Color(0xFF16865A)),
      (hi ? '7 दिन की बिक्री ट्रेंड' : '7-Day Sales Trend', hi ? 'दिन के अनुसार इनवॉइस राशि' : 'Invoice totals by day', Icons.show_chart_rounded, const Color(0xFF2563A6)),
      (hi ? 'बिजनेस डेटा चेक' : 'Business Data Check', hi ? 'खाली या अधूरी जानकारी पहचानें' : 'Find blank or incomplete fields', Icons.fact_check_outlined, const Color(0xFFD18A18)),
      (hi ? 'स्मार्ट रिमाइंडर सेंटर' : 'Smart Reminder Center', hi ? 'बकाया पेमेंट और कम स्टॉक' : 'Payment follow-ups and low stock', Icons.notifications_active_outlined, const Color(0xFFD97706)),
      (hi ? 'कैश फ्लो विश्लेषण' : 'Cash Flow Analysis', hi ? 'इस महीने का आवक-जावक हिसाब' : 'Monthly incoming and outgoing summary', Icons.account_balance_wallet_outlined, const Color(0xFF16865A)),
      (hi ? 'कोटेशन मेकर' : 'Quotation Maker', hi ? 'ग्राहक के लिए PDF कोटेशन' : 'Create and share price quotations', Icons.request_quote_outlined, const Color(0xFF2563A6)),
      (hi ? 'टॉप ग्राहक इनसाइट्स' : 'Top Customer Insights', hi ? 'सबसे अधिक बिलिंग वाले ग्राहक' : 'Rank customers by invoiced value', Icons.leaderboard_outlined, const Color(0xFF16865A)),
      (hi ? 'दोबारा आने वाले ग्राहक' : 'Repeat Customer Insights', hi ? 'बार-बार बिलिंग वाले ग्राहक' : 'See customers with repeat invoices', Icons.people_alt_outlined, const Color(0xFF2563A6)),
      (hi ? 'मासिक तुलना' : 'Monthly Comparison', hi ? 'इस और पिछले महीने का डेटा' : 'Compare this month with last month', Icons.compare_arrows_rounded, const Color(0xFFD18A18)),
      (hi ? 'स्टॉक मूवमेंट इनसाइट्स' : 'Stock Movement Insights', hi ? 'स्टॉक में जोड़े और घटाए गए यूनिट' : 'Units added and reduced over time', Icons.swap_vert_circle_outlined, const Color(0xFF0F8294)),
      (hi ? 'खरीद ऑर्डर इनसाइट्स' : 'Purchase Order Insights', hi ? 'पेंडिंग और प्राप्त ऑर्डर का सार' : 'Pending and received order summary', Icons.assignment_turned_in_outlined, const Color(0xFF2563A6)),
      (hi ? 'कर्मचारी अटेंडेंस इनसाइट्स' : 'Employee Attendance Insights', hi ? 'कर्मचारियों की उपस्थिति का सार' : 'Attendance summary by employee', Icons.fact_check_outlined, const Color(0xFF16865A)),
      (hi ? 'सप्लायर पेमेंट इनसाइट्स' : 'Supplier Payment Insights', hi ? 'सप्लायर को किए गए भुगतान का विश्लेषण' : 'Analyze supplier payments', Icons.payments_outlined, const Color(0xFF16865A)),
      (hi ? 'सैलरी पेमेंट इनसाइट्स' : 'Salary Payment Insights', hi ? 'कर्मचारियों की सैलरी का विश्लेषण' : 'Analyze salary payments', Icons.account_balance_wallet_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस एक्टिविटी टाइमलाइन' : 'Business Activity Timeline', hi ? 'कारोबार की हाल की गतिविधियाँ' : 'Recent business activity in one timeline', Icons.timeline_outlined, const Color(0xFF2563A6)),
      (hi ? 'प्रोडक्ट परफॉर्मेंस' : 'Product Performance Insights', hi ? 'प्रोडक्ट और मौजूदा स्टॉक वैल्यू' : 'Product inventory value and movement', Icons.inventory_outlined, const Color(0xFF0F8294)),
      (hi ? 'ग्राहक बकाया इनसाइट्स' : 'Customer Balance Insights', hi ? 'ग्राहक के अनुसार कुल बकाया' : 'Outstanding balance by customer', Icons.account_balance_wallet_outlined, const Color(0xFFD18A18)),
      (hi ? 'स्मार्ट एरर डिटेक्शन' : 'Smart Fraud & Error Detection', hi ? 'रिकॉर्ड की संभावित गड़बड़ियां' : 'Flag suspicious data inconsistencies', Icons.security_outlined, const Color(0xFFD97706)),
      (hi ? 'प्रतिस्पर्धी और मार्केट इनसाइट्स' : 'Competitor & Market Insights', hi ? 'मार्केट कीमतें दर्ज करें और तुलना करें' : 'Record market prices and compare with your products', Icons.store_mall_directory_outlined, const Color(0xFF0F8294)),
            (hi ? 'AI बिक्री अनुमान' : 'AI Sales Forecast', hi ? 'पिछले रिकॉर्ड से बिक्री रन-रेट अनुमान' : 'Estimate sales run-rate from saved invoices', Icons.trending_up_rounded, const Color(0xFF2563A6)),
      (hi ? 'AI ग्राहक वापसी संकेत' : 'AI Customer Win-back', hi ? 'पुराने ग्राहकों के फॉलो-अप संकेत' : 'Follow-up signals for past customers', Icons.person_search_outlined, const Color(0xFF16865A)),
      (hi ? 'AI खर्च असामान्यता' : 'AI Expense Spike Signals', hi ? 'कैटेगरी औसत से अधिक खर्च' : 'Expenses high vs category history', Icons.warning_amber_rounded, const Color(0xFFD97706)),
      (hi ? 'AI स्टॉक रीऑर्डर सलाह' : 'AI Stock Reorder Advisor', hi ? 'स्टॉक मूवमेंट के आधार पर समीक्षा' : 'Review stock using recorded outflow', Icons.inventory_2_outlined, const Color(0xFF0F8294)),
      (hi ? 'डबल-एंट्री अकाउंटिंग' : 'Double-Entry Accounting', hi ? 'Debit-Credit जर्नल और ट्रायल बैलेंस' : 'Balanced debit-credit journal and trial balance', Icons.account_balance_outlined, const Color(0xFF2563A6)),
       (hi ? 'डिजिटल प्रोडक्ट कैटलॉग' : 'Digital Product Catalog', hi ? 'उत्पाद सूची कॉपी करके शेयर करें' : 'Copy and share your product list', Icons.storefront_outlined, const Color(0xFF2563A6)),
       (hi ? 'ग्राहक लॉयल्टी इनसाइट्स' : 'Customer Loyalty Insights', hi ? 'बार-बार खरीदने वाले ग्राहक पहचानें' : 'Identify repeat and high-value customers', Icons.loyalty_outlined, const Color(0xFF16865A)),
       (hi ? 'ग्राहक सेगमेंट' : 'Customer Segments', hi ? 'ग्राहकों को समूहों में बाँटें' : 'Group customers by invoice activity', Icons.groups_2_outlined, const Color(0xFF0F8294)),
       (hi ? 'GST रिकॉर्ड तैयारी चेक' : 'GST Record Readiness Check', hi ? 'प्रोफाइल और इनवॉइस रिकॉर्ड जाँचें' : 'Check profile and invoice completeness', Icons.fact_check_outlined, const Color(0xFFD97706)),
       (hi ? 'बिजनेस टास्क मैनेजर' : 'Business Task Manager', hi ? 'काम और डेडलाइन ट्रैक करें' : 'Track tasks, priorities and deadlines', Icons.task_alt, const Color(0xFF2563A6)),
      (hi ? 'सर्विस और अपॉइंटमेंट' : 'Service & Appointment Manager', hi ? 'ग्राहक बुकिंग और सर्विस स्थिति' : 'Customer bookings and service status', Icons.event_available_outlined, const Color(0xFF16865A)),
      (hi ? 'बिजनेस डॉक्यूमेंट वॉल्ट' : 'Business Document Vault', hi ? 'दस्तावेज नाम और रेफरेंस सेव करें' : 'Save document names and references', Icons.folder_outlined, const Color(0xFF7C3AED)),
      (hi ? 'वारंटी और आफ्टर-सेल्स' : 'Warranty & After-Sales', hi ? 'वारंटी और सर्विस फॉलोअप ट्रैक करें' : 'Track warranties and service follow-ups', Icons.verified_outlined, const Color(0xFFD18A18)),
      (hi ? 'ऑनलाइन ऑर्डर मैनेजर' : 'Online Order Manager', hi ? 'ऑर्डर से डिलीवरी तक स्थिति ट्रैक करें' : 'Track orders from confirmation to delivery', Icons.shopping_cart_checkout, const Color(0xFF2563A6)),
      (hi ? 'डिलीवरी ट्रैकर' : 'Delivery Tracker', hi ? 'कूरियर और ट्रैकिंग अपडेट सेव करें' : 'Save courier and tracking updates', Icons.local_shipping_outlined, const Color(0xFF16865A)),
      (hi ? 'रिटर्न और रिफंड मैनेजर' : 'Returns & Refunds Manager', hi ? 'रिटर्न रिक्वेस्ट और रिफंड स्थिति' : 'Track return requests and refund status', Icons.assignment_return_outlined, const Color(0xFFD18A18)),
      (hi ? 'स्टाफ रोल मैनेजर' : 'Staff Role Manager', hi ? 'कर्मचारी जिम्मेदारी और स्थिति' : 'Track staff roles and work status', Icons.badge_outlined, const Color(0xFF7C3AED)),
      (hi ? 'ग्राहक शिकायत मैनेजर' : 'Customer Complaint Manager', hi ? 'शिकायत और समाधान की स्थिति ट्रैक करें' : 'Track customer issues and resolutions', Icons.support_agent, const Color(0xFFD97706)),
      (hi ? 'मार्केटिंग कैंपेन ट्रैकर' : 'Marketing Campaign Tracker', hi ? 'प्रचार अभियान और बजट रिकॉर्ड करें' : 'Record marketing campaigns and budgets', Icons.campaign_outlined, const Color(0xFF7C3AED)),
      (hi ? 'बिजनेस लक्ष्य और टारगेट' : 'Business Goals & Targets', hi ? 'कारोबार के लक्ष्य और प्रगति' : 'Track business targets and progress', Icons.flag_outlined, const Color(0xFF16865A)),
      (hi ? 'बिजनेस एसेट रजिस्टर' : 'Business Asset Register', hi ? 'उपकरण और संपत्ति का रिकॉर्ड' : 'Register equipment and business assets', Icons.inventory_2_outlined, const Color(0xFF2563A6)),
      (hi ? 'वेंडर कॉन्ट्रैक्ट ट्रैकर' : 'Vendor Contract Tracker', hi ? 'सप्लायर एग्रीमेंट और रिन्यूअल' : 'Track vendor agreements and renewals', Icons.description_outlined, const Color(0xFF0F8294)),
      (hi ? 'रेकरिंग पेमेंट ट्रैकर' : 'Recurring Payment Tracker', hi ? 'बार-बार होने वाले पेमेंट की देय तारीख' : 'Track recurring bills and due dates', Icons.autorenew_rounded, const Color(0xFFD18A18)),
      (hi ? 'सेल्स रिटर्न एनालिसिस' : 'Sales Return Analysis', hi ? 'रिटर्न रिकॉर्ड और स्टेटस का सारांश' : 'Summary of return records and statuses', Icons.assignment_return_outlined, const Color(0xFFD18A18)),
      (hi ? 'सप्लायर परफॉर्मेंस' : 'Supplier Performance Insights', hi ? 'खरीद और भुगतान का सप्लायर-वार सारांश' : 'Supplier-wise purchase and payment summary', Icons.assessment_outlined, const Color(0xFF16865A)),
      (hi ? 'परचेज प्लानिंग असिस्टेंट' : 'Purchase Planning Assistant', hi ? 'कम स्टॉक के आधार पर खरीद सुझाव' : 'Replenishment review based on low stock', Icons.shopping_bag_outlined, const Color(0xFF2563A6)),
      (hi ? 'बिजनेस परफॉर्मेंस डैशबोर्ड' : 'Business Performance Dashboard', hi ? 'बिक्री, खरीद, खर्च और बकाया सारांश' : 'Sales, purchases, expenses and dues summary', Icons.insights_outlined, const Color(0xFF7C3AED)),
      (hi ? 'कस्टमर ड्यू फॉलोअप' : 'Customer Due Follow-up', hi ? '7 दिन से पुराने बकाया इनवॉइस' : 'Outstanding invoices older than 7 days', Icons.notifications_active_outlined, const Color(0xFFD18A18)),
      (hi ? 'डेली कैश समरी' : 'Daily Cash Summary', hi ? 'आज की बिक्री, पेमेंट और खर्च' : 'Today’s sales, payments and expenses', Icons.point_of_sale_outlined, const Color(0xFF16865A)),
      (hi ? 'स्टॉक हेल्थ डैशबोर्ड' : 'Stock Health Dashboard', hi ? 'कम स्टॉक और स्टॉक वैल्यू' : 'Low stock and estimated stock value', Icons.inventory_outlined, const Color(0xFF2563A6)),
      (hi ? 'इनवॉइस कलेक्शन इनसाइट्स' : 'Invoice Collection Insights', hi ? 'प्राप्त और बाकी इनवॉइस राशि' : 'Collected and outstanding invoice amounts', Icons.account_balance_wallet_outlined, const Color(0xFF7C3AED)),
      (hi ? 'परचेज ऑर्डर मैनेजर' : 'Purchase Order Manager', hi ? 'सप्लायर को खरीद ऑर्डर और डिलीवरी ट्रैक करें' : 'Track supplier purchase orders and deliveries', Icons.receipt_long_outlined, const Color(0xFF2563A6)),
      (hi ? 'सप्लायर कोटेशन ट्रैकर' : 'Supplier Quotation Tracker', hi ? 'अलग-अलग सप्लायर की कीमत और शर्तें रिकॉर्ड करें' : 'Record supplier quotes, prices and terms', Icons.compare_arrows_rounded, const Color(0xFF16865A)),
      (hi ? 'सेल्स लीड और CRM' : 'Sales Leads & CRM', hi ? 'नए ग्राहक और फॉलोअप की स्थिति मैनेज करें' : 'Manage prospects and follow-up status', Icons.person_search_outlined, const Color(0xFF7C3AED)),
      (hi ? 'स्टॉक ट्रांसफर लॉग' : 'Stock Transfer Log', hi ? 'गोदाम या दुकान के बीच स्टॉक मूवमेंट रिकॉर्ड करें' : 'Record stock movement between locations', Icons.move_to_inbox_outlined, const Color(0xFFD18A18)),
      (hi ? 'ग्राहक फीडबैक और रिव्यू' : 'Customer Feedback & Reviews', hi ? 'ग्राहक की रेटिंग और सुझाव रिकॉर्ड करें' : 'Record customer ratings and feedback', Icons.rate_review_outlined, const Color(0xFF16865A)),
      (hi ? 'सप्लायर इश्यू ट्रैकर' : 'Supplier Issue Tracker', hi ? 'सप्लायर से जुड़ी समस्याएँ और समाधान ट्रैक करें' : 'Track supplier issues and resolutions', Icons.report_problem_outlined, const Color(0xFFD97706)),
      (hi ? 'स्टाफ शिफ्ट प्लानर' : 'Staff Shift Planner', hi ? 'कर्मचारियों की शिफ्ट और जिम्मेदारी तय करें' : 'Plan staff shifts and responsibilities', Icons.calendar_month_outlined, const Color(0xFF2563A6)),
      (hi ? 'बिजनेस चेकलिस्ट' : 'Business Checklist', hi ? 'रोज़ के जरूरी कामों की सूची बनाएँ' : 'Create and track business checklists', Icons.checklist_outlined, const Color(0xFF7C3AED)),
      (hi ? 'क्लाउड सिंक' : 'Cloud Sync', hi ? 'बिजनेस डेटा का क्लाउड बैकअप और रीस्टोर' : 'Back up and restore business data in the cloud', Icons.cloud_sync_outlined, const Color(0xFF2563A6)),
(hi ? 'मेरे बिजनेस' : 'My Businesses', hi ? 'अलग-अलग कारोबार मैनेज करें' : 'Manage separate businesses', Icons.store_mall_directory_outlined, const Color(0xFF1769C2)),
      (hi ? 'बैकअप और रीस्टोर' : 'Backup & Restore', hi ? 'डेटा सुरक्षित करें और वापस लाएं' : 'Save and restore business data', Icons.backup_outlined, const Color(0xFF2563A6)),
      (hi ? 'ग्राहक लेजर' : 'Customer Ledger', hi ? 'ग्राहक के बिल और बकाया' : 'Customer bills and outstanding balance', Icons.menu_book_outlined, const Color(0xFF16865A)),
      (hi ? 'सप्लायर लेजर' : 'Supplier Ledger', hi ? 'सप्लायर की खरीद का हिसाब' : 'Supplier purchase account', Icons.receipt_long_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस AI सहायक' : 'Business AI Assistant', hi ? 'रिकॉर्ड पर आधारित सुझाव' : 'Insights from saved records', Icons.auto_awesome, const Color(0xFF7C3AED)),
      (hi ? 'AI खर्च समीक्षा' : 'AI Expense Review', hi ? 'खर्च की कैटेगरी का विश्लेषण' : 'Analyze expense categories', Icons.query_stats_outlined, const Color(0xFFD18A18)),
      (hi ? 'बिजनेस ज्ञान केंद्र' : 'Business Knowledge Center', hi ? 'बिजनेस चलाने की उपयोगी जानकारी' : 'Practical business learning', Icons.school_outlined, const Color(0xFF0F8294)),
      (hi ? 'खरीदारी' : 'Purchases', hi ? 'खरीद रिकॉर्ड और ऑर्डर' : 'Purchase records and orders', Icons.shopping_bag_outlined, const Color(0xFF1769C2)),
      (hi ? 'खरीद ऑर्डर' : 'Purchase Orders', hi ? 'सप्लायर को ऑर्डर और प्राप्ति ट्रैक करें' : 'Create supplier orders and track receipts', Icons.assignment_outlined, const Color(0xFF2563A6)),
      (hi ? 'स्टॉक हिस्ट्री' : 'Stock History', hi ? 'स्टॉक में हर बदलाव का रिकॉर्ड' : 'Track every stock change', Icons.swap_vert_circle_outlined, const Color(0xFF0F8294)),
      (hi ? 'सप्लायर' : 'Suppliers', hi ? 'सप्लायर और पेमेंट' : 'Suppliers and payments', Icons.local_shipping_outlined, const Color(0xFF16865A)),
      (hi ? 'बिलिंग' : 'Billing', hi ? 'बिल और इनवॉइस' : 'Bills and invoices', Icons.receipt_long_outlined, const Color(0xFFC66A16)),
      (hi ? 'रिपोर्ट' : 'Reports', hi ? 'बिक्री और खर्च का सार' : 'Sales and expense summaries', Icons.analytics_outlined, const Color(0xFF7445C5)),
      (hi ? 'कर्मचारी' : 'Employees', hi ? 'टीम की जानकारी' : 'Team information', Icons.badge_outlined, const Color(0xFF0F8294)),
      (hi ? 'सैलरी' : 'Salary', hi ? 'वेतन रिकॉर्ड' : 'Salary records', Icons.payments_outlined, const Color(0xFFB45309)),
      (hi ? 'GST और टैक्स' : 'GST & Tax', hi ? 'टैक्स से जुड़ी जानकारी' : 'Tax-related information', Icons.account_balance_outlined, const Color(0xFF475569)),
      (hi ? 'AI Assistant' : 'AI Assistant', hi ? 'बिजनेस के लिए स्मार्ट मदद' : 'Smart help for your business', Icons.auto_awesome, const Color(0xFF7C3AED)),
      (hi ? 'खर्च' : 'Expenses', hi ? 'खर्च और कैटेगरी रिकॉर्ड' : 'Track expenses by category', Icons.money_off_csred_outlined, const Color(0xFFB45309)),
      (hi ? 'बिजनेस प्रोफाइल' : 'Business Profile', hi ? 'नाम, पता, मोबाइल और GSTIN' : 'Name, address, phone and GSTIN', Icons.storefront_outlined, const Color(0xFF2563A6)),
      (hi ? 'सेटिंग्स' : 'Settings', hi ? 'ऐप और बिजनेस सेटिंग्स' : 'App and business settings', Icons.settings_outlined, const Color(0xFF2563A6)),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(alignment: Alignment.centerLeft, child: Text(hi ? 'More सुविधाएँ' : 'More features', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF142B4A)))),
              const SizedBox(height: 5),
              Align(alignment: Alignment.centerLeft, child: Text(hi ? 'अपने कारोबार के सभी टूल एक जगह देखें' : 'Explore business tools in one place', style: const TextStyle(fontSize: 12, color: Color(0xFF718096)))),
              const SizedBox(height: 14),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.55),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final color = item.$4;
                    return Card(
                      margin: EdgeInsets.zero,
                      elevation: 1,
                      shadowColor: color.withOpacity(.12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withOpacity(.12))),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () async {
                          Navigator.pop(sheetContext);
                          final name = item.$1;
                          if (name == (hi ? 'पेमेंट बाकी' : 'Payments Due')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi, dueOnly: true)));
                          } else if (name == (hi ? 'स्मार्ट पेमेंट डैशबोर्ड' : 'Smart Payment Dashboard')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartPaymentDashboardScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट बिजनेस सर्च' : 'Smart Business Search')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartBusinessSearchScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक फॉलो-अप' : 'Customer Follow-up')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerFollowUpScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस हेल्थ स्कोर' : 'Business Health Score')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessHealthScoreScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट स्टॉक अलर्ट' : 'Smart Inventory Alerts')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartInventoryAlertsScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक खरीद इतिहास' : 'Customer Purchase History')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerPurchaseHistoryScreen(hindi: hi)));
                          } else if (name == (hi ? 'कमाई विश्लेषण' : 'Profit Analysis')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfitAnalysisScreen(hindi: hi)));
                          } else if (name == (hi ? 'इनवॉइस बकाया अवधि' : 'Invoice Due Aging')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDueAgingScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर खरीद इतिहास' : 'Supplier Purchase History')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierPurchaseHistoryScreen(hindi: hi)));
                          } else if (name == (hi ? 'खर्च कैटेगरी सारांश' : 'Expense Category Summary')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExpenseCategorySummaryScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्टॉक वैल्यूएशन' : 'Stock Valuation')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => StockValuationScreen(hindi: hi)));
                          } else if (name == (hi ? '7 दिन की बिक्री ट्रेंड' : '7-Day Sales Trend')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalesTrendScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस डेटा चेक' : 'Business Data Check')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessDataCheckScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट रिमाइंडर सेंटर' : 'Smart Reminder Center')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartReminderCenterScreen(hindi: hi)));
                          } else if (name == (hi ? 'कैश फ्लो विश्लेषण' : 'Cash Flow Analysis')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CashFlowAnalysisScreen(hindi: hi)));
                          } else if (name == (hi ? 'कोटेशन मेकर' : 'Quotation Maker')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuotationMakerScreen(hindi: hi)));
                          } else if (name == (hi ? 'टॉप ग्राहक इनसाइट्स' : 'Top Customer Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => TopCustomerInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'दोबारा आने वाले ग्राहक' : 'Repeat Customer Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => RepeatCustomerInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'मासिक तुलना' : 'Monthly Comparison')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => MonthlyComparisonScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्टॉक मूवमेंट इनसाइट्स' : 'Stock Movement Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => StockMovementInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'खरीद ऑर्डर इनसाइट्स' : 'Purchase Order Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => PurchaseOrderInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'कर्मचारी अटेंडेंस इनसाइट्स' : 'Employee Attendance Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmployeeAttendanceInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर पेमेंट इनसाइट्स' : 'Supplier Payment Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierPaymentInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'सैलरी पेमेंट इनसाइट्स' : 'Salary Payment Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SalaryPaymentInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस एक्टिविटी टाइमलाइन' : 'Business Activity Timeline')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessActivityTimelineScreen(hindi: hi)));
                          } else if (name == (hi ? 'प्रोडक्ट परफॉर्मेंस' : 'Product Performance Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductPerformanceInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक बकाया इनसाइट्स' : 'Customer Balance Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerBalanceInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्मार्ट एरर डिटेक्शन' : 'Smart Fraud & Error Detection')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmartFraudErrorDetectionScreen(hindi: hi)));
                          } else if (name == (hi ? 'प्रतिस्पर्धी और मार्केट इनसाइट्स' : 'Competitor & Market Insights')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompetitorMarketInsightsScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI बिक्री अनुमान' : 'AI Sales Forecast')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiSalesForecastScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI ग्राहक वापसी संकेत' : 'AI Customer Win-back')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiCustomerWinbackScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI खर्च असामान्यता' : 'AI Expense Spike Signals')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiExpenseSpikeScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI स्टॉक रीऑर्डर सलाह' : 'AI Stock Reorder Advisor')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiStockReorderScreen(hindi: hi)));
                          } else if (name == (hi ? 'डबल-एंट्री अकाउंटिंग' : 'Double-Entry Accounting')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => AccountingJournalScreen(hindi: hi)));
                           } else if (name == (hi ? 'डिजिटल प्रोडक्ट कैटलॉग' : 'Digital Product Catalog')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => MerchantCatalogScreen(hindi: hi)));
                           } else if (name == (hi ? 'ग्राहक लॉयल्टी इनसाइट्स' : 'Customer Loyalty Insights')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerLoyaltyScreen(hindi: hi)));
                           } else if (name == (hi ? 'ग्राहक सेगमेंट' : 'Customer Segments')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerSegmentsScreen(hindi: hi)));
                           } else if (name == (hi ? 'GST रिकॉर्ड तैयारी चेक' : 'GST Record Readiness Check')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => GstReadinessScreen(hindi: hi)));
                           } else if (name == (hi ? 'बिजनेस टास्क मैनेजर' : 'Business Task Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'task')));
                           } else if (name == (hi ? 'सर्विस और अपॉइंटमेंट' : 'Service & Appointment Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'appointment')));
                           } else if (name == (hi ? 'बिजनेस डॉक्यूमेंट वॉल्ट' : 'Business Document Vault')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'document')));
                           } else if (name == (hi ? 'वारंटी और आफ्टर-सेल्स' : 'Warranty & After-Sales')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'warranty')));
                           } else if (name == (hi ? 'ऑनलाइन ऑर्डर मैनेजर' : 'Online Order Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'order')));
                           } else if (name == (hi ? 'डिलीवरी ट्रैकर' : 'Delivery Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'delivery')));
                           } else if (name == (hi ? 'रिटर्न और रिफंड मैनेजर' : 'Returns & Refunds Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'return')));
                           } else if (name == (hi ? 'स्टाफ रोल मैनेजर' : 'Staff Role Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'staffrole')));
                           } else if (name == (hi ? 'ग्राहक शिकायत मैनेजर' : 'Customer Complaint Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'complaint')));
                           } else if (name == (hi ? 'मार्केटिंग कैंपेन ट्रैकर' : 'Marketing Campaign Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'campaign')));
                           } else if (name == (hi ? 'बिजनेस लक्ष्य और टारगेट' : 'Business Goals & Targets')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'goal')));
                           } else if (name == (hi ? 'बिजनेस एसेट रजिस्टर' : 'Business Asset Register')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'asset')));
                           } else if (name == (hi ? 'वेंडर कॉन्ट्रैक्ट ट्रैकर' : 'Vendor Contract Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'contract')));
                           } else if (name == (hi ? 'रेकरिंग पेमेंट ट्रैकर' : 'Recurring Payment Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'recurring')));
                           } else if (name == (hi ? 'परचेज ऑर्डर मैनेजर' : 'Purchase Order Manager')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'purchaseorder')));
                           } else if (name == (hi ? 'सप्लायर कोटेशन ट्रैकर' : 'Supplier Quotation Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'supplierquote')));
                           } else if (name == (hi ? 'सेल्स लीड और CRM' : 'Sales Leads & CRM')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'lead')));
                           } else if (name == (hi ? 'स्टॉक ट्रांसफर लॉग' : 'Stock Transfer Log')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'stocktransfer')));
                           } else if (name == (hi ? 'ग्राहक फीडबैक और रिव्यू' : 'Customer Feedback & Reviews')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'feedback')));
                           } else if (name == (hi ? 'सप्लायर इश्यू ट्रैकर' : 'Supplier Issue Tracker')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'supplierissue')));
                           } else if (name == (hi ? 'स्टाफ शिफ्ट प्लानर' : 'Staff Shift Planner')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'shift')));
                           } else if (name == (hi ? 'बिजनेस चेकलिस्ट' : 'Business Checklist')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessRecordsScreen(hindi: hi, type: 'checklist')));
                           } else if (name == (hi ? 'सेल्स रिटर्न एनालिसिस' : 'Sales Return Analysis')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'returns')));
                           } else if (name == (hi ? 'सप्लायर परफॉर्मेंस' : 'Supplier Performance Insights')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'supplier')));
                           } else if (name == (hi ? 'परचेज प्लानिंग असिस्टेंट' : 'Purchase Planning Assistant')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'planning')));
                           } else if (name == (hi ? 'बिजनेस परफॉर्मेंस डैशबोर्ड' : 'Business Performance Dashboard')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'performance')));
                           } else if (name == (hi ? 'कस्टमर ड्यू फॉलोअप' : 'Customer Due Follow-up')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'followup')));
                           } else if (name == (hi ? 'डेली कैश समरी' : 'Daily Cash Summary')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'cashday')));
                           } else if (name == (hi ? 'स्टॉक हेल्थ डैशबोर्ड' : 'Stock Health Dashboard')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'stockhealth')));
                           } else if (name == (hi ? 'इनवॉइस कलेक्शन इनसाइट्स' : 'Invoice Collection Insights')) {
                             Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessInsightsScreen(hindi: hi, kind: 'collection')));
                           } else if (name == (hi ? 'क्लाउड सिंक' : 'Cloud Sync')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CloudSyncScreen(hindi: hi)));
                          } else if (name == (hi ? 'मेरे बिजनेस' : 'My Businesses')) {
                            final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => BusinessManagerScreen(hindi: hi)));
                            if (changed == true && mounted) setState(() {});
                          } else if (name == (hi ? 'बैकअप और रीस्टोर' : 'Backup & Restore')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessBackupScreen(hindi: hi)));
                          } else if (name == (hi ? 'ग्राहक लेजर' : 'Customer Ledger')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerLedgerScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर लेजर' : 'Supplier Ledger')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplierLedgerScreen(hindi: hi)));
                          } else if (name == (hi ? 'AI खर्च समीक्षा' : 'AI Expense Review')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiExpenseReviewScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस AI सहायक' : 'Business AI Assistant')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessAssistantScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस ज्ञान केंद्र' : 'Business Knowledge Center')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessKnowledgeScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिलिंग' : 'Billing')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi)));
                          } else if (name == (hi ? 'रिपोर्ट' : 'Reports')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessReportsScreen(hindi: hi)));
                          } else if (name == (hi ? 'खरीद ऑर्डर' : 'Purchase Orders')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => PurchaseOrdersScreen(hindi: hi)));
                          } else if (name == (hi ? 'स्टॉक हिस्ट्री' : 'Stock History')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => StockMovementScreen(hindi: hi)));
                          } else if (name == (hi ? 'सप्लायर' : 'Suppliers')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SuppliersScreen(hindi: hi)));
                          } else if (name == (hi ? 'खरीदारी' : 'Purchases')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LedgerScreen(hindi: hi, mode: 'purchase')));
                          } else if (name == (hi ? 'खर्च' : 'Expenses')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LedgerScreen(hindi: hi, mode: 'expense')));
                          } else if (name == (hi ? 'कर्मचारी' : 'Employees') || name == (hi ? 'सैलरी' : 'Salary')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmployeeManagementScreen(hindi: hi)));
                          } else if (name == (hi ? 'सेटिंग्स' : 'Settings')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessSettingsHubScreen(hindi: hi)));
                          } else if (name == (hi ? 'डेटा एक्सपोर्ट सेंटर' : 'Data Export Center')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessExportCenterScreen(hindi: hi)));
                          } else if (name == (hi ? 'लॉगिन एक्टिविटी' : 'Login Activity')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LoginActivityScreen(hindi: hi)));
                          } else if (name == (hi ? 'टीम रोल और परमिशन सेटअप' : 'Team Roles & Permission Setup')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => TeamAccessSetupScreen(hindi: hi)));
                          } else if (name == (hi ? 'बिजनेस प्रोफाइल' : 'Business Profile')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => BusinessProfileScreen(hindi: hi)));
                          } else {
                            _notice('${item.$1} — ' + (hi ? 'यह सेक्शन अगले अपडेट में काम करेगा।' : 'This section will be enabled in a future update.'));
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withOpacity(.10), borderRadius: BorderRadius.circular(12)), child: Icon(item.$3, color: color, size: 21)),
                            const Spacer(),
                            Text(item.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF183452))),
                            const SizedBox(height: 3),
                            Text(item.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Color(0xFF718096))),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _notice(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
