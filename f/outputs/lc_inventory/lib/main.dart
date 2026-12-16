import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cross_file/cross_file.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ink = Color(0xFF20231F);
const _muted = Color(0xFF85877F);
const _green = Color(0xFF52664B);
const _paper = Color(0xFFF7F6F2);

void main() => runApp(const LCInventoryApp());

class LCInventoryApp extends StatelessWidget {
  const LCInventoryApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'LC Inventory',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: _paper,
          colorScheme: ColorScheme.fromSeed(seedColor: _green),
          fontFamily: 'Roboto',
          appBarTheme: const AppBarTheme(backgroundColor: _paper, foregroundColor: _ink),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        home: const InventoryHome(),
      );
}

class InventoryItem {
  InventoryItem({required this.id, required this.name, required this.category, required this.room,
    required this.value, required this.purchaseDate, this.warrantyDate, this.photoPath, this.receiptPath});

  final String id;
  final String name;
  final String category;
  final String room;
  final double value;
  final DateTime purchaseDate;
  final DateTime? warrantyDate;
  final String? photoPath;
  final String? receiptPath;

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'category': category, 'room': room, 'value': value,
    'purchaseDate': purchaseDate.toIso8601String(), 'warrantyDate': warrantyDate?.toIso8601String(),
    'photoPath': photoPath, 'receiptPath': receiptPath,
  };

  factory InventoryItem.fromJson(Map<String, dynamic> json) => InventoryItem(
    id: json['id'], name: json['name'], category: json['category'], room: json['room'],
    value: (json['value'] as num).toDouble(), purchaseDate: DateTime.parse(json['purchaseDate']),
    warrantyDate: json['warrantyDate'] == null ? null : DateTime.parse(json['warrantyDate']),
    photoPath: json['photoPath'], receiptPath: json['receiptPath'],
  );
}

const _categories = ['All items', 'Electronics', 'Furniture', 'Kitchen', 'Appliances', 'Other'];

class InventoryHome extends StatefulWidget {
  const InventoryHome({super.key});
  @override
  State<InventoryHome> createState() => _InventoryHomeState();
}

class _InventoryHomeState extends State<InventoryHome> {
  List<InventoryItem> _items = [];
  bool _loading = true;
  String _category = 'All items';
  String _query = '';
  bool _searching = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('lc_inventory_items');
    if (raw != null) {
      try { _items = (jsonDecode(raw) as List).map((e) => InventoryItem.fromJson(e)).toList(); }
      catch (_) { _items = []; }
    } else {
      _items = [
        InventoryItem(id: 'seed1', name: 'Vintage desk lamp', category: 'Furniture', room: 'Office', value: 245, purchaseDate: DateTime(2025, 7, 12), warrantyDate: DateTime(2027, 7, 12)),
        InventoryItem(id: 'seed2', name: 'Wireless headphones', category: 'Electronics', room: 'Bedroom', value: 189, purchaseDate: DateTime(2025, 10, 4), warrantyDate: DateTime(2026, 12, 28)),
        InventoryItem(id: 'seed3', name: 'Ceramic dinner set', category: 'Kitchen', room: 'Kitchen', value: 96, purchaseDate: DateTime(2024, 11, 19)),
      ];
      await _save();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lc_inventory_items', jsonEncode(_items.map((e) => e.toJson()).toList()));
  }

  List<InventoryItem> get _visibleItems => _items.where((item) {
    final matchesCategory = _category == 'All items' || item.category == _category;
    final matchesQuery = '${item.name} ${item.room} ${item.category}'.toLowerCase().contains(_query.toLowerCase());
    return matchesCategory && matchesQuery;
  }).toList();

  int get _warrantiesSoon => _items.where((e) {
    if (e.warrantyDate == null) return false;
    final days = e.warrantyDate!.difference(DateTime.now()).inDays;
    return days >= 0 && days <= 30;
  }).length;

  Future<void> _addItem() async {
    final item = await showModalBottomSheet<InventoryItem>(
      context: context, isScrollControlled: true, useSafeArea: true,
      backgroundColor: _paper,
      builder: (_) => const AddItemSheet(),
    );
    if (item != null) { setState(() => _items.insert(0, item)); await _save(); }
  }

  Future<void> _delete(InventoryItem item) async {
    setState(() => _items.removeWhere((e) => e.id == item.id));
    await _save();
  }

