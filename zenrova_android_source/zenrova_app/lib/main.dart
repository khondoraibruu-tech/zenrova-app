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
class _QuickAction extends StatelessWidget { final IconData icon; final String label; final VoidCallback onTap; const _QuickAction({required this.icon,required this.label,required this.onTap}); @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(15),child:Container(padding:const EdgeInsets.symmetric(vertical:15,horizontal:7),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15)),child:Column(children:[Icon(icon,color:_brand),const SizedBox(height:7),Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w700))]))); }class ProductsPage extends StatefulWidget { const ProductsPage({super.key}); @override State<ProductsPage> createState()=>_ProductsPageState(); }
class _ProductsPageState extends State<ProductsPage> {
  Future<List<Map<String,Object?>>> load() async => (await BizDatabase.instance.database).query('products',orderBy:'name COLLATE NOCASE');
  Future<void> add() async { await Navigator.push(context,MaterialPageRoute(builder:(_)=>const ProductFormPage())); if(mounted)setState((){}); }
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.transparent,floatingActionButton:FloatingActionButton.extended(onPressed:add,backgroundColor:_brand,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('Add product')),body:FutureBuilder<List<Map<String,Object?>>>(future:load(),builder:(context,snap){final rows=snap.data??[]; if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator()); return rows.isEmpty?_EmptyState(icon:Icons.inventory_2_outlined,title:'No products yet',subtitle:'Add your first product to start tracking stock.',action:'Add product',onTap:add):ListView.builder(padding:const EdgeInsets.fromLTRB(16,8,16,90),itemCount:rows.length,itemBuilder:(context,i){final r=rows[i];return Card(child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:7),leading:CircleAvatar(backgroundColor:const Color(0xFFEEF2FF),child:const Icon(Icons.inventory_2_outlined,color:_brand)),title:Text('${r['name']}',style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text('Stock: ${r['stock']}  •  Cost: ${_money.format(r['cost'])}',style:const TextStyle(color:_muted,fontSize:12)),trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[Text(_money.format((r['price'] as num).toDouble()),style:const TextStyle(fontWeight:FontWeight.w800)),PopupMenuButton<String>(padding:EdgeInsets.zero,onSelected:(v)async{if(v=='edit'){await Navigator.push(context,MaterialPageRoute(builder:(_)=>ProductFormPage(product:r)));}else{await (await BizDatabase.instance.database).delete('products',where:'id=?',whereArgs:[r['id']]);}if(mounted)setState((){});},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit')),PopupMenuItem(value:'delete',child:Text('Delete'))])])));});}));
}

class ProductFormPage extends StatefulWidget { final Map<String,Object?>? product; const ProductFormPage({super.key,this.product}); @override State<ProductFormPage> createState()=>_ProductFormPageState(); }
class _ProductFormPageState extends State<ProductFormPage>{final form=GlobalKey<FormState>();late final name=TextEditingController(text:widget.product?['name'] as String? ?? '');late final sku=TextEditingController(text:widget.product?['sku'] as String? ?? '');late final cost=TextEditingController(text:widget.product?['cost']?.toString() ?? '');late final price=TextEditingController(text:widget.product?['price']?.toString() ?? '');late final stock=TextEditingController(text:widget.product?['stock']?.toString() ?? '0');bool busy=false;
  @override void dispose(){name.dispose();sku.dispose();cost.dispose();price.dispose();stock.dispose();super.dispose();}
  String? requiredText(String? v)=>v==null||v.trim().isEmpty?'Required':null; String? number(String? v)=>double.tryParse(v??'')==null?'Enter a valid number':null;
  Future<void> save()async{if(!form.currentState!.validate())return;setState(()=>busy=true);final db=await BizDatabase.instance.database;final data={'name':name.text.trim(),'sku':sku.text.trim(),'cost':double.parse(cost.text),'price':double.parse(price.text),'stock':double.parse(stock.text)};if(widget.product==null){data['id']=const Uuid().v4();data['created_at']=DateTime.now().toIso8601String();await db.insert('products',data);}else{await db.update('products',data,where:'id=?',whereArgs:[widget.product!['id']]);}if(mounted)Navigator.pop(context);}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.product==null?'Add product':'Edit product')),body:Form(key:form,child:ListView(padding:const EdgeInsets.all(16),children:[_field('Product name',name,validator:requiredText),_field('SKU / item code (optional)',sku),_field('Cost price (₹)',cost,validator:number,keyboard:TextInputType.number),_field('Selling price (₹)',price,validator:number,keyboard:TextInputType.number),_field('Stock quantity',stock,validator:number,keyboard:TextInputType.number),const SizedBox(height:18),FilledButton(onPressed:busy?null:save,child:Text(busy?'Saving...':'Save product'))])));
}

class SalesPage extends StatefulWidget { const SalesPage({super.key}); @override State<SalesPage> createState()=>_SalesPageState(); }
class _SalesPageState extends State<SalesPage>{Future<List<Map<String,Object?>>> load()async=>(await BizDatabase.instance.database).query('sales',orderBy:'created_at DESC',limit:50);Future<void> add()async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>const NewSalePage()));if(mounted)setState((){});}
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.transparent,floatingActionButton:FloatingActionButton.extended(onPressed:add,backgroundColor:_brand,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('New sale')),body:FutureBuilder<List<Map<String,Object?>>>(future:load(),builder:(context,snap){final rows=snap.data??[];if(snap.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());return rows.isEmpty?_EmptyState(icon:Icons.point_of_sale_outlined,title:'No sales recorded',subtitle:'Record a sale to update your daily business numbers.',action:'Record sale',onTap:add):ListView.builder(padding:const EdgeInsets.fromLTRB(16,8,16,90),itemCount:rows.length,itemBuilder:(context,i){final r=rows[i];return Card(child:ListTile(leading:const CircleAvatar(backgroundColor:Color(0xFFEAF8F0),child:Icon(Icons.check,color:Color(0xFF16834A))),title:Text(_money.format((r['total'] as num).toDouble()),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(_date.format(DateTime.parse(r['created_at'] as String)),style:const TextStyle(color:_muted,fontSize:12)),trailing:const Text('Completed',style:TextStyle(color:Color(0xFF16834A),fontSize:11,fontWeight:FontWeight.w700))));});}));
}

