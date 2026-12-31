import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await BusinessDatabase.instance.open();
  runApp(const BharatBusinessSaathiApp());
}

class BusinessDatabase {
  BusinessDatabase._();
  static final instance = BusinessDatabase._();
  Database? _database;

  Future<void> open() async {
    if (_database != null) return;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, 'bharat_business_saathi.db'),
      version: 12,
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
        await db.execute('CREATE TABLE invoices (id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_no TEXT NOT NULL, customer TEXT NOT NULL, description TEXT NOT NULL, amount REAL NOT NULL, paid REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL, discount REAL NOT NULL DEFAULT 0, tax_rate REAL NOT NULL DEFAULT 0, tax_amount REAL NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE supplier_payments (id INTEGER PRIMARY KEY AUTOINCREMENT, supplier TEXT NOT NULL, amount REAL NOT NULL, note TEXT, paid_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE purchase_orders (id INTEGER PRIMARY KEY AUTOINCREMENT, order_no TEXT NOT NULL, supplier TEXT NOT NULL, item_name TEXT NOT NULL, quantity INTEGER NOT NULL, received_qty INTEGER NOT NULL DEFAULT 0, rate REAL NOT NULL, status TEXT NOT NULL, notes TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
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
        if (oldVersion < 12) {
          await db.execute('ALTER TABLE transactions ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0');
          await db.execute('CREATE TABLE IF NOT EXISTS transaction_audit (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER NOT NULL, action TEXT NOT NULL, old_title TEXT, new_title TEXT, old_amount REAL, new_amount REAL, old_phone TEXT, new_phone TEXT, reason TEXT, changed_at TEXT NOT NULL)');
        }
      },
    );
  }

  Future<int> addCustomer(String name, String phone) async {
    return _database!.insert('customers', {'name': name.trim(), 'phone': phone.trim(), 'balance': 0});
  }

  Future<List<Map<String, Object?>>> getCustomers() async {
    return _database!.query('customers', orderBy: 'name COLLATE NOCASE ASC');
  }

  Future<int> addTransaction(String title, double amount, String kind, {String phone = ''}) async {
    return _database!.insert('transactions', {
      'title': title.trim(),
      'amount': amount,
      'kind': kind,
      'phone': phone.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getTransactions({String? kind}) async {
    if (kind == null) return _database!.query('transactions', where: 'is_deleted = 0', orderBy: 'created_at DESC');
    return _database!.query('transactions', where: 'kind = ? AND is_deleted = 0', whereArgs: [kind], orderBy: 'created_at DESC');
  }

  Future<int> updateTransaction(int id, String title, double amount, String phone) async {
    return _database!.transaction((txn) async {
      final rows = await txn.query('transactions', where: 'id = ? AND is_deleted = 0', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final old = rows.first;
      await txn.insert('transaction_audit', {'transaction_id': id, 'action': 'EDIT', 'old_title': old['title'], 'new_title': title.trim(), 'old_amount': old['amount'], 'new_amount': amount, 'old_phone': old['phone'], 'new_phone': phone.trim(), 'reason': 'Record edited', 'changed_at': DateTime.now().toIso8601String()});
      return txn.update('transactions', {'title': title.trim(), 'amount': amount, 'phone': phone.trim()}, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> softDeleteTransaction(int id, String reason) async {
    return _database!.transaction((txn) async {
      final rows = await txn.query('transactions', where: 'id = ? AND is_deleted = 0', whereArgs: [id], limit: 1);
      if (rows.isEmpty) return 0;
      final old = rows.first;
      await txn.insert('transaction_audit', {'transaction_id': id, 'action': 'DELETE', 'old_title': old['title'], 'old_amount': old['amount'], 'old_phone': old['phone'], 'reason': reason.trim(), 'changed_at': DateTime.now().toIso8601String()});
      return txn.update('transactions', {'is_deleted': 1}, where: 'id = ?', whereArgs: [id]);
    });
  }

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
  Future<int> addInvoice(String invoiceNo, String customer, String description, double amount, double paid, {double discount = 0, double taxRate = 0, double taxAmount = 0}) async {
    final id = await _database!.insert('invoices', {'invoice_no': invoiceNo.trim(), 'customer': customer.trim(), 'description': description.trim(), 'amount': amount, 'paid': paid, 'discount': discount, 'tax_rate': taxRate, 'tax_amount': taxAmount, 'created_at': DateTime.now().toIso8601String()});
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
}

class BharatBusinessSaathiApp extends StatefulWidget {
  const BharatBusinessSaathiApp({super.key});
  @override
  State<BharatBusinessSaathiApp> createState() => _BharatBusinessSaathiAppState();
}

class _BharatBusinessSaathiAppState extends State<BharatBusinessSaathiApp> {
  bool hindi = true;
  ThemeMode themeMode = ThemeMode.light;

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
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark),
        cardTheme: CardThemeData(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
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

  Future<void> _sendOtp() async {
    final raw = input.text.trim();
    if (raw.isEmpty) {
      setState(() => errorText = widget.hindi ? 'मोबाइल नंबर भरें।' : 'Enter your mobile number.');
      return;
    }
    final phone = raw.startsWith('+') ? raw : '+91$raw';
    setState(() { busy = true; errorText = null; });
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      forceResendingToken: resendToken,
      verificationCompleted: (credential) async {
        try {
          await FirebaseAuth.instance.signInWithCredential(credential);
          if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DashboardScreen(hindi: widget.hindi)));
        } catch (e) {
          if (mounted) setState(() => errorText = e.toString());
        }
      },
      verificationFailed: (e) {
        if (mounted) setState(() { busy = false; errorText = e.message ?? e.code; });
      },
      codeSent: (id, token) {
        if (mounted) setState(() { verificationId = id; resendToken = token; codeSent = true; busy = false; });
      },
      codeAutoRetrievalTimeout: (id) {
        verificationId = id;
        if (mounted) setState(() => busy = false);
      },
    );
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
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: hi ? 'विवरण / व्यक्ति का नाम' : 'Description / Person name')),
        TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर (वैकल्पिक)' : 'Mobile number (optional)', hintText: '10 digit number', prefixIcon: const Icon(Icons.phone_outlined))),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'रकम (₹)' : 'Amount (₹)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final digits = phone.text.trim();
          final validPhone = digits.isEmpty || (digits.length == 10 && int.tryParse(digits) != null);
          if (title.text.trim().isEmpty || (double.tryParse(amount.text.trim()) ?? 0) <= 0 || !validPhone) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    final value = double.tryParse(amount.text.trim()) ?? 0;
    if (saved == true && value > 0 && title.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addTransaction(title.text, value, kind, phone: phone.text.trim());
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
                    trailing: Text('${outgoing ? '−' : '+'}₹${amount.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: outgoing ? Colors.red : Colors.green)),
                    onTap: saleMode ? null : () async { await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PaymentDetailScreen(hindi: hi, entry: row))); reload(); },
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
  final bool hindi;
  final Map<String, Object?> entry;
  const PaymentDetailScreen({super.key, required this.hindi, required this.entry});
  @override
  State<PaymentDetailScreen> createState() => _PaymentDetailScreenState();
}

class _PaymentDetailScreenState extends State<PaymentDetailScreen> {
  late Map<String, Object?> entry;
  late Future<List<Map<String, Object?>>> audit;
  @override
  void initState() {
    super.initState();
    entry = Map<String, Object?>.from(widget.entry);
    audit = BusinessDatabase.instance.getTransactionAudit((entry['id'] as num).toInt());
  }

  Future<void> editPayment() async {
    final title = TextEditingController(text: entry['title'] as String? ?? '');
    final phone = TextEditingController(text: entry['phone'] as String? ?? '');
    final amount = TextEditingController(text: (entry['amount'] as num).toString());
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'पेमेंट बदलें' : 'Edit payment'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: InputDecoration(labelText: hi ? 'व्यक्ति का नाम / विवरण' : 'Person / description')),
        TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: InputDecoration(labelText: hi ? 'मोबाइल नंबर' : 'Mobile number')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'रकम (₹)' : 'Amount (₹)')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          final digits = phone.text.trim();
          if (title.text.trim().isEmpty || (double.tryParse(amount.text.trim()) ?? 0) <= 0 || (digits.isNotEmpty && (digits.length != 10 || int.tryParse(digits) == null))) return;
          Navigator.pop(ctx, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    if (saved == true) {
      final value = double.parse(amount.text.trim());
      await BusinessDatabase.instance.updateTransaction((entry['id'] as num).toInt(), title.text, value, phone.text);
      if (!mounted) return;
      setState(() {
        entry['title'] = title.text.trim();
        entry['amount'] = value;
        entry['phone'] = phone.text.trim();
        audit = BusinessDatabase.instance.getTransactionAudit((entry['id'] as num).toInt());
      });
    }
    title.dispose(); phone.dispose(); amount.dispose();
  }

  Future<void> deletePayment() async {
    final reason = TextEditingController();
    final hi = widget.hindi;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hi ? 'पेमेंट हटाएँ?' : 'Delete payment?'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(hi ? 'यह रिकॉर्ड सामान्य हिस्ट्री से हटेगा, लेकिन Audit History में सुरक्षित रहेगा।' : 'This record will be hidden from the normal list but preserved in audit history.'),
        const SizedBox(height: 12),
        TextField(controller: reason, decoration: InputDecoration(labelText: hi ? 'हटाने का कारण' : 'Reason for deletion')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () { if (reason.text.trim().isEmpty) return; Navigator.pop(ctx, true); }, style: FilledButton.styleFrom(backgroundColor: Colors.red), child: Text(hi ? 'हटाएँ' : 'Delete')),
      ],
    ));
    if (confirmed == true) {
      await BusinessDatabase.instance.softDeleteTransaction((entry['id'] as num).toInt(), reason.text);
      if (mounted) Navigator.pop(context);
    }
    reason.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    final outgoing = entry['kind'] == 'payment_out';
    final created = (entry['created_at'] as String).replaceFirst('T', ' ').split('.').first;
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'पेमेंट विवरण' : 'Payment details')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry['title'] as String, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('\${outgoing ? '−' : '+'}₹\${(entry['amount'] as num).toStringAsFixed(2)}', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: outgoing ? Colors.red : Colors.green)),
          const SizedBox(height: 12),
          if ((entry['phone'] as String?)?.isNotEmpty == true) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_outlined), title: Text(entry['phone'] as String)),
          ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.calendar_today_outlined), title: Text(created)),
          ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.swap_horiz), title: Text(outgoing ? (hi ? 'पेमेंट किया' : 'Payment made') : (hi ? 'पैसे मिले' : 'Money received'))),
        ]))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: editPayment, icon: const Icon(Icons.edit_outlined), label: Text(hi ? 'Edit' : 'Edit'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: deletePayment, icon: const Icon(Icons.delete_outline, color: Colors.red), label: Text(hi ? 'Delete' : 'Delete', style: const TextStyle(color: Colors.red)))),
        ]),
        const SizedBox(height: 22),
        Text(hi ? 'बदलाव की हिस्ट्री' : 'Change history', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, Object?>>>(future: audit, builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final logs = snapshot.data ?? [];
          if (logs.isEmpty) return Text(hi ? 'अभी तक कोई बदलाव नहीं हुआ।' : 'No changes recorded yet.', style: const TextStyle(color: Colors.grey));
          return Column(children: logs.map((log) {
            final action = log['action'] as String;
            final when = (log['changed_at'] as String).replaceFirst('T', ' ').split('.').first;
            final oldAmount = log['old_amount'];
            final newAmount = log['new_amount'];
            return Card(child: ListTile(
              leading: Icon(action == 'DELETE' ? Icons.delete_outline : Icons.edit_outlined, color: action == 'DELETE' ? Colors.red : Colors.blue),
              title: Text(action == 'DELETE' ? (hi ? 'रिकॉर्ड हटाया गया' : 'Record deleted') : (hi ? 'रिकॉर्ड बदला गया' : 'Record edited')),
              subtitle: Text([
                if (oldAmount != null) '₹$oldAmount → \${newAmount == null ? '—' : '₹$newAmount'}',
                if ((log['old_title'] as String?) != (log['new_title'] as String?)) '\${log['old_title']} → \${log['new_title'] ?? '—'}',
                if ((log['reason'] as String?)?.isNotEmpty == true) '\${hi ? 'कारण' : 'Reason'}: \${log['reason']}',
                when,
              ].join('\n')),
            ));
          }).toList());
        }),
      ]),
    );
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
        const SizedBox(height: 10), TextField(controller: type, decoration: InputDecoration(labelText: hi ? 'बिजनेस का प्रकार' : 'Business type', prefixIcon: const Icon(Icons.category_outlined))),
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
    final desc = TextEditingController();
    final amount = TextEditingController();
    final paid = TextEditingController(text: '0');
    final discount = TextEditingController(text: '0');
    final tax = TextEditingController(text: '0');
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(hi ? 'नया इनवॉइस' : 'New invoice'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: no, decoration: InputDecoration(labelText: hi ? 'इनवॉइस नंबर' : 'Invoice number')),
        TextField(controller: customer, decoration: InputDecoration(labelText: hi ? 'ग्राहक का नाम' : 'Customer name')),
        TextField(controller: desc, decoration: InputDecoration(labelText: hi ? 'विवरण / आइटम' : 'Description / item')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'आइटम राशि (टैक्स से पहले) ₹' : 'Subtotal before tax ₹')),
        TextField(controller: discount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'डिस्काउंट %' : 'Discount %')),
        TextField(controller: tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'GST / टैक्स %' : 'GST / tax %')),
        TextField(controller: paid, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'प्राप्त राशि ₹' : 'Amount received ₹')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final base = double.tryParse(amount.text) ?? 0, received = double.tryParse(paid.text) ?? 0, disc = double.tryParse(discount.text) ?? -1, rate = double.tryParse(tax.text) ?? -1;
        final taxable = base * (1 - disc / 100), total = taxable * (1 + rate / 100);
        if (no.text.trim().isEmpty || customer.text.trim().isEmpty || desc.text.trim().isEmpty || base <= 0 || disc < 0 || disc > 100 || rate < 0 || rate > 100 || received < 0 || received > total) return;
        Navigator.pop(d, true);
      }, child: Text(hi ? 'सेव करें' : 'Save'))],
    ));
    if (ok == true) {
      final base = double.parse(amount.text), disc = double.parse(discount.text), rate = double.parse(tax.text);
      final taxable = base * (1 - disc / 100), taxAmount = taxable * rate / 100, total = taxable + taxAmount;
      await BusinessDatabase.instance.addInvoice(no.text, customer.text, desc.text, total, double.parse(paid.text), discount: base * disc / 100, taxRate: rate, taxAmount: taxAmount);
      if (mounted) setState(reload);
    }
    no.dispose(); customer.dispose(); desc.dispose(); amount.dispose(); paid.dispose(); discount.dispose(); tax.dispose();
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
            ));
          }),
        ]);
      }),
    );
  }
  Widget _sum(String label, double value) => Column(children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)), const SizedBox(height: 4), Text('₹${value.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]);
}