  Future<void> _export() async {
    String cell(Object? value) => '"${(value?.toString() ?? '').replaceAll('"', '""')}"';
    final rows = <String>[
      ['Name', 'Category', 'Room', 'Value', 'Purchase date', 'Warranty date'].map(cell).join(','),
      ..._items.map((e) => [e.name, e.category, e.room, e.value.toStringAsFixed(2), _date(e.purchaseDate), e.warrantyDate == null ? '' : _date(e.warrantyDate!)].map(cell).join(',')),
    ];
    final directory = await getApplicationDocumentsDirectory();
    final report = File('${directory.path}/lc_inventory_report.csv');
    await report.writeAsString(rows.join('\n'));
    await SharePlus.instance.share(ShareParams(files: [XFile(report.path, mimeType: 'text/csv')], subject: 'LC Inventory report'));
  }

  @override
  Widget build(BuildContext context) {
    final items = _visibleItems;
    final total = _items.fold<double>(0, (sum, item) => sum + item.value);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: _searching
            ? TextField(autofocus: true, decoration: const InputDecoration(hintText: 'Search your home'), onChanged: (v) => setState(() => _query = v))
            : Row(children: [
                Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFFE8EBDD), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.home_work_outlined, color: _green, size: 21)),
                const SizedBox(width: 10), const Text('LC Inventory', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 21, letterSpacing: -.5)),
              ]),
        actions: [
          IconButton(onPressed: () => setState(() { _searching = !_searching; if (!_searching) _query = ''; }), icon: Icon(_searching ? Icons.close : Icons.search_rounded)),
          IconButton(onPressed: _export, tooltip: 'Export report', icon: const Icon(Icons.ios_share_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : SafeArea(
        top: false,
        child: Column(children: [
          Expanded(child: CustomScrollView(slivers: [
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Your home,', style: TextStyle(fontSize: 31, fontWeight: FontWeight.w700, letterSpacing: -1.2, height: 1.08)),
                const Text('well kept.', style: TextStyle(fontSize: 31, fontWeight: FontWeight.w700, letterSpacing: -1.2, height: 1.08, color: _green)),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: _SummaryCard(label: 'TOTAL VALUE', value: '\$${total.toStringAsFixed(0)}', icon: Icons.account_balance_wallet_outlined, tint: const Color(0xFFE9EDDF))),
                  const SizedBox(width: 11),
                  Expanded(child: _SummaryCard(label: 'ITEMS TRACKED', value: '${_items.length}', icon: Icons.inventory_2_outlined, tint: const Color(0xFFF1E9DC))),
                ]),
                if (_warrantiesSoon > 0) ...[
                  const SizedBox(height: 12),
                  Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFFF3EADB), borderRadius: BorderRadius.circular(16)), child: Row(children: [const Icon(Icons.notifications_none_rounded, color: Color(0xFF9C713B), size: 20), const SizedBox(width: 10), Expanded(child: Text('$_warrantiesSoon warranty${_warrantiesSoon == 1 ? '' : 'ies'} ending in the next 30 days', style: const TextStyle(fontSize: 13, color: _ink, fontWeight: FontWeight.w500)))])),
                ],
                const SizedBox(height: 25),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Your belongings', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -.3)), Text('${items.length} items', style: const TextStyle(color: _muted, fontSize: 13))]),
                const SizedBox(height: 13),
                SizedBox(height: 38, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _categories.length, separatorBuilder: (_, __) => const SizedBox(width: 8), itemBuilder: (context, index) {
                  final category = _categories[index]; final selected = _category == category;
                  return ChoiceChip(label: Text(category), selected: selected, onSelected: (_) => setState(() => _category = category), showCheckmark: false, backgroundColor: Colors.white, selectedColor: _green, labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: selected ? Colors.white : _muted), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: selected ? _green : const Color(0xFFE8E7E1))));
                })),
              ]),
            )),
            if (items.isEmpty) SliverFillRemaining(hasScrollBody: false, child: Center(child: Padding(padding: const EdgeInsets.only(bottom: 50), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.search_off_rounded, size: 38, color: _muted), const SizedBox(height: 10), Text(_items.isEmpty ? 'Your inventory starts here' : 'No matching items', style: const TextStyle(fontWeight: FontWeight.w600, color: _ink)), const SizedBox(height: 5), const Text('Add something you want to keep track of.', style: TextStyle(color: _muted, fontSize: 13))]))))
            else SliverPadding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), sliver: SliverList(delegate: SliverChildBuilderDelegate((context, index) {
              final item = items[index];
              return Padding(padding: const EdgeInsets.only(bottom: 11), child: _ItemCard(item: item, onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, backgroundColor: _paper, builder: (_) => ItemDetailsSheet(item: item, onDelete: () => _delete(item)))));
            }, childCount: items.length))),
          ])),
          Container(padding: const EdgeInsets.fromLTRB(20, 10, 20, 12), decoration: const BoxDecoration(color: _paper, border: Border(top: BorderSide(color: Color(0xFFECEBE6)))), child: SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(onPressed: _addItem, icon: const Icon(Icons.add_rounded), label: const Text('Add an item', style: TextStyle(fontWeight: FontWeight.w600)), style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))))))
        ]),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value, required this.icon, required this.tint});
  final String label, value; final IconData icon; final Color tint;
  @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFECEBE6))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 33, height: 33, decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 18, color: _green)), const SizedBox(height: 12), Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.7)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: _muted, fontSize: 9, letterSpacing: .65, fontWeight: FontWeight.w600))]));
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onTap});
  final InventoryItem item; final VoidCallback onTap;
  @override Widget build(BuildContext context) => Material(color: Colors.white, borderRadius: BorderRadius.circular(18), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(18), child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFECEBE6))), child: Row(children: [
    _Photo(path: item.photoPath, category: item.category, size: 70), const SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: _ink)), const SizedBox(height: 5), Text('${item.room}  ·  ${item.category}', style: const TextStyle(color: _muted, fontSize: 12)), const SizedBox(height: 9), Text('\$${item.value.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _green))])), const Icon(Icons.chevron_right_rounded, size: 20, color: _muted),
  ]))));
}