class NewSalePage extends StatefulWidget { const NewSalePage({super.key}); @override State<NewSalePage> createState()=>_NewSalePageState(); }
class _NewSalePageState extends State<NewSalePage>{List<Map<String,Object?>> products=[];final Map<String,int> cart={};bool loading=true,saving=false;
  @override void initState(){super.initState();_load();}Future<void> _load()async{final rows=await (await BizDatabase.instance.database).query('products',orderBy:'name');if(mounted) setState(() { products = rows; loading = false; });}
  double get total=>products.fold(0,(sum,pd)=>sum+((pd['price'] as num).toDouble()*(cart[pd['id']]??0)));double get cost=>products.fold(0,(sum,pd)=>sum+((pd['cost'] as num).toDouble()*(cart[pd['id']]??0)));
  Future<void> finish()async{if(cart.isEmpty)return;setState(()=>saving=true);final db=await BizDatabase.instance.database;try{await db.transaction((txn)async{for(final pd in products){final qty=cart[pd['id']]??0;if(qty>(pd['stock'] as num).toDouble())throw Exception('Not enough stock for ${pd['name']}');}final saleId=const Uuid().v4();await txn.insert('sales',{'id':saleId,'total':total,'cost_total':cost,'created_at':DateTime.now().toIso8601String()});for(final pd in products){final qty=cart[pd['id']]??0;if(qty<=0)continue;await txn.insert('sale_items',{'id':const Uuid().v4(),'sale_id':saleId,'product_id':pd['id'],'product_name':pd['name'],'qty':qty,'unit_price':pd['price'],'unit_cost':pd['cost'],'line_total':(pd['price'] as num).toDouble()*qty});await txn.update('products',{'stock':(pd['stock'] as num).toDouble()-qty},where:'id=?',whereArgs:[pd['id']]);}});if(mounted)Navigator.pop(context);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}finally{if(mounted)setState(()=>saving=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('New sale')),body:loading?const Center(child:CircularProgressIndicator()):products.isEmpty?const _EmptyState(icon:Icons.inventory_2_outlined,title:'Add products first',subtitle:'You need at least one product before recording a sale.'):Column(children:[Expanded(child:ListView(padding:const EdgeInsets.all(16),children:[...products.map((pd){final id=pd['id'] as String;final qty=cart[id]??0;return Card(child:ListTile(title:Text('${pd['name']}',style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text('${_money.format((pd['price'] as num).toDouble())}  •  Available: ${pd['stock']}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:qty==0?null:()=>setState(()=>cart[id]=qty-1),icon:const Icon(Icons.remove_circle_outline)),Text('$qty',style:const TextStyle(fontWeight:FontWeight.w800)),IconButton(onPressed:qty>=(pd['stock'] as num).toDouble()?null:()=>setState(()=>cart[id]=qty+1),icon:const Icon(Icons.add_circle_outline,color:_brand))])));})])),Container(padding:const EdgeInsets.fromLTRB(18,16,18,22),decoration:const BoxDecoration(color:Colors.white,borderRadius:BorderRadius.vertical(top:Radius.circular(22))),child:Column(children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Sale total',style:TextStyle(fontWeight:FontWeight.w700)),Text(_money.format(total),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:20))]),const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:cart.isEmpty||saving?null:finish,child:Text(saving?'Saving sale...':'Complete sale')))]))]));
}

class ExpenseFormPage extends StatefulWidget { const ExpenseFormPage({super.key}); @override State<ExpenseFormPage> createState()=>_ExpenseFormPageState(); }
class _ExpenseFormPageState extends State<ExpenseFormPage>{final form=GlobalKey<FormState>();final title=TextEditingController();final amount=TextEditingController();String category='General';bool busy=false;@override void dispose(){title.dispose();amount.dispose();super.dispose();}
Future<void> save()async{if(!form.currentState!.validate())return;setState(()=>busy=true);await (await BizDatabase.instance.database).insert('expenses',{'id':const Uuid().v4(),'title':title.text.trim(),'amount':double.parse(amount.text),'category':category,'created_at':DateTime.now().toIso8601String()});if(mounted)Navigator.pop(context);}
@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Add expense')),body:Form(key:form,child:ListView(padding:const EdgeInsets.all(16),children:[_field('Expense description',title,validator:(v)=>v==null||v.trim().isEmpty?'Required':null),_field('Amount (₹)',amount,keyboard:TextInputType.number,validator:(v)=>double.tryParse(v??'')==null?'Enter a valid amount':null),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'Category'),items:['General','Rent','Utilities','Transport','Salary','Marketing','Other'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>category=v??'General')),const SizedBox(height:18),FilledButton(onPressed:busy?null:save,child:Text(busy?'Saving...':'Save expense'))])));
}class ReportsPage extends StatefulWidget { const ReportsPage({super.key}); @override State<ReportsPage> createState()=>_ReportsPageState(); }
class _ReportsPageState extends State<ReportsPage>{int days=30;DateTime get start=>DateTime.now().subtract(Duration(days:days-1));@override Widget build(BuildContext context)=>FutureBuilder<Map<String,double>>(future:totals(from:DateTime(start.year,start.month,start.day)),builder:(context,snap){final t=snap.data??{'sales':0,'cost':0,'gross':0,'expenses':0,'operating':0};return ListView(padding:const EdgeInsets.all(16),children:[const SectionHeading('Profit & loss overview'),SegmentedButton<int>(segments:const [ButtonSegment(value:1,label:Text('Today')),ButtonSegment(value:7,label:Text('7 days')),ButtonSegment(value:30,label:Text('30 days'))],selected:{days},onSelectionChanged:(v)=>setState(()=>days=v.first)),const SizedBox(height:14),_reportRow('Sales',t['sales']!),_reportRow('Cost of goods sold',-t['cost']!),_reportRow('Gross profit',t['gross']!,strong:true),const Divider(height:26),_reportRow('Operating expenses',-t['expenses']!),_reportRow('Estimated operating profit',t['operating']!,strong:true),const SizedBox(height:18),const Text('Calculation uses recorded sales and saved product costs. Unpaid invoices, taxes, refunds, depreciation and other accounting adjustments are not included in this MVP.',style:TextStyle(color:_muted,fontSize:12))]);});}
Widget _reportRow(String label,double value,{bool strong=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Row(children:[Expanded(child:Text(label,style:TextStyle(fontWeight:strong?FontWeight.w800:FontWeight.w500,color:_ink))),Text(_money.format(value),style:TextStyle(fontWeight:strong?FontWeight.w800:FontWeight.w600,color:value<0?const Color(0xFFC24B4B):_ink,fontSize:strong?16:14))]));
}

class MorePage extends StatelessWidget { const MorePage({super.key}); @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[const SectionHeading('Business tools'),_moreTile(Icons.receipt_long_outlined,'Expenses','Record business spending',()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ExpensesPage()))),_moreTile(Icons.info_outline,'About Zenrova','Version 1.0.0 • Android MVP',null),const SizedBox(height:18),const Text('Zenrova keeps your data on this device in this MVP. Back up your device regularly. Cloud backup and restore will be added in a later release.',style:TextStyle(color:_muted,fontSize:12))]);}
Widget _moreTile(IconData icon,String title,String subtitle,VoidCallback? onTap)=>Card(child:ListTile(onTap:onTap,leading:Icon(icon,color:_brand),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Text(subtitle,style:const TextStyle(fontSize:12,color:_muted)),trailing:onTap==null?null:const Icon(Icons.chevron_right)));
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key});

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  Future<List<Map<String, Object?>>> load() async {
    final db = await BizDatabase.instance.database;
    return db.query('expenses', orderBy: 'created_at DESC');
  }

  Future<void> add() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpenseFormPage()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: add,
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: load(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return _EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No expenses yet',
              subtitle: 'Add rent, transport, utilities and other costs.',
              action: 'Add expense',
              onTap: add,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final row = rows[i];
              final createdAt = DateTime.parse(row['created_at'] as String);
              final amount = (row['amount'] as num).toDouble();

              return Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.receipt_long_outlined,
                    color: _brand,
                  ),
                  title: Text(
                    '${row['title']}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${row['category']} • ${_date.format(createdAt)}',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                  trailing: Text(
                    _money.format(amount),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {final IconData icon;final String title,subtitle;final String? action;final VoidCallback? onTap;const _EmptyState({required this.icon,required this.title,required this.subtitle,this.action,this.onTap});@override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(30),child:Column(mainAxisSize:MainAxisSize.min,children:[Container(padding:const EdgeInsets.all(20),decoration:const BoxDecoration(color:Color(0xFFEEF2FF),shape:BoxShape.circle),child:Icon(icon,size:34,color:_brand)),const SizedBox(height:16),Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:_ink)),const SizedBox(height:7),Text(subtitle,textAlign:TextAlign.center,style:const TextStyle(color:_muted)),if(action!=null)...[const SizedBox(height:18),FilledButton(onPressed:onTap,child:Text(action!))]])));}

Widget _field(String label,TextEditingController controller,{String? Function(String?)? validator,TextInputType? keyboard})=>Padding(padding:const EdgeInsets.only(bottom:13),child:TextFormField(controller:controller,validator:validator,keyboardType:keyboard??TextInputType.text,decoration:InputDecoration(labelText:label)));
