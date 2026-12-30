import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BusinessDatabase.instance.open();
  runApp(const BharatBusinessSaathiApp());
}

class BusinessDatabase {
  BusinessDatabase._();
  static final instance = BusinessDatabase._();
  Database? _db;

  Future<void> open() async {
    final root = await getDatabasesPath();
    _db = await openDatabase(
      p.join(root, 'bharat_business_saathi.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE customers (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, balance REAL NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount REAL NOT NULL, kind TEXT NOT NULL, created_at TEXT NOT NULL)');
        await db.execute('CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, quantity INTEGER NOT NULL DEFAULT 0, price REAL NOT NULL DEFAULT 0)');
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
  void setLanguage(bool value) => setState(() => hindi = value);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Bharat Business Saathi',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF16A36A), brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF142B4A), foregroundColor: Colors.white),
        cardTheme: CardThemeData(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      ),
      home: LoginScreen(hindi: hindi, onLanguageChanged: setLanguage),
    );
  }
}

class LoginScreen extends StatefulWidget {
  final bool hindi;
  final ValueChanged<bool> onLanguageChanged;
  const LoginScreen({super.key, required this.hindi, required this.onLanguageChanged});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool useEmail = false;
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: SegmentedButton<bool>(
                segments: const [ButtonSegment(value: true, label: Text('हिंदी')), ButtonSegment(value: false, label: Text('English'))],
                selected: {hi},
                onSelectionChanged: (v) => widget.onLanguageChanged(v.first),
              ),
            ),
            const SizedBox(height: 34),
            Center(
              child: Container(
                width: 92, height: 92,
                decoration: BoxDecoration(color: const Color(0xFF142B4A), borderRadius: BorderRadius.circular(28)),
                child: const Icon(Icons.storefront_rounded, color: Color(0xFF55D6A0), size: 52),
              ),
            ),
            const SizedBox(height: 20),
            Text('BHARAT BUSINESS SAATHI', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: const Color(0xFF142B4A), letterSpacing: .5)),
            const SizedBox(height: 8),
            Text(hi ? 'आपके कारोबार का डिजिटल साथी' : 'Your business, better organized', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B), fontSize: 15)),
            const SizedBox(height: 38),
            Text(hi ? 'शुरू करें' : 'Get started', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold, color: Color(0xFF142B4A))),
            const SizedBox(height: 8),
            Text(hi ? 'मोबाइल नंबर या ईमेल से आगे बढ़ें' : 'Continue with your mobile number or email'),
            const SizedBox(height: 22),
            SegmentedButton<bool>(
              segments: [ButtonSegment(value: false, label: Text(hi ? 'मोबाइल' : 'Mobile'), icon: const Icon(Icons.phone_android)), ButtonSegment(value: true, label: Text(hi ? 'ईमेल' : 'Email'), icon: const Icon(Icons.email_outlined))],
              selected: {useEmail},
              onSelectionChanged: (v) => setState(() => useEmail = v.first),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: input,
              keyboardType: useEmail ? TextInputType.emailAddress : TextInputType.phone,
              decoration: InputDecoration(
                labelText: useEmail ? 'Email address' : (hi ? 'मोबाइल नंबर' : 'Mobile number'),
                prefixIcon: Icon(useEmail ? Icons.alternate_email : Icons.phone),
                filled: true, fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A36A), minimumSize: const Size.fromHeight(54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DashboardScreen(hindi: hi, onLanguageChanged: widget.onLanguageChanged))),
              child: Text(hi ? 'डैशबोर्ड देखें' : 'Open dashboard', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 12),
            Text(hi ? 'शुरुआती संस्करण: लॉगिन स्क्रीन का डेमो। OTP और ईमेल सत्यापन अगले चरण में जोड़े जाएँगे।' : 'Starter build: login UI preview. OTP and email verification will be connected in a later step.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF7B8794), fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final bool hindi;
  final ValueChanged<bool> onLanguageChanged;
  const DashboardScreen({super.key, required this.hindi, required this.onLanguageChanged});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    final titles = hi ? ['डैशबोर्ड', 'ग्राहक', 'खाता', 'स्टॉक'] : ['Dashboard', 'Customers', 'Khata', 'Stock'];
    return Scaffold(
      appBar: AppBar(
        title: Text('Bharat Business Saathi', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [TextButton(onPressed: () => widget.onLanguageChanged(!hi), child: Text(hi ? 'EN' : 'हिंदी', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)))],
      ),
      body: IndexedStack(index: tab, children: [
        _home(hi),
        _placeholder(hi ? 'ग्राहक' : 'Customers', hi ? 'आपके ग्राहक यहाँ दिखेंगे।' : 'Your customers will appear here.'),
        _placeholder(hi ? 'डिजिटल खाता' : 'Digital Khata', hi ? 'लेन-देन का रिकॉर्ड यहाँ रखें।' : 'Track business transactions here.'),
        _placeholder(hi ? 'इन्वेंटरी' : 'Inventory', hi ? 'अपने सामान और स्टॉक को मैनेज करें।' : 'Manage products and stock here.'),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.dashboard_outlined), selectedIcon: const Icon(Icons.dashboard), label: titles[0]),
          NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: titles[1]),
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book), label: titles[2]),
          NavigationDestination(icon: const Icon(Icons.inventory_2_outlined), selectedIcon: const Icon(Icons.inventory_2), label: titles[3]),
        ],
      ),
    );
  }

  Widget _home(bool hi) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text(hi ? 'नमस्ते! 👋' : 'Welcome back! 👋', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF142B4A))),
      Text(hi ? 'आज के कारोबार का एक नज़र में हाल' : 'Your business at a glance', style: const TextStyle(color: Color(0xFF64748B))),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _metric(hi ? 'आज की बिक्री' : "Today's sales", '₹0', Icons.trending_up, const Color(0xFF16A36A))),
        const SizedBox(width: 12),
        Expanded(child: _metric(hi ? 'लेना बाकी' : 'To collect', '₹0', Icons.account_balance_wallet_outlined, const Color(0xFFE49A25))),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _metric(hi ? 'ग्राहक' : 'Customers', '0', Icons.people_outline, const Color(0xFF4778C7))),
        const SizedBox(width: 12),
        Expanded(child: _metric(hi ? 'कम स्टॉक' : 'Low stock', '0', Icons.inventory_2_outlined, const Color(0xFF8B63B5))),
      ]),
      const SizedBox(height: 24),
      Text(hi ? 'क्विक एक्शन' : 'Quick actions', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF142B4A))),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.15,
        children: [
          _action(hi ? 'नया ग्राहक' : 'Add customer', Icons.person_add_alt_1, () => setState(() => tab = 1)),
          _action(hi ? 'खाता एंट्री' : 'Khata entry', Icons.post_add, () => setState(() => tab = 2)),
          _action(hi ? 'बिल बनाएँ' : 'Create bill', Icons.receipt_long, () => _message(hi ? 'बिलिंग अगली रिलीज़ में जोड़ी जाएगी।' : 'Billing is planned for the next release.')),
          _action(hi ? 'स्टॉक जोड़ें' : 'Add stock', Icons.add_box_outlined, () => setState(() => tab = 3)),
        ],
      ),
      const SizedBox(height: 20),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        const Icon(Icons.cloud_off_outlined, color: Color(0xFF16A36A), size: 28),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(hi ? 'Offline First' : 'Offline First', style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(hi ? 'आपका डेटा फोन में सुरक्षित रखने की नींव तैयार है।' : 'Local database foundation is ready on this device.', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
        ])),
      ]))),
    ],
  );

  Widget _metric(String label, String value, IconData icon, Color color) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color),
      const SizedBox(height: 10),
      Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF142B4A))),
      Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
    ])),
  );

  Widget _action(String label, IconData icon, VoidCallback onTap) => Card(
    child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
      Icon(icon, color: const Color(0xFF16A36A)), const SizedBox(width: 9),
      Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
    ]))),
  );

  Widget _placeholder(String title, String subtitle) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.construction_outlined, size: 54, color: Color(0xFF16A36A)),
      const SizedBox(height: 14),
      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF142B4A))),
      const SizedBox(height: 8),
      Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B))),
      const SizedBox(height: 12),
      const Text('Coming in the next build', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
    ])),
  );

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
}
