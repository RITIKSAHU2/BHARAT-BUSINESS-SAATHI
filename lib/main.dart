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
      _module(hi ? 'बिक्री' : 'Sales', hi ? 'बिक्री और बिलिंग का रिकॉर्ड यहाँ मैनेज होगा।' : 'Manage sales and billing records here.', Icons.point_of_sale_rounded),
      _module(hi ? 'पेमेंट' : 'Payments', hi ? 'लेने और देने वाले पेमेंट यहाँ दिखेंगे।' : 'Track incoming and outgoing payments here.', Icons.account_balance_wallet_outlined),
      _module(hi ? 'स्टॉक' : 'Stock', hi ? 'प्रोडक्ट, मात्रा और कम स्टॉक यहाँ मैनेज होगा।' : 'Manage products, quantities and low stock here.', Icons.inventory_2_outlined),
      _module(hi ? 'ग्राहक' : 'Customers', hi ? 'ग्राहकों की जानकारी और बकाया यहाँ मैनेज होगा।' : 'Manage customer details and balances here.', Icons.people_outline),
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
      Text(hi ? 'नमस्ते! 👋' : 'Welcome! 👋', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF142B4A))),
      Text(hi ? 'आज के कारोबार का एक नज़र में हाल' : 'Your business at a glance', style: const TextStyle(color: Color(0xFF64748B))),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFFE8F1FC), child: Icon(Icons.storefront, color: blue)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(hi ? 'मेरा बिजनेस' : 'My Business', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(hi ? 'बिजनेस सेटअप पूरा होने पर यहाँ नाम दिखेगा' : 'Your business name will appear after setup', style: const TextStyle(fontSize: 11, color: Color(0xFF718096))),
        ])),
        Icon(Icons.keyboard_arrow_down, color: blue),
      ]))),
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
    child: Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color),
      const SizedBox(height: 8),
      Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFF142B4A))),
      Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
    ])),
  );

  Widget _action(String label, IconData icon, VoidCallback onTap) => Card(
    child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Row(children: [
      Icon(icon, color: blue), const SizedBox(width: 8),
      Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
    ]))),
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
    final items = hi
        ? ['खरीदारी', 'सप्लायर', 'बिलिंग', 'रिपोर्ट', 'कर्मचारी', 'सैलरी', 'GST और टैक्स', 'AI Assistant', 'सेटिंग्स']
        : ['Purchases', 'Suppliers', 'Billing', 'Reports', 'Employees', 'Salary', 'GST & Tax', 'AI Assistant', 'Settings'];
    showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (context) => SafeArea(child: ListView(
      shrinkWrap: true,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 10), child: Text(hi ? 'More सुविधाएँ' : 'More features', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
        for (final item in items)
          ListTile(leading: Icon(Icons.arrow_outward, color: blue), title: Text(item), onTap: () { Navigator.pop(context); _notice('$item — ' + (hi ? 'अगले चरण में जोड़ा जाएगा।' : 'planned for a later phase.')); }),
      ],
    )));
  }

  void _notice(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