class BusinessReportsScreen extends StatelessWidget {
  final bool hindi;
  const BusinessReportsScreen({super.key, required this.hindi});
  Future<String> _csv() async {
    final db = BusinessDatabase.instance;
    final invoices = await db.getInvoices();
    final tx = await db.getTransactions();
    final purchases = await db.getPurchases();
    final expenses = await db.getExpenses();
    final b = StringBuffer('Type,Reference,Description,Amount,Received,Date\n');
    for (final r in invoices) { b.writeln('Invoice,"${r['invoice_no']}","${r['customer']} - ${r['description']}",${r['amount']},${r['paid']},"${r['created_at']}"'); }
    for (final r in tx) { b.writeln('Transaction,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
    for (final r in purchases) { b.writeln('Purchase,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
    for (final r in expenses) { b.writeln('Expense,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
    return b.toString();
  }
  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'बिजनेस रिपोर्ट' : 'Business reports')), body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getPurchases(), BusinessDatabase.instance.getExpenses(), BusinessDatabase.instance.getInvoices()]),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final tx = snap.data![0] as List<Map<String,Object?>>, purchases = snap.data![1] as List<Map<String,Object?>>, expenses = snap.data![2] as List<Map<String,Object?>>, invoices = snap.data![3] as List<Map<String,Object?>>;
        double sum(List<Map<String,Object?>> rows, String key) => rows.fold(0, (v,r) => v + ((r[key] as num?)?.toDouble() ?? 0));
        final sales = sum(tx.where((r) => r['kind'] == 'sale').toList(), 'amount');
        final payments = sum(tx.where((r) => r['kind'] == 'payment').toList(), 'amount');
        final purchaseTotal = sum(purchases, 'amount'), expenseTotal = sum(expenses, 'amount');
        final billed = sum(invoices, 'amount'), due = invoices.fold<double>(0, (v,r) => v + ((r['amount'] as num).toDouble() - (r['paid'] as num).toDouble()));
        return ListView(padding: const EdgeInsets.all(16), children: [
          Text(hi ? 'आपके सेव किए गए रिकॉर्ड का सार' : 'Summary of your saved records', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 12),
          _report(hi ? 'बिक्री' : 'Sales', sales), _report(hi ? 'पेमेंट रिकॉर्ड' : 'Payment records', payments),
          _report(hi ? 'खरीद' : 'Purchases', purchaseTotal), _report(hi ? 'खर्च' : 'Expenses', expenseTotal),
          _report(hi ? 'कुल इनवॉइस' : 'Total invoiced', billed), _report(hi ? 'इनवॉइस बकाया' : 'Invoice due', due),
          const SizedBox(height: 12),
          Card(child: ListTile(leading: const Icon(Icons.file_download_outlined), title: Text(hi ? 'CSV डेटा एक्सपोर्ट' : 'Export data as CSV'), subtitle: Text(hi ? 'रिकॉर्ड कॉपी करके शीट में सेव करें' : 'Copy records and save in a spreadsheet'), onTap: () async {
            final data = await _csv();
            if (!context.mounted) return;
            await showDialog<void>(context: context, builder: (d) => AlertDialog(title: Text(hi ? 'CSV डेटा तैयार है' : 'CSV data ready'), content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: SelectableText(data, style: const TextStyle(fontSize: 11)))), actions: [
              TextButton(onPressed: () { Navigator.pop(d); }, child: Text(hi ? 'बंद करें' : 'Close')),
              FilledButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: data)); Navigator.pop(d); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hi ? 'CSV कॉपी हो गया' : 'CSV copied'))); }, icon: const Icon(Icons.copy), label: Text(hi ? 'कॉपी करें' : 'Copy')),
            ]));
          })),
        ]);
      },
    ));
  }
  Widget _report(String label, double value) => Card(child: ListTile(leading: const Icon(Icons.analytics_outlined, color: Color(0xFF1769C2)), title: Text(label), trailing: Text('₹${value.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800))));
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

class DashboardScreen extends StatefulWidget {
  final bool hindi;
  const DashboardScreen({super.key, required this.hindi});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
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
          IconButton(tooltip: hi ? 'खोजें' : 'Search', onPressed: () => _notice(hi ? 'Smart Search अगले चरण में जोड़ा जाएगा।' : 'Smart Search is planned for a later phase.'), icon: const Icon(Icons.search)),
          IconButton(tooltip: hi ? 'सूचनाएँ' : 'Notifications', onPressed: () => _notice(hi ? 'अभी कोई नई सूचना नहीं है।' : 'No new notifications.'), icon: const Icon(Icons.notifications_none)),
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
      (hi ? 'बिजनेस AI सहायक' : 'Business AI Assistant', hi ? 'रिकॉर्ड पर आधारित सुझाव' : 'Insights from saved records', Icons.auto_awesome, const Color(0xFF7C3AED)),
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
                        onTap: () {
                          Navigator.pop(sheetContext);
                          final name = item.$1;
                          if (name == (hi ? 'पेमेंट बाकी' : 'Payments Due')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi, dueOnly: true)));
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
).hasMatch(digits))) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    final value = double.tryParse(amount.text.trim()) ?? 0;
    if (saved == true && value > 0 && title.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addTransaction(title.text, value, kind, phone: phone.text.trim());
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
                    subtitle: Text((row['created_at'] as String).replaceFirst('T', ' ').split('.').first),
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
        const SizedBox(height: 10), TextField(controller: type, decoration: InputDecoration(labelText: hi ? 'बिजनेस का प्रकार' : 'Business type', prefixIcon: const Icon(Icons.category_outlined))),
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
    final desc = TextEditingController();
    final amount = TextEditingController();
    final paid = TextEditingController(text: '0');
    final discount = TextEditingController(text: '0');
    final tax = TextEditingController(text: '0');
    final hi = widget.hindi;
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
      title: Text(hi ? 'नया इनवॉइस' : 'New invoice'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: no, decoration: InputDecoration(labelText: hi ? 'इनवॉइस नंबर' : 'Invoice number')),
        TextField(controller: customer, decoration: InputDecoration(labelText: hi ? 'ग्राहक का नाम' : 'Customer name')),
        TextField(controller: desc, decoration: InputDecoration(labelText: hi ? 'विवरण / आइटम' : 'Description / item')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'आइटम राशि (टैक्स से पहले) ₹' : 'Subtotal before tax ₹')),
        TextField(controller: discount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'डिस्काउंट %' : 'Discount %')),
        TextField(controller: tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'GST / टैक्स %' : 'GST / tax %')),
        TextField(controller: paid, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'प्राप्त राशि ₹' : 'Amount received ₹')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text(hi ? 'रद्द' : 'Cancel')), FilledButton(onPressed: () {
        final base = double.tryParse(amount.text) ?? 0, received = double.tryParse(paid.text) ?? 0, disc = double.tryParse(discount.text) ?? -1, rate = double.tryParse(tax.text) ?? -1;
        final taxable = base * (1 - disc / 100), total = taxable * (1 + rate / 100);
        if (no.text.trim().isEmpty || customer.text.trim().isEmpty || desc.text.trim().isEmpty || base <= 0 || disc < 0 || disc > 100 || rate < 0 || rate > 100 || received < 0 || received > total) return;
        Navigator.pop(d, true);
      }, child: Text(hi ? 'सेव करें' : 'Save'))],
    ));
    if (ok == true) {
      final base = double.parse(amount.text), disc = double.parse(discount.text), rate = double.parse(tax.text);
      final taxable = base * (1 - disc / 100), taxAmount = taxable * rate / 100, total = taxable + taxAmount;
      await BusinessDatabase.instance.addInvoice(no.text, customer.text, desc.text, total, double.parse(paid.text), discount: base * disc / 100, taxRate: rate, taxAmount: taxAmount);
      if (mounted) setState(reload);
    }
    no.dispose(); customer.dispose(); desc.dispose(); amount.dispose(); paid.dispose(); discount.dispose(); tax.dispose();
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
            ));
          }),
        ]);
      }),
    );
  }
  Widget _sum(String label, double value) => Column(children: [Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)), const SizedBox(height: 4), Text('₹${value.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))]);
}

