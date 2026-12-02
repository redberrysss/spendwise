import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  final store = FinanceStore();
  await store.load();
  runApp(ChangeNotifierProvider.value(value: store, child: const SpendWiseApp()));
}

class Txn {
  Txn({required this.id, required this.title, required this.amount, required this.date, required this.category, required this.income});
  final String id, title, category; final double amount; final DateTime date; final bool income;
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'amount': amount, 'date': date.toIso8601String(), 'category': category, 'income': income};
  factory Txn.fromJson(Map data) => Txn(id: data['id'] as String, title: data['title'] as String, amount: (data['amount'] as num).toDouble(), date: DateTime.parse(data['date'] as String), category: data['category'] as String, income: data['income'] as bool);
}

class FinanceStore extends ChangeNotifier {
  late Box<String> _box; List<Txn> transactions = []; double budget = 1200; bool dark = false;
  Future<void> load() async { _box = await Hive.openBox<String>('spendwise'); transactions = _box.values.map((v) => Txn.fromJson(Map<String, dynamic>.from(jsonDecode(v)))).toList()..sort((a,b)=>b.date.compareTo(a.date)); final p=await SharedPreferences.getInstance(); budget=p.getDouble('budget')??1200; dark=p.getBool('dark')??false; notifyListeners(); }
  Future<void> _save() async { await _box.clear(); for(final t in transactions) { await _box.put(t.id, jsonEncode(t.toJson())); } notifyListeners(); }
  Future<void> upsert(Txn t) async { transactions.removeWhere((x)=>x.id==t.id); transactions.add(t); transactions.sort((a,b)=>b.date.compareTo(a.date)); await _save(); }
  Future<void> remove(String id) async { transactions.removeWhere((x)=>x.id==id); await _save(); }
  Future<void> setBudget(double value) async { budget=value; (await SharedPreferences.getInstance()).setDouble('budget', value); notifyListeners(); }
  Future<void> toggleTheme() async { dark=!dark; (await SharedPreferences.getInstance()).setBool('dark',dark); notifyListeners(); }
  List<Txn> get month => transactions.where((t)=>t.date.year==DateTime.now().year&&t.date.month==DateTime.now().month).toList();
  double get income => month.where((t)=>t.income).fold(0,(s,t)=>s+t.amount); double get expenses=>month.where((t)=>!t.income).fold(0,(s,t)=>s+t.amount); double get balance=>transactions.fold(0,(s,t)=>s+(t.income?t.amount:-t.amount));
  Map<String,double> get spending { final m=<String,double>{}; for(final t in month.where((x)=>!x.income)){m[t.category]=(m[t.category]??0)+t.amount;} return m; }
  Future<void> demo() async { if(transactions.isNotEmpty)return; final n=DateTime.now(); transactions=[Txn(id:'1',title:'Salary',amount:3400,date:n,category:'Income',income:true),Txn(id:'2',title:'Fresh Market',amount:86,date:n.subtract(const Duration(days:1)),category:'Food',income:false),Txn(id:'3',title:'Metro Card',amount:42,date:n.subtract(const Duration(days:2)),category:'Transport',income:false),Txn(id:'4',title:'Internet',amount:55,date:n.subtract(const Duration(days:5)),category:'Bills',income:false),Txn(id:'5',title:'Freelance project',amount:320,date:n.subtract(const Duration(days:6)),category:'Income',income:true)]; await _save(); }
}

