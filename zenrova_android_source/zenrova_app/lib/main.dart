import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BizDatabase.instance.database;
  runApp(const ZenrovaApp());
}

const _brand = Color(0xFF2457D6);
const _ink = Color(0xFF17233C);
const _muted = Color(0xFF718096);
final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _date = DateFormat('dd MMM yyyy, hh:mm a');

class ZenrovaApp extends StatelessWidget {
  const ZenrovaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Zenrova',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: _brand, brightness: Brightness.light),
          scaffoldBackgroundColor: const Color(0xFFF5F7FB),
          appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF5F7FB), foregroundColor: _ink, elevation: 0),
          cardTheme: CardThemeData(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
          inputDecorationTheme: InputDecorationTheme(
            filled: true, fillColor: const Color(0xFFF5F7FB),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        home: const MainShell(),
      );
}

class BizDatabase {
  BizDatabase._();
  static final instance = BizDatabase._();
  Database? _db;
  Future<Database> get database async {
    if (_db != null) return _db!;
    final root = await getDatabasesPath();
    _db = await openDatabase(p.join(root, 'zenrova.db'), version: 1,
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE products (
          id TEXT PRIMARY KEY, name TEXT NOT NULL, sku TEXT NOT NULL DEFAULT '',
          cost REAL NOT NULL, price REAL NOT NULL, stock REAL NOT NULL,
          created_at TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE sales (
          id TEXT PRIMARY KEY, total REAL NOT NULL, cost_total REAL NOT NULL,
          created_at TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE sale_items (
          id TEXT PRIMARY KEY, sale_id TEXT NOT NULL, product_id TEXT NOT NULL,
          product_name TEXT NOT NULL, qty REAL NOT NULL, unit_price REAL NOT NULL,
          unit_cost REAL NOT NULL, line_total REAL NOT NULL)''');
        await db.execute('''CREATE TABLE expenses (
          id TEXT PRIMARY KEY, title TEXT NOT NULL, amount REAL NOT NULL,
          category TEXT NOT NULL, created_at TEXT NOT NULL)''');
      });
    return _db!;
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState() => _MainShellState();
}
class _MainShellState extends State<MainShell> {
  int index = 0;
  final pages = const [DashboardPage(), SalesPage(), ProductsPage(), ReportsPage(), MorePage()];
  final titles = const ['Overview', 'Sales', 'Inventory', 'Reports', 'More'];
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Row(children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: _brand, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.insights_rounded, color: Colors.white, size: 21)), const SizedBox(width: 10), Text('Zenrova', style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.4)), const Spacer(), Text(titles[index], style: const TextStyle(fontSize: 13, color: _muted, fontWeight: FontWeight.w600))]),
    ),
    body: IndexedStack(index: index, children: pages),
    bottomNavigationBar: NavigationBar(selectedIndex: index, onDestinationSelected: (v) => setState(() => index = v), destinations: const [
      NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Home'),
      NavigationDestination(icon: Icon(Icons.point_of_sale_rounded), label: 'Sales'),
      NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Stock'),
      NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'Reports'),
      NavigationDestination(icon: Icon(Icons.more_horiz_rounded), label: 'More'),
    ]),
  );
}

Future<Map<String, double>> totals({DateTime? from}) async {
  final db = await BizDatabase.instance.database;
  final cutoff = (from ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).toIso8601String();
  final s = await db.rawQuery('SELECT COALESCE(SUM(total),0) sales, COALESCE(SUM(cost_total),0) cost FROM sales WHERE created_at >= ?', [cutoff]);
  final e = await db.rawQuery('SELECT COALESCE(SUM(amount),0) expenses FROM expenses WHERE created_at >= ?', [cutoff]);
  final sales = (s.first['sales'] as num).toDouble(); final cost = (s.first['cost'] as num).toDouble();
  final expenses = (e.first['expenses'] as num).toDouble();
  return {'sales': sales, 'cost': cost, 'gross': sales-cost, 'expenses': expenses, 'operating': sales-cost-expenses};
}

class DashboardPage extends StatefulWidget { const DashboardPage({super.key}); @override State<DashboardPage> createState()=>_DashboardPageState(); }
class _DashboardPageState extends State<DashboardPage> {
  Future<void> refresh() async { if(mounted) setState((){}); }
  @override Widget build(BuildContext context) => FutureBuilder<Map<String,double>>(
    future: totals(), builder: (context, snap) {
      final t = snap.data ?? {'sales':0,'cost':0,'gross':0,'expenses':0,'operating':0};
      return RefreshIndicator(onRefresh: refresh, child: ListView(padding: const EdgeInsets.fromLTRB(16,8,16,24), children: [
        Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [_brand, Color(0xFF5484F1)]), borderRadius: BorderRadius.circular(22)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("TODAY'S BUSINESS", style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)), const SizedBox(height: 8),
          Text(_money.format(t['sales']), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)), const SizedBox(height: 5),
          const Text('Total recorded sales', style: TextStyle(color: Colors.white70)), const SizedBox(height: 18),
          Row(children: [Expanded(child: _heroMetric('Gross profit', t['gross']!)), const SizedBox(width: 12), Expanded(child: _heroMetric('Est. operating profit', t['operating']!))])
        ])),
        const SizedBox(height: 20), const SectionHeading('Business summary'),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.65, children: [
          MetricCard(label: 'Cost of goods', value: _money.format(t['cost']), icon: Icons.inventory_2_outlined, tint: const Color(0xFFEEF2FF)),
          MetricCard(label: 'Expenses', value: _money.format(t['expenses']), icon: Icons.receipt_long_outlined, tint: const Color(0xFFFFF4E8)),
        ]),
        const SizedBox(height: 20), const SectionHeading('Quick actions'),
        Row(children: [Expanded(child: _QuickAction(icon: Icons.add_shopping_cart, label: 'Record sale', onTap: ()=>Navigator.push(context, MaterialPageRoute(builder: (_)=>const NewSalePage())).then((_)=>refresh()))), const SizedBox(width: 10), Expanded(child: _QuickAction(icon: Icons.add_box_outlined, label: 'Add product', onTap: ()=>Navigator.push(context, MaterialPageRoute(builder: (_)=>const ProductFormPage())).then((_)=>refresh()))), const SizedBox(width: 10), Expanded(child: _QuickAction(icon: Icons.payments_outlined, label: 'Add expense', onTap: ()=>Navigator.push(context, MaterialPageRoute(builder: (_)=>const ExpenseFormPage())).then((_)=>refresh())))]),
        const SizedBox(height: 18), const Text('Profit is an estimate based on recorded sales, saved product costs and expenses.', style: TextStyle(color: _muted, fontSize: 12)),
      ]));
    });
}
Widget _heroMetric(String label, double value)=>Column(crossAxisAlignment: CrossAxisAlignment.start, children:[Text(_money.format(value), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11))]);

class SectionHeading extends StatelessWidget { final String title; const SectionHeading(this.title,{super.key}); @override Widget build(BuildContext context)=>Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(title, style: const TextStyle(color:_ink,fontWeight:FontWeight.w800,fontSize:17))); }
class MetricCard extends StatelessWidget { final String label,value; final IconData icon; final Color tint; const MetricCard({super.key,required this.label,required this.value,required this.icon,required this.tint}); @override Widget build(BuildContext context)=>Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment:CrossAxisAlignment.start, mainAxisAlignment:MainAxisAlignment.spaceBetween, children:[Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:tint,borderRadius:BorderRadius.circular(10)),child:Icon(icon,color:_brand,size:19)), Text(value,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16,color:_ink)), Text(label,style:const TextStyle(color:_muted,fontSize:12))]))); }
class _QuickAction extends StatelessWidget { final IconData icon; final String label; final VoidCallback onTap; const _QuickAction({required this.icon,required this.label,required this.onTap}); @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(15),child:Container(padding:const EdgeInsets.symmetric(vertical:15,horizontal:7),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15)),child:Column(children:[Icon(icon,color:_brand),const SizedBox(height:7),Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w700))]))); }