class _Photo extends StatelessWidget {
  const _Photo({required this.path, required this.category, this.size = 90});
  final String? path; final String category; final double size;
  IconData get _icon => switch (category) {'Electronics' => Icons.headphones_rounded, 'Furniture' => Icons.chair_alt_rounded, 'Kitchen' => Icons.dining_rounded, 'Appliances' => Icons.kitchen_rounded, _ => Icons.inventory_2_outlined};
  @override Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(14), child: Container(width: size, height: size, color: const Color(0xFFEDEFE8), child: path != null && File(path!).existsSync() ? Image.file(File(path!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(_icon, color: _green, size: size * .35)) : Icon(_icon, color: _green, size: size * .35)));
}

class AddItemSheet extends StatefulWidget {
  const AddItemSheet({super.key});
  @override State<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<AddItemSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(); final _room = TextEditingController(); final _value = TextEditingController();
  String _category = 'Electronics'; DateTime _purchase = DateTime.now(); DateTime? _warranty; XFile? _photo, _receipt; bool _saving = false;

  Future<void> _pick(bool receipt, ImageSource source) async {
    final result = await ImagePicker().pickImage(source: source, imageQuality: 82, maxWidth: 1600);
    if (mounted && result != null) setState(() { if (receipt) { _receipt = result; } else { _photo = result; } });
  }

  Future<void> _pickDate(bool warranty) async {
    final now = DateTime.now();
    final value = await showDatePicker(context: context, initialDate: warranty ? (_warranty ?? now) : _purchase, firstDate: DateTime(2000), lastDate: DateTime(now.year + 30));
    if (value != null) setState(() { if (warranty) { _warranty = value; } else { _purchase = value; } });
  }

  Future<void> _imageMenu(bool receipt) async {
    await showModalBottomSheet<void>(context: context, builder: (ctx) => SafeArea(child: Wrap(children: [ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from photos'), onTap: () { Navigator.pop(ctx); _pick(receipt, ImageSource.gallery); }), ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Take a photo'), onTap: () { Navigator.pop(ctx); _pick(receipt, ImageSource.camera); })])));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    Future<String?> save(XFile? file) async {
      if (file == null) return null;
      final dir = await getApplicationDocumentsDirectory();
      final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
      return (await File(file.path).copy('${dir.path}/inventory_${DateTime.now().microsecondsSinceEpoch}.$ext')).path;
    }
    final item = InventoryItem(id: DateTime.now().microsecondsSinceEpoch.toString(), name: _name.text.trim(), category: _category, room: _room.text.trim(), value: double.parse(_value.text.replaceAll(',', '.')), purchaseDate: _purchase, warrantyDate: _warranty, photoPath: await save(_photo), receiptPath: await save(_receipt));
    if (mounted) Navigator.pop(context, item);
  }

  @override Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(left: 20, right: 20, top: 8, bottom: MediaQuery.of(context).viewInsets.bottom + 20), child: Form(key: _form, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFD8D8D0), borderRadius: BorderRadius.circular(4)))), const SizedBox(height: 20),
    const Text('Add to your home', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.6)), const SizedBox(height: 5), const Text('Keep the details somewhere you can find them.', style: TextStyle(color: _muted, fontSize: 13)), const SizedBox(height: 20),
    Row(children: [Expanded(child: _PhotoButton(title: 'Item photo', file: _photo, icon: Icons.add_a_photo_outlined, onTap: () => _imageMenu(false))), const SizedBox(width: 11), Expanded(child: _PhotoButton(title: 'Receipt', file: _receipt, icon: Icons.receipt_long_outlined, onTap: () => _imageMenu(true)))]), const SizedBox(height: 17),
    _field(_name, 'Item name', 'e.g. Standing desk'), const SizedBox(height: 11),
    Row(children: [Expanded(child: DropdownButtonFormField<String>(value: _category, decoration: const InputDecoration(labelText: 'Category'), items: _categories.skip(1).map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => _category = v!))), const SizedBox(width: 10), Expanded(child: _field(_room, 'Room', 'e.g. Living room'))]), const SizedBox(height: 11),
    _field(_value, 'Purchase price', '0.00', numeric: true), const SizedBox(height: 13),
    Row(children: [Expanded(child: _DateButton(label: 'PURCHASED', value: _date(_purchase), onTap: () => _pickDate(false))), const SizedBox(width: 10), Expanded(child: _DateButton(label: 'WARRANTY ENDS', value: _warranty == null ? 'Add date' : _date(_warranty!), onTap: () => _pickDate(true)))]), const SizedBox(height: 18),
    SizedBox(width: double.infinity, height: 51, child: FilledButton(onPressed: _saving ? null : _submit, style: FilledButton.styleFrom(backgroundColor: _green, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))), child: Text(_saving ? 'Saving…' : 'Save item', style: const TextStyle(fontWeight: FontWeight.w600)))),
  ]))));

  Widget _field(TextEditingController controller, String label, String hint, {bool numeric = false}) => TextFormField(controller: controller, keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text, decoration: InputDecoration(labelText: label, hintText: hint), validator: (value) { if (value == null || value.trim().isEmpty) return 'Required'; if (numeric && double.tryParse(value.replaceAll(',', '.')) == null) return 'Enter a valid amount'; return null; });
}