class BusinessReportsScreen extends StatelessWidget {
  final bool hindi;
  const BusinessReportsScreen({super.key, required this.hindi});
  Future<String> _csv() async {
    final db = BusinessDatabase.instance;
    final invoices = await db.getInvoices();
    final tx = await db.getTransactions();
    final purchases = await db.getPurchases();
    final expenses = await db.getExpenses();
    final b = StringBuffer('Type,Reference,Description,Amount,Received,Date\n');
    for (final r in invoices) { b.writeln('Invoice,"${r['invoice_no']}","${r['customer']} - ${r['description']}",${r['amount']},${r['paid']},"${r['created_at']}"'); }
    for (final r in tx) { b.writeln('Transaction,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
    for (final r in purchases) { b.writeln('Purchase,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
    for (final r in expenses) { b.writeln('Expense,"","${r['title']}",${r['amount']},,"${r['created_at']}"'); }
    return b.toString();
  }
  @override
  Widget build(BuildContext context) {
    final hi = hindi;
    return Scaffold(appBar: AppBar(title: Text(hi ? 'बिजनेस रिपोर्ट' : 'Business reports')), body: FutureBuilder<List<dynamic>>(
      future: Future.wait([BusinessDatabase.instance.getTransactions(), BusinessDatabase.instance.getPurchases(), BusinessDatabase.instance.getExpenses(), BusinessDatabase.instance.getInvoices()]),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final tx = snap.data![0] as List<Map<String,Object?>>, purchases = snap.data![1] as List<Map<String,Object?>>, expenses = snap.data![2] as List<Map<String,Object?>>, invoices = snap.data![3] as List<Map<String,Object?>>;
        double sum(List<Map<String,Object?>> rows, String key) => rows.fold(0, (v,r) => v + ((r[key] as num?)?.toDouble() ?? 0));
        final sales = sum(tx.where((r) => r['kind'] == 'sale').toList(), 'amount');
        final payments = sum(tx.where((r) => r['kind'] == 'payment').toList(), 'amount');
        final purchaseTotal = sum(purchases, 'amount'), expenseTotal = sum(expenses, 'amount');
        final billed = sum(invoices, 'amount'), due = invoices.fold<double>(0, (v,r) => v + ((r['amount'] as num).toDouble() - (r['paid'] as num).toDouble()));
        return ListView(padding: const EdgeInsets.all(16), children: [
          Text(hi ? 'आपके सेव किए गए रिकॉर्ड का सार' : 'Summary of your saved records', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 12),
          _report(hi ? 'बिक्री' : 'Sales', sales), _report(hi ? 'पेमेंट रिकॉर्ड' : 'Payment records', payments),
          _report(hi ? 'खरीद' : 'Purchases', purchaseTotal), _report(hi ? 'खर्च' : 'Expenses', expenseTotal),
          _report(hi ? 'कुल इनवॉइस' : 'Total invoiced', billed), _report(hi ? 'इनवॉइस बकाया' : 'Invoice due', due),
          const SizedBox(height: 12),
          Card(child: ListTile(leading: const Icon(Icons.file_download_outlined), title: Text(hi ? 'CSV डेटा एक्सपोर्ट' : 'Export data as CSV'), subtitle: Text(hi ? 'रिकॉर्ड कॉपी करके शीट में सेव करें' : 'Copy records and save in a spreadsheet'), onTap: () async {
            final data = await _csv();
            if (!context.mounted) return;
            await showDialog<void>(context: context, builder: (d) => AlertDialog(title: Text(hi ? 'CSV डेटा तैयार है' : 'CSV data ready'), content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: SelectableText(data, style: const TextStyle(fontSize: 11)))), actions: [
              TextButton(onPressed: () { Navigator.pop(d); }, child: Text(hi ? 'बंद करें' : 'Close')),
              FilledButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: data)); Navigator.pop(d); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hi ? 'CSV कॉपी हो गया' : 'CSV copied'))); }, icon: const Icon(Icons.copy), label: Text(hi ? 'कॉपी करें' : 'Copy')),
            ]));
          })),
        ]);
      },
    ));
  }
  Widget _report(String label, double value) => Card(child: ListTile(leading: const Icon(Icons.analytics_outlined, color: Color(0xFF1769C2)), title: Text(label), trailing: Text('₹${value.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800))));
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

class DashboardScreen extends StatefulWidget {
  final bool hindi;
  const DashboardScreen({super.key, required this.hindi});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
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
          IconButton(tooltip: hi ? 'खोजें' : 'Search', onPressed: () => _notice(hi ? 'Smart Search अगले चरण में जोड़ा जाएगा।' : 'Smart Search is planned for a later phase.'), icon: const Icon(Icons.search)),
          IconButton(tooltip: hi ? 'सूचनाएँ' : 'Notifications', onPressed: () => _notice(hi ? 'अभी कोई नई सूचना नहीं है।' : 'No new notifications.'), icon: const Icon(Icons.notifications_none)),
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
      (hi ? 'बिजनेस AI सहायक' : 'Business AI Assistant', hi ? 'रिकॉर्ड पर आधारित सुझाव' : 'Insights from saved records', Icons.auto_awesome, const Color(0xFF7C3AED)),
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
                        onTap: () {
                          Navigator.pop(sheetContext);
                          final name = item.$1;
                          if (name == (hi ? 'पेमेंट बाकी' : 'Payments Due')) {
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceCenterScreen(hindi: hi, dueOnly: true)));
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
