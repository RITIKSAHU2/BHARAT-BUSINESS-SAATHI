import 'package:flutter/material.dart';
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
      version: 2,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE businesses (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, business_type TEXT, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE customers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, balance REAL NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount REAL NOT NULL, kind TEXT NOT NULL, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, quantity INTEGER NOT NULL DEFAULT 0, price REAL NOT NULL DEFAULT 0)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('CREATE TABLE businesses (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, business_type TEXT, created_at TEXT NOT NULL)');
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

  Future<int> addTransaction(String title, double amount, String kind) async {
    return _database!.insert('transactions', {
      'title': title.trim(),
      'amount': amount,
      'kind': kind,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> getTransactions({String? kind}) async {
    if (kind == null) {
      return _database!.query('transactions', orderBy: 'created_at DESC');
    }
    return _database!.query('transactions', where: 'kind = ?', whereArgs: [kind], orderBy: 'created_at DESC');
  }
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
      home: LoginScreen(
        hindi: hindi,
        onLanguageChanged: (value) => setState(() => hindi = value),
        onThemeChanged: (value) => setState(() => themeMode = value),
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
                    trailing: Text('₹${(row['balance'] as num?)?.toStringAsFixed(0) ?? '0'}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1769C2))),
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
    final hi = widget.hindi;
    final saved = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(kind == 'sale' ? (hi ? 'नई बिक्री जोड़ें' : 'Add sale') : kind == 'payment_in' ? (hi ? 'पैसे प्राप्त हुए' : 'Money received') : (hi ? 'पेमेंट किया' : 'Payment made')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: hi ? 'विवरण' : 'Description')),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: hi ? 'रकम (₹)' : 'Amount (₹)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(hi ? 'रद्द करें' : 'Cancel')),
        FilledButton(onPressed: () {
          if (title.text.trim().isEmpty || (double.tryParse(amount.text.trim()) ?? 0) <= 0) return;
          Navigator.pop(dialogContext, true);
        }, child: Text(hi ? 'सेव करें' : 'Save')),
      ],
    ));
    final value = double.tryParse(amount.text.trim()) ?? 0;
    if (saved == true && value > 0 && title.text.trim().isNotEmpty) {
      await BusinessDatabase.instance.addTransaction(title.text, value, kind);
      reload();
    }
    title.dispose();
    amount.dispose();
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
      _module(hi ? 'स्टॉक' : 'Stock', hi ? 'प्रोडक्ट, मात्रा और कम स्टॉक यहाँ मैनेज होगा।' : 'Manage products, quantities and low stock here.', Icons.inventory_2_outlined),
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

  Widget _home(bool hi) => ListView(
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
            Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.storefront_rounded, color: Colors.white)),
          ]),
          const SizedBox(height: 5),
          Text(hi ? 'आज अपने कारोबार को बेहतर तरीके से संभालें।' : 'Manage your business with confidence today.', style: TextStyle(color: Colors.white.withOpacity(.86), fontSize: 12)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(color: Colors.white.withOpacity(.13), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withOpacity(.16))),
            child: Row(children: [
              const Icon(Icons.business_center_outlined, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(hi ? 'मेरा बिजनेस' : 'My Business', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                Text(hi ? 'बिजनेस प्रोफाइल सेटअप बाकी है' : 'Business profile setup pending', style: TextStyle(color: Colors.white.withOpacity(.78), fontSize: 10)),
              ])),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _metric(hi ? 'आज की बिक्री' : "Today's sales", '₹0', Icons.trending_up, const Color(0xFF1769C2))),
        const SizedBox(width: 10),
        Expanded(child: _metric(hi ? 'लेना बाकी' : 'To collect', '₹0', Icons.account_balance_wallet_outlined, const Color(0xFFE49A25))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _metric(hi ? 'ग्राहक' : 'Customers', '0', Icons.people_outline, const Color(0xFF4778C7))),
        const SizedBox(width: 10),
        Expanded(child: _metric(hi ? 'कम स्टॉक' : 'Low stock', '0', Icons.inventory_2_outlined, const Color(0xFF8B63B5))),
      ]),
      const SizedBox(height: 20),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(hi ? 'क्विक एक्शन' : 'Quick actions', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF142B4A))),
        TextButton(onPressed: () => _showMore(hi), child: Text(hi ? 'और देखें' : 'View all')),
      ]),
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 9, crossAxisSpacing: 9, childAspectRatio: 2.2,
        children: [
          _action(hi ? 'नया ग्राहक' : 'Add customer', Icons.person_add_alt_1, () => setState(() => tab = 4)),
          _action(hi ? 'बिक्री एंट्री' : 'Add sale', Icons.add_shopping_cart, () => setState(() => tab = 1)),
          _action(hi ? 'पेमेंट एंट्री' : 'Add payment', Icons.payments_outlined, () => setState(() => tab = 2)),
          _action(hi ? 'स्टॉक देखें' : 'View stock', Icons.inventory_2_outlined, () => setState(() => tab = 3)),
        ],
      ),
      const SizedBox(height: 16),
      Card(child: ListTile(
        leading: Icon(Icons.grid_view_rounded, color: blue),
        title: Text(hi ? 'सभी बिजनेस' : 'All Businesses', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(hi ? 'कई बिजनेस का संयुक्त अवलोकन' : 'Combined overview of your businesses'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _notice(hi ? 'Multi-Business सुविधा आगे जोड़ी जाएगी।' : 'Multi-Business is planned for a later phase.'),
      )),
      Card(child: ListTile(
        leading: Icon(Icons.more_horiz, color: blue),
        title: Text(hi ? 'More सुविधाएँ' : 'More features', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(hi ? 'रिपोर्ट, सप्लायर, बिलिंग, सेटिंग्स और अन्य' : 'Reports, suppliers, billing, settings and more'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _showMore(hi),
      )),
    ],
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
      (hi ? 'खरीदारी' : 'Purchases', hi ? 'खरीद रिकॉर्ड और ऑर्डर' : 'Purchase records and orders', Icons.shopping_bag_outlined, const Color(0xFF1769C2)),
      (hi ? 'सप्लायर' : 'Suppliers', hi ? 'सप्लायर और पेमेंट' : 'Suppliers and payments', Icons.local_shipping_outlined, const Color(0xFF16865A)),
      (hi ? 'बिलिंग' : 'Billing', hi ? 'बिल और इनवॉइस' : 'Bills and invoices', Icons.receipt_long_outlined, const Color(0xFFC66A16)),
      (hi ? 'रिपोर्ट' : 'Reports', hi ? 'बिक्री और खर्च का सार' : 'Sales and expense summaries', Icons.analytics_outlined, const Color(0xFF7445C5)),
      (hi ? 'कर्मचारी' : 'Employees', hi ? 'टीम की जानकारी' : 'Team information', Icons.badge_outlined, const Color(0xFF0F8294)),
      (hi ? 'सैलरी' : 'Salary', hi ? 'वेतन रिकॉर्ड' : 'Salary records', Icons.payments_outlined, const Color(0xFFB45309)),
      (hi ? 'GST और टैक्स' : 'GST & Tax', hi ? 'टैक्स से जुड़ी जानकारी' : 'Tax-related information', Icons.account_balance_outlined, const Color(0xFF475569)),
      (hi ? 'AI Assistant' : 'AI Assistant', hi ? 'बिजनेस के लिए स्मार्ट मदद' : 'Smart help for your business', Icons.auto_awesome, const Color(0xFF7C3AED)),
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
                          _notice('${item.$1} — ' + (hi ? 'यह सेक्शन अगले अपडेट में काम करेगा।' : 'This section will be enabled in a future update.'));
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