class SpendWiseApp extends StatelessWidget { const SpendWiseApp({super.key}); @override Widget build(BuildContext c){final s=c.watch<FinanceStore>(); return MaterialApp(debugShowCheckedModeBanner:false,title:'SpendWise',themeMode:s.dark?ThemeMode.dark:ThemeMode.light,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff075c4c),brightness:Brightness.light),useMaterial3:true),darkTheme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff43d6a1),brightness:Brightness.dark),useMaterial3:true),home:const Shell());}}
class Shell extends StatefulWidget { const Shell({super.key}); @override State<Shell> createState()=>_ShellState(); }
class _ShellState extends State<Shell>{int i=0; final pages=const [Dashboard(),Transactions(),Analytics(),Budget()]; @override Widget build(BuildContext c)=>Scaffold(body:SafeArea(child:pages[i]),bottomNavigationBar:NavigationBar(selectedIndex:i,onDestinationSelected:(v)=>setState(()=>i=v),destinations:const[NavigationDestination(icon:Icon(Icons.space_dashboard_outlined),selectedIcon:Icon(Icons.space_dashboard),label:'Home'),NavigationDestination(icon:Icon(Icons.receipt_long_outlined),label:'Activity'),NavigationDestination(icon:Icon(Icons.insights_outlined),label:'Insights'),NavigationDestination(icon:Icon(Icons.savings_outlined),label:'Budget')]));}
class Dashboard extends StatelessWidget { const Dashboard({super.key}); @override Widget build(BuildContext c){final s=c.watch<FinanceStore>(); final f=NumberFormat.currency(symbol:'RM ',decimalDigits:0); return ListView(padding:const EdgeInsets.all(20),children:[Row(children:[const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Good morning',style:TextStyle(color:Colors.grey)),Text('Your money, clear.',style:TextStyle(fontSize:26,fontWeight:FontWeight.w800))])),IconButton(onPressed:s.toggleTheme,icon:const Icon(Icons.dark_mode_outlined))]),const SizedBox(height:20),Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:const Color(0xff062d2a),borderRadius:BorderRadius.circular(28)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('TOTAL BALANCE',style:TextStyle(color:Color(0xff8adcc2),letterSpacing:1.2)),Text(f.format(s.balance),style:const TextStyle(color:Colors.white,fontSize:36,fontWeight:FontWeight.w800)),const SizedBox(height:18),Row(children:[Expanded(child:Mini(label:'INCOME',value:f.format(s.income),color:const Color(0xff4ee0a7))),Expanded(child:Mini(label:'SPENT',value:f.format(s.expenses),color:const Color(0xffff9e9e)))])])),const SizedBox(height:20),Row(children:[Text('Recent activity',style:Theme.of(c).textTheme.titleLarge),const Spacer(),TextButton(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>const Transactions())),child:const Text('See all'))]),if(s.transactions.isEmpty) Empty(onDemo:s.demo) else ...s.transactions.take(4).map((t)=>TxnTile(t:t,onEdit:()=>showTxn(c,t))),const SizedBox(height:90)]);}}
class Mini extends StatelessWidget { const Mini({super.key,required this.label,required this.value,required this.color}); final String label,value;final Color color;@override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:TextStyle(color:color,fontSize:11,fontWeight:FontWeight.bold)),Text(value,style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.bold))]);}
class Transactions extends StatefulWidget { const Transactions({super.key}); @override State<Transactions> createState()=>_TransactionsState();} class _TransactionsState extends State<Transactions>{String query='';String cat='All';@override Widget build(BuildContext c){final s=c.watch<FinanceStore>();final cats=['All',...{...s.transactions.map((x)=>x.category)}];final list=s.transactions.where((t)=>(cat=='All'||t.category==cat)&&t.title.toLowerCase().contains(query.toLowerCase())).toList();return Scaffold(floatingActionButton:FloatingActionButton.extended(onPressed:()=>showTxn(c,null),icon:const Icon(Icons.add),label:const Text('Add')),body:ListView(padding:const EdgeInsets.all(20),children:[Text('Transactions',style:Theme.of(c).textTheme.headlineMedium),const SizedBox(height:16),TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search your history',border:OutlineInputBorder(borderRadius:BorderRadius.all(Radius.circular(18)))),),const SizedBox(height:12),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:cats.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(x),selected:cat==x,onSelected:(_)=>setState(()=>cat=x)))).toList())),const SizedBox(height:14),if(list.isEmpty) Empty(onDemo:s.demo) else ...list.map((t)=>TxnTile(t:t,onEdit:()=>showTxn(c,t))),const SizedBox(height:80)]));}}
class Analytics extends StatelessWidget{const Analytics({super.key});@override Widget build(BuildContext c){final s=c.watch<FinanceStore>(); final entries=s.spending.entries.toList();return ListView(padding:const EdgeInsets.all(20),children:[Text('Monthly insights',style:Theme.of(c).textTheme.headlineMedium),const SizedBox(height:8),const Text('Where your money went this month'),const SizedBox(height:26),SizedBox(height:240,child:entries.isEmpty?Empty(onDemo:s.demo):PieChart(PieChartData(sections:entries.asMap().entries.map((e){final colors=[Colors.teal,Colors.orange,Colors.purple,Colors.blue,Colors.pink];return PieChartSectionData(value:e.value.value,title:'${e.value.key}\n${e.value.value.toStringAsFixed(0)}',color:colors[e.key%colors.length],radius:86,titleStyle:const TextStyle(fontSize:11,color:Colors.white,fontWeight:FontWeight.bold));}).toList()))),const SizedBox(height:26),Text('Income vs expenses',style:Theme.of(c).textTheme.titleLarge),const SizedBox(height:14),SizedBox(height:180,child:BarChart(BarChartData(borderData:FlBorderData(show:false),titlesData:const FlTitlesData(show:false),barGroups:[BarChartGroupData(x:0,barRods:[BarChartRodData(toY:s.income,color:Colors.teal,width:42,borderRadius:BorderRadius.circular(8))]),BarChartGroupData(x:1,barRods:[BarChartRodData(toY:s.expenses,color:Colors.orange,width:42,borderRadius:BorderRadius.circular(8))])])))]);}}
class Budget extends StatelessWidget {
  const Budget({super.key});

  @override
  Widget build(BuildContext c) {
    final s = c.watch<FinanceStore>();
    final p = s.budget == 0
        ? 0.0
        : (s.expenses / s.budget).clamp(0.0, 1.0).toDouble();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Spending plan', style: Theme.of(c).textTheme.headlineMedium),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${(p * 100).round()}% of monthly budget used',
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: p,
                  minHeight: 14,
                  borderRadius: BorderRadius.circular(10),
                  color: p > .8 ? Colors.orange : Colors.teal,
                ),
                const SizedBox(height: 18),
                Text(
                  'RM ${s.expenses.toStringAsFixed(0)} spent of RM ${s.budget.toStringAsFixed(0)}',
                ),
                if (p > .8)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Heads up: you are approaching your limit.',
                      style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () async {
            final v = await amountDialog(c, 'Set monthly budget', s.budget);
            if (v != null) s.setBudget(v);
          },
          icon: const Icon(Icons.edit),
          label: const Text('Adjust budget'),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: s.demo,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Load portfolio demo data'),
        ),
      ],
    );
  }
}
class TxnTile extends StatelessWidget{const TxnTile({super.key,required this.t,required this.onEdit});final Txn t;final VoidCallback onEdit;@override Widget build(BuildContext c)=>Card(child:ListTile(onTap:onEdit,leading:CircleAvatar(backgroundColor:t.income?Colors.teal.shade100:Colors.orange.shade100,child:Icon(t.income?Icons.south_west:Icons.north_east,color:t.income?Colors.teal:Colors.orange)),title:Text(t.title),subtitle:Text('${t.category} · ${DateFormat.MMMd().format(t.date)}'),trailing:Text('${t.income?'+':'-'}RM ${t.amount.toStringAsFixed(0)}',style:TextStyle(fontWeight:FontWeight.bold,color:t.income?Colors.teal:Colors.orange))));}
class Empty extends StatelessWidget{const Empty({super.key,required this.onDemo});final Future<void> Function() onDemo;@override Widget build(BuildContext c)=>Padding(padding:const EdgeInsets.all(32),child:Column(children:[const Icon(Icons.account_balance_wallet_outlined,size:48),const SizedBox(height:12),const Text('Nothing here yet'),TextButton(onPressed:onDemo,child:const Text('Load demo data'))]));}
Future<double?> amountDialog(BuildContext c,String title,double initial) async {final controller=TextEditingController(text:initial.toStringAsFixed(0));return showDialog<double>(context:c,builder:(c)=>AlertDialog(title:Text(title),content:TextField(controller:controller,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Amount')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,double.tryParse(controller.text)),child:const Text('Save'))]));}
void showTxn(BuildContext c,Txn? old){final form=GlobalKey<FormState>();final title=TextEditingController(text:old?.title);final amount=TextEditingController(text:old?.amount.toString());var income=old?.income??false;var category=old?.category??'Food';showModalBottomSheet(context:c,isScrollControlled:true,builder:(ctx)=>Padding(padding:EdgeInsets.fromLTRB(20,20,20,20+MediaQuery.of(ctx).viewInsets.bottom),child:StatefulBuilder(builder:(ctx,set)=>Form(key:form,child:Wrap(children:[Text(old==null?'Add transaction':'Edit transaction',style:Theme.of(ctx).textTheme.titleLarge),TextFormField(controller:title,decoration:const InputDecoration(labelText:'Description'),validator:(v)=>v==null||v.trim().isEmpty?'Enter a description':null),TextFormField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Amount'),validator:(v)=>double.tryParse(v??'')==null?'Enter a valid amount':null),DropdownButtonFormField(value:category,items:['Food','Transport','Bills','Shopping','Health','Income'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>set(()=>category=v!)),SwitchListTile(value:income,onChanged:(v)=>set(()=>income=v),title:const Text('This is income')),Row(children:[if(old!=null)TextButton(onPressed:()async{await c.read<FinanceStore>().remove(old.id);if(ctx.mounted)Navigator.pop(ctx);},child:const Text('Delete',style:TextStyle(color:Colors.red))),const Spacer(),FilledButton(onPressed:()async{if(!form.currentState!.validate())return;await c.read<FinanceStore>().upsert(Txn(id:old?.id??DateTime.now().microsecondsSinceEpoch.toString(),title:title.text.trim(),amount:double.parse(amount.text),date:old?.date??DateTime.now(),category:income?'Income':category,income:income));if(ctx.mounted)Navigator.pop(ctx);},child:const Text('Save'))])])))));}