class _PhotoButton extends StatelessWidget {
  const _PhotoButton({required this.title, required this.file, required this.icon, required this.onTap});
  final String title; final XFile? file; final IconData icon; final VoidCallback onTap;
  @override Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(15), child: Container(height: 83, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE6E5DF))), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(file == null ? icon : Icons.check_circle_outline, color: _green, size: 20), const SizedBox(width: 8), Text(file == null ? title : '$title added', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))])));
}

class _DateButton extends StatelessWidget {
  const _DateButton({required this.label, required this.value, required this.onTap});
  final String label, value; final VoidCallback onTap;
  @override Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(color: _muted, fontSize: 9, letterSpacing: .55, fontWeight: FontWeight.w600)), const SizedBox(height: 6), Row(children: [const Icon(Icons.calendar_today_outlined, size: 14, color: _green), const SizedBox(width: 7), Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))])])));
}

class ItemDetailsSheet extends StatelessWidget {
  const ItemDetailsSheet({super.key, required this.item, required this.onDelete});
  final InventoryItem item; final VoidCallback onDelete;
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 15, 20, 24), child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFD8D8D0), borderRadius: BorderRadius.circular(4)))), const SizedBox(height: 18),
    ClipRRect(borderRadius: BorderRadius.circular(20), child: Container(width: double.infinity, height: 190, color: const Color(0xFFEDEFE8), child: item.photoPath != null && File(item.photoPath!).existsSync() ? Image.file(File(item.photoPath!), fit: BoxFit.cover) : Icon(Icons.inventory_2_outlined, size: 54, color: _green.withValues(alpha: .75)))),
    const SizedBox(height: 18), Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 24, letterSpacing: -.7)), const SizedBox(height: 5), Text('${item.category} · ${item.room}', style: const TextStyle(color: _muted)), const SizedBox(height: 18),
    _DetailRow(label: 'Current value', value: '\$${item.value.toStringAsFixed(2)}'), _DetailRow(label: 'Purchased', value: _date(item.purchaseDate)), _DetailRow(label: 'Warranty ends', value: item.warrantyDate == null ? 'Not set' : _date(item.warrantyDate!)),
    if (item.receiptPath != null && File(item.receiptPath!).existsSync()) ...[const SizedBox(height: 13), const Text('RECEIPT', style: TextStyle(fontSize: 10, letterSpacing: .8, color: _muted, fontWeight: FontWeight.w600)), const SizedBox(height: 8), ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(File(item.receiptPath!), height: 190, width: double.infinity, fit: BoxFit.cover))],
    const SizedBox(height: 18), SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () { Navigator.pop(context); onDelete(); }, icon: const Icon(Icons.delete_outline_rounded), label: const Text('Remove item'), style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF9D4F45), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), side: const BorderSide(color: Color(0xFFE8D6D2)), padding: const EdgeInsets.symmetric(vertical: 14)))),
  ])));
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value}); final String label, value;
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 11), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: const TextStyle(color: _muted, fontSize: 13)), Text(value, style: const TextStyle(color: _ink, fontWeight: FontWeight.w600, fontSize: 13))]));
}

String _date(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
