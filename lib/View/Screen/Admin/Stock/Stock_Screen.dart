import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../Controller/Stock_Controller.dart';
import '../../../../Service/Sale_Bill_Pdf.dart';
import '../../../../Service/Stock_Export.dart';
import '../../../Common/Get_storage_data.dart';
import '../../../Common/Toast.dart';
import '../../../Constant/App_Colors.dart';
import '../../../Constant/App_Font.dart';
import '../../../Utills/Global.dart';
import '../../../Widget/App_Buttons.dart';
import '../../../Widget/Custom_Appbar.dart';
import '../../../Widget/Custom_Spin_Loader.dart';

/// Stock inventory: Items, Inward, Issue to lot, Ready stock, Sale bills.
class StockScreen extends StatelessWidget {
  /// [tab] opens just that one part (the side menu has a page for each, like the website):
  /// 0 Items, 1 Inward, 2 Issue to lot, 3 Ready stock, 4 Sale bills. Null shows all with tabs.
  StockScreen({super.key, this.tab});

  final int? tab;

  final StockController c = Get.put(StockController());

  static const _tabs = ['Items', 'Inward', 'Issue to lot', 'Ready stock', 'Sale bills'];
  static const _titles = ['Stock', 'Purchase / inward', 'Issue to lot', 'Ready stock', 'Sale bills'];

  Widget _tabBody(int i) => [_ItemsTab(c: c), _InwardTab(c: c), _IssueTab(c: c), _ReadyTab(c: c), _SalesTab(c: c)][i];

  /// One page of the stock module (no tab bar).
  Widget _single(int i) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.bgCream),
        const FigmaBackgroundBlur(),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: commonAppBar(
            title: _titles[i],
            actions: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Download Excel',
                icon: const Icon(Icons.download, color: AppColors.iconColor),
                onPressed: () => exportStockTab(c, i),
              ),
              IconButton(icon: const Icon(Icons.refresh, color: AppColors.iconColor), onPressed: c.refreshAll),
            ]),
          ),
          body: Column(children: [_SummaryStrip(c: c), Expanded(child: _tabBody(i))]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (tab != null) return _single(tab!);
    return DefaultTabController(
      length: _tabs.length,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AppColors.bgCream),
          const FigmaBackgroundBlur(),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: commonAppBar(
              title: 'Stock',
              actions: Row(mainAxisSize: MainAxisSize.min, children: [
                // downloads the tab that is open
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Download Excel',
                    icon: const Icon(Icons.download, color: AppColors.iconColor),
                    onPressed: () => exportStockTab(c, DefaultTabController.of(context).index),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, color: AppColors.iconColor),
                  onPressed: c.refreshAll,
                ),
              ]),
            ),
            body: Column(
              children: [
                _SummaryStrip(c: c),
                Material(
                  color: Colors.transparent,
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: AppColors.titleColor,
                    unselectedLabelColor: AppColors.hintTextColor,
                    indicatorColor: AppColors.floatingBtnColor,
                    labelStyle: TextStyle(fontFamily: FontFamily.hanKenBold, fontSize: 14),
                    unselectedLabelStyle: TextStyle(fontFamily: FontFamily.hanKenMedium, fontSize: 14),
                    tabs: _tabs.map((t) => Tab(text: t)).toList(),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _ItemsTab(c: c),
                      _InwardTab(c: c),
                      _IssueTab(c: c),
                      _ReadyTab(c: c),
                      _SalesTab(c: c),
                    ],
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

/* ------------------------------------------------------------------ shared bits */

/// Closes the top sheet / dialog / page. Not Get.back(): while a toast is showing,
/// Get.back() only closes the toast and leaves the form open.
void _close([dynamic result]) => Get.key.currentState?.pop(result);

TextStyle _t(double size, {bool bold = false, Color? color}) => TextStyle(
      fontSize: size,
      fontFamily: bold ? FontFamily.hanKenBold : FontFamily.hanKenMedium,
      color: color ?? AppColors.titleColor,
    );

Widget _card({required Widget child, VoidCallback? onTap, Color? color}) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8DFD4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(14), child: child),
      ),
    );

Widget _empty(String text) => ListView(children: [
      const SizedBox(height: 80),
      Center(child: Text(text, textAlign: TextAlign.center, style: _t(15, color: AppColors.hintTextColor))),
    ]);

Widget _searchBox(TextEditingController ctl, String hint, VoidCallback onSearch) {
  Timer? debounce;
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: TextField(
      controller: ctl,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => onSearch(),
      onChanged: (_) {
        debounce?.cancel();
        debounce = Timer(const Duration(milliseconds: 450), onSearch);
      },
      decoration: _dec(hint).copyWith(prefixIcon: const Icon(Icons.search, color: AppColors.hintTextColor)),
    ),
  );
}

InputDecoration _dec(String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: _t(14, color: AppColors.hintTextColor),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE8DFD4))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFE8DFD4))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.goldLine)),
    );

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(text, style: _t(13, bold: true, color: AppColors.textColor)),
    );

Widget _field(TextEditingController ctl, String label, {String hint = '', bool number = false, int maxLines = 1}) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      TextField(
        controller: ctl,
        maxLines: maxLines,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
        decoration: _dec(hint),
      ),
    ]);

Widget _dropdown<T>({required String label, required T? value, required Map<T, String> options, required ValueChanged<T?> onChanged}) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      DropdownButtonFormField<T>(
        value: value,
        isExpanded: true,
        decoration: _dec('Select'),
        items: options.entries
            .map((e) => DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis, style: _t(14))))
            .toList(),
        onChanged: onChanged,
      ),
    ]);

class _DateField extends StatelessWidget {
  const _DateField({required this.date});
  final Rx<DateTime> date;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Date'),
      Obx(() => InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: date.value,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 1)),
              );
              if (d != null) date.value = d;
            },
            child: InputDecorator(
              decoration: _dec('').copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18)),
              child: Text(fmtDate(isoDay(date.value)), style: _t(14)),
            ),
          )),
    ]);
  }
}

Widget _saveButton(StockController c, String label, Future<void> Function() onSave) => Padding(
      padding: const EdgeInsets.only(top: 20),
      child: SizedBox(
        width: double.infinity,
        child: Obx(() => appPrimaryButton(c.saving.value ? 'Saving...' : label, c.saving.value ? null : onSave)),
      ),
    );

Future<void> _sheet(String title, List<Widget> children) => Get.bottomSheet(
      SafeArea(
        child: Container(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(Get.context!).viewInsets.bottom),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(child: Text(title, style: _t(18, bold: true))),
                IconButton(onPressed: _close, icon: const Icon(Icons.close)),
              ]),
              ...children,
            ]),
          ),
        ),
      ),
      isScrollControlled: true,
    );

Future<bool> _confirmDelete(String title, String body) async {
  final ok = await Get.dialog<bool>(AlertDialog(
    title: Text(title, style: _t(17, bold: true)),
    content: Text(body, style: _t(14, color: AppColors.textColor)),
    actions: [
      Row(children: [
        Expanded(child: appSecondaryButton('Cancel', () => _close(false))),
        const SizedBox(width: 12),
        Expanded(child: appPrimaryButton('Yes, Delete', () => _close(true))),
      ]),
    ],
  ));
  return ok == true;
}

Widget _fab(String label, VoidCallback onTap) => Positioned(
      right: 16,
      bottom: 16,
      child: FloatingActionButton.extended(
        heroTag: label,
        backgroundColor: AppColors.floatingBtnColor,
        onPressed: onTap,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(label, style: _t(14, bold: true, color: Colors.white)),
      ),
    );

/// Pick a stock item (bottom sheet list with search).
Future<Map<String, dynamic>?> _pickItem(StockController c) async {
  final q = ''.obs;
  return Get.bottomSheet<Map<String, dynamic>>(
    Container(
      height: Get.height * 0.75,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
      ),
      child: Column(children: [
        Text('Select item', style: _t(18, bold: true)),
        const SizedBox(height: 10),
        TextField(onChanged: (v) => q.value = v.toLowerCase(), decoration: _dec('Search item')),
        const SizedBox(height: 8),
        Expanded(
          child: Obx(() {
            final list = c.items.where((i) => '${i['name']}'.toLowerCase().contains(q.value)).toList();
            if (list.isEmpty) return _empty('No items. Add one in the Items tab.');
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => ListTile(
                title: Text('${list[i]['name']}', style: _t(15, bold: true)),
                subtitle: Text('In stock: ${fmtQty(list[i]['balance'])} ${list[i]['unit']}', style: _t(13, color: AppColors.hintTextColor)),
                onTap: () => _close(list[i]),
              ),
            );
          }),
        ),
      ]),
    ),
    isScrollControlled: true,
  );
}

/* ------------------------------------------------------------------ summary */

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.c});
  final StockController c;

  Widget _tile(String label, String value, {Color? bg}) => Container(
        width: 150,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg ?? Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE8DFD4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(), style: _t(10.5, color: AppColors.hintTextColor)),
          const SizedBox(height: 4),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(19, bold: true)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final s = c.summary.value;
      if (s == null) return const SizedBox(height: 8);
      final low = (s['lowStock'] as List?)?.length ?? 0;
      final sales = s['salesThisMonth'] as Map? ?? {};
      return SizedBox(
        height: 94,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 6, 4),
          children: [
            _tile('Fabric in stock', '${fmtQty(s['fabricMeters'])} m'),
            _tile('Stock value', fmtMoney(s['stockValue'])),
            _tile('Low stock items', '$low', bg: low > 0 ? const Color(0xFFFFF4ED) : null),
            _tile('Ready goods', '${fmtQty(s['readyPcs'])} pcs', bg: const Color(0xFFF1F8F1)),
            _tile('Sales this month', fmtMoney(sales['amount'])),
          ],
        ),
      );
    });
  }
}

/* ------------------------------------------------------------------ items */

class _ItemsTab extends StatelessWidget {
  const _ItemsTab({required this.c});
  final StockController c;

  void _openForm([Map<String, dynamic>? item]) {
    final name = TextEditingController(text: item?['name'] ?? '');
    final minQty = TextEditingController(text: item == null ? '' : fmtQty(item['minQty']));
    final rate = TextEditingController(text: item == null ? '' : fmtQty(item['rate']));
    final note = TextEditingController(text: item?['note'] ?? '');
    final category = (item?['category'] as String? ?? 'fabric').obs;
    final unit = (item?['unit'] as String? ?? 'meter').obs;
    _sheet(item == null ? 'Add item' : 'Edit item', [
      _field(name, 'Item name *', hint: 'e.g. Cotton white 58"'),
      Obx(() => _dropdown<String>(
            label: 'Category',
            value: category.value,
            options: stockCategories,
            onChanged: (v) => category.value = v ?? 'fabric',
          )),
      Obx(() => _dropdown<String>(
            label: 'Unit',
            value: unit.value,
            options: {for (final u in stockUnits) u: u[0].toUpperCase() + u.substring(1)},
            onChanged: (v) => unit.value = v ?? 'meter',
          )),
      Row(children: [
        Expanded(child: _field(minQty, 'Low stock limit', hint: '0', number: true)),
        const SizedBox(width: 10),
        Expanded(child: _field(rate, 'Rate (₹)', hint: '0', number: true)),
      ]),
      _field(note, 'Note'),
      _saveButton(c, item == null ? 'Add item' : 'Save', () async {
        if (name.text.trim().isEmpty) {
          Get.snackbar('Required', 'Item name is required', snackPosition: SnackPosition.BOTTOM);
          return;
        }
        final saved = await c.saveItem({
          'name': name.text.trim(),
          'category': category.value,
          'unit': unit.value,
          'minQty': minQty.text.trim(),
          'rate': rate.text.trim(),
          'note': note.text.trim(),
        }, id: item?['_id']);
        if (saved) _close();
      }),
    ]);
  }

  /// Every purchase and issue of one item, newest first, with the running balance.
  Future<void> _openHistory(Map<String, dynamic> item) async {
    final data = await c.itemHistory(item['_id']);
    if (data == null) return;
    final entries = (data['entries'] as List? ?? []).cast<Map>();
    final unit = item['unit'];
    _sheet('${item['name']}', [
      Text(
        'In ${fmtQty(item['inward'])} · Given to lots ${fmtQty(item['issued'])} · Balance ${fmtQty(item['balance'])} $unit',
        style: _t(13, color: AppColors.textColor),
      ),
      const Divider(height: 24),
      if (entries.isEmpty) Text('No entries yet.', style: _t(14, color: AppColors.hintTextColor)),
      for (final e in entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  e['type'] == 'in'
                      ? [
                          'Purchase',
                          if ('${e['supplier'] ?? ''}'.isNotEmpty) '— ${e['supplier']}',
                          if ('${e['billNo'] ?? ''}'.isNotEmpty) '(${e['billNo']})',
                        ].join(' ')
                      : [
                          'Lot ${e['lotNo']}',
                          if ('${e['dNo'] ?? ''}'.isNotEmpty) 'D.No ${e['dNo']}',
                        ].join(' · '),
                  style: _t(14, bold: true),
                ),
                Text(fmtDate(e['date']), style: _t(12, color: AppColors.hintTextColor)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(
                '${e['type'] == 'in' ? '+' : '-'}${fmtQty(e['qty'])}',
                style: _t(15, bold: true, color: e['type'] == 'in' ? AppColors.greenColor : const Color(0xFFC2410C)),
              ),
              Text('Balance ${fmtQty(e['balance'])}', style: _t(12, color: AppColors.hintTextColor)),
            ]),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        _searchBox(c.itemSearch, 'Search item', c.loadItems),
        SizedBox(
          height: 40,
          child: Obx(() => ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: {'': 'All', ...stockCategories}.entries
                    .map((e) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(e.value),
                            selected: c.itemCategory.value == e.key,
                            onSelected: (_) {
                              c.itemCategory.value = e.key;
                              c.loadItems();
                            },
                          ),
                        ))
                    .toList(),
              )),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: c.loadItems,
            child: Obx(() {
              if (c.isLoading('items') && c.items.isEmpty) return const CustomSpinLoader();
              if (c.items.isEmpty) return _empty('No items yet.\nAdd your fabric and accessories.');
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                itemCount: c.items.length,
                itemBuilder: (_, i) {
                  final it = c.items[i];
                  final low = it['lowStock'] == true;
                  return _card(
                    color: low ? const Color(0xFFFFF4ED) : null,
                    onTap: () => _openForm(it),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${it['name']}', style: _t(15, bold: true)),
                          const SizedBox(height: 3),
                          Text(
                            '${'${it['code'] ?? ''}'.isEmpty ? '' : '${it['code']} · '}${stockCategories[it['category']] ?? it['category']} · In ${fmtQty(it['inward'])} · Out ${fmtQty(it['issued'])}',
                            style: _t(12.5, color: AppColors.hintTextColor),
                          ),
                          if (low) Text('Low stock', style: _t(12.5, bold: true, color: const Color(0xFFC2410C))),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${fmtQty(it['balance'])} ${it['unit']}', style: _t(16, bold: true)),
                        Text(fmtMoney(it['stockValue']), style: _t(12.5, color: AppColors.hintTextColor)),
                      ]),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'history') _openHistory(it);
                          if (v == 'edit') _openForm(it);
                          if (v == 'delete' && await _confirmDelete('Delete item?', '${it['name']} will be deleted.')) {
                            c.deleteItem(it['_id']);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'history', child: Text('History')),
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ]),
                  );
                },
              );
            }),
          ),
        ),
      ]),
      _fab('Add item', () => _openForm()),
    ]);
  }
}

/* ------------------------------------------------------------------ inward */

class _InwardTab extends StatelessWidget {
  const _InwardTab({required this.c});
  final StockController c;

  void _openForm() {
    final item = Rxn<Map<String, dynamic>>();
    final date = DateTime.now().obs;
    final supplier = TextEditingController();
    final billNo = TextEditingController();
    final rolls = TextEditingController();
    final qty = TextEditingController();
    final rate = TextEditingController();
    final note = TextEditingController();
    _sheet('Add stock (inward)', [
      _label('Item *'),
      Obx(() => InkWell(
            onTap: () async {
              final picked = await _pickItem(c);
              if (picked != null) {
                item.value = picked;
                if (rate.text.isEmpty && toNum(picked['rate']) > 0) rate.text = fmtQty(picked['rate']);
              }
            },
            child: InputDecorator(
              decoration: _dec('').copyWith(suffixIcon: const Icon(Icons.arrow_drop_down)),
              child: Text(item.value == null ? 'Select item' : '${item.value!['name']} (${item.value!['unit']})',
                  style: _t(14, color: item.value == null ? AppColors.hintTextColor : null)),
            ),
          )),
      _DateField(date: date),
      Row(children: [
        Expanded(child: _field(supplier, 'Supplier')),
        const SizedBox(width: 10),
        Expanded(child: _field(billNo, 'Bill no.')),
      ]),
      Row(children: [
        Expanded(child: _field(qty, 'Quantity *', hint: '0', number: true)),
        const SizedBox(width: 10),
        Expanded(child: _field(rolls, 'Taka / rolls', hint: '0', number: true)),
      ]),
      _field(rate, 'Rate (₹)', hint: '0', number: true),
      _field(note, 'Note'),
      _saveButton(c, 'Save', () async {
        if (item.value == null) {
          Get.snackbar('Required', 'Please select an item', snackPosition: SnackPosition.BOTTOM);
          return;
        }
        final saved = await c.addInward({
          'itemId': item.value!['_id'],
          'date': isoDay(date.value),
          'supplier': supplier.text.trim(),
          'billNo': billNo.text.trim(),
          'rolls': rolls.text.trim(),
          'qty': qty.text.trim(),
          'rate': rate.text.trim(),
          'note': note.text.trim(),
        });
        if (saved) _close();
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        _searchBox(c.inwardSearch, 'Search item, supplier, bill no.', c.loadInwards),
        Expanded(
          child: RefreshIndicator(
            onRefresh: c.loadInwards,
            child: Obx(() {
              if (c.isLoading('inwards') && c.inwards.isEmpty) return const CustomSpinLoader();
              if (c.inwards.isEmpty) return _empty('No stock added yet.');
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                itemCount: c.inwards.length,
                itemBuilder: (_, i) {
                  final e = c.inwards[i];
                  final sub = [
                    fmtDate(e['date']),
                    if ('${e['supplier'] ?? ''}'.isNotEmpty) e['supplier'],
                    if ('${e['billNo'] ?? ''}'.isNotEmpty) 'Bill ${e['billNo']}',
                    if (toNum(e['rolls']) > 0) '${fmtQty(e['rolls'])} taka',
                  ].join(' · ');
                  return _card(
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${e['itemName']}', style: _t(15, bold: true)),
                          const SizedBox(height: 3),
                          Text(sub, style: _t(12.5, color: AppColors.hintTextColor)),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('+${fmtQty(e['qty'])} ${e['unit']}', style: _t(15, bold: true, color: AppColors.greenColor)),
                        Text(fmtMoney(e['amount']), style: _t(12.5, color: AppColors.hintTextColor)),
                      ]),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () async {
                          if (await _confirmDelete('Delete entry?', '${fmtQty(e['qty'])} ${e['unit']} of ${e['itemName']} will be removed from stock.')) {
                            c.deleteInward(e['_id']);
                          }
                        },
                      ),
                    ]),
                  );
                },
              );
            }),
          ),
        ),
      ]),
      _fab('Add stock', _openForm),
    ]);
  }
}

/* ------------------------------------------------------------------ issue to lot */

class _IssueTab extends StatelessWidget {
  const _IssueTab({required this.c});
  final StockController c;

  Future<Map<String, dynamic>?> _pickLot() async {
    final lots = <Map<String, dynamic>>[].obs;
    final busy = true.obs;
    Timer? debounce;
    Future<void> search(String q) async {
      busy.value = true;
      lots.assignAll(await c.lotOptions(q));
      busy.value = false;
    }

    search('');
    return Get.bottomSheet<Map<String, dynamic>>(
      Container(
        height: Get.height * 0.75,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(children: [
          Text('Select lot', style: _t(18, bold: true)),
          const SizedBox(height: 10),
          TextField(
            decoration: _dec('Search lot no. or design no.'),
            onChanged: (v) {
              debounce?.cancel();
              debounce = Timer(const Duration(milliseconds: 400), () => search(v));
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Obx(() {
              if (busy.value && lots.isEmpty) return const CustomSpinLoader();
              if (lots.isEmpty) return _empty('No lots found');
              return ListView.separated(
                itemCount: lots.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) => ListTile(
                  title: Text('Lot ${lots[i]['lotNo']}', style: _t(15, bold: true)),
                  subtitle: Text('Design ${lots[i]['dNo'] ?? '-'} · ${fmtQty(lots[i]['pcs'])} pcs · ${fmtDate(lots[i]['date'])}',
                      style: _t(13, color: AppColors.hintTextColor)),
                  onTap: () => _close(lots[i]),
                ),
              );
            }),
          ),
        ]),
      ),
      isScrollControlled: true,
    );
  }

  void _openForm() {
    final item = Rxn<Map<String, dynamic>>();
    final lot = Rxn<Map<String, dynamic>>();
    final date = DateTime.now().obs;
    final qty = TextEditingController();
    final note = TextEditingController();
    Widget picker(String label, Rxn<Map<String, dynamic>> v, String Function(Map<String, dynamic>) text, Future<Map<String, dynamic>?> Function() pick) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _label(label),
          Obx(() => InkWell(
                onTap: () async {
                  final p = await pick();
                  if (p != null) v.value = p;
                },
                child: InputDecorator(
                  decoration: _dec('').copyWith(suffixIcon: const Icon(Icons.arrow_drop_down)),
                  child: Text(v.value == null ? 'Select' : text(v.value!),
                      style: _t(14, color: v.value == null ? AppColors.hintTextColor : null)),
                ),
              )),
        ]);
    _sheet('Give material to lot', [
      picker('Item *', item, (i) => '${i['name']} — ${fmtQty(i['balance'])} ${i['unit']} in stock', () => _pickItem(c)),
      picker('Lot *', lot, (l) => 'Lot ${l['lotNo']} (Design ${l['dNo'] ?? '-'})', _pickLot),
      _DateField(date: date),
      _field(qty, 'Quantity *', hint: '0', number: true),
      _field(note, 'Note'),
      _saveButton(c, 'Save', () async {
        if (item.value == null || lot.value == null) {
          Get.snackbar('Required', 'Please select the item and the lot', snackPosition: SnackPosition.BOTTOM);
          return;
        }
        final saved = await c.addIssue({
          'itemId': item.value!['_id'],
          'lotNo': lot.value!['lotNo'],
          'date': isoDay(date.value),
          'qty': qty.text.trim(),
          'note': note.text.trim(),
        });
        if (saved) _close();
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        _searchBox(c.issueSearch, 'Search item or lot no.', c.loadIssues),
        Expanded(
          child: RefreshIndicator(
            onRefresh: c.loadIssues,
            child: Obx(() {
              if (c.isLoading('issues') && c.issues.isEmpty) return const CustomSpinLoader();
              if (c.issues.isEmpty) return _empty('No material given to lots yet.');
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                itemCount: c.issues.length,
                itemBuilder: (_, i) {
                  final e = c.issues[i];
                  return _card(
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${e['itemName']}', style: _t(15, bold: true)),
                          const SizedBox(height: 3),
                          Text('Lot ${e['lotNo']} · Design ${e['dNo'] ?? '-'} · ${fmtDate(e['date'])}',
                              style: _t(12.5, color: AppColors.hintTextColor)),
                        ]),
                      ),
                      Text('-${fmtQty(e['qty'])} ${e['unit']}', style: _t(15, bold: true, color: const Color(0xFFC2410C))),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () async {
                          if (await _confirmDelete('Delete entry?', '${fmtQty(e['qty'])} ${e['unit']} will go back to stock.')) {
                            c.deleteIssue(e['_id']);
                          }
                        },
                      ),
                    ]),
                  );
                },
              );
            }),
          ),
        ),
      ]),
      _fab('Give to lot', _openForm),
    ]);
  }
}

/* ------------------------------------------------------------------ ready stock */

class _ReadyTab extends StatelessWidget {
  const _ReadyTab({required this.c});
  final StockController c;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _searchBox(c.readySearch, 'Search design, colour, size', c.loadReady),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Obx(() => SwitchListTile(
              dense: true,
              title: Text('Only in stock', style: _t(14)),
              value: c.readyInStockOnly.value,
              activeColor: AppColors.floatingBtnColor,
              onChanged: (v) {
                c.readyInStockOnly.value = v;
                c.loadReady();
              },
            )),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: c.loadReady,
          child: Obx(() {
            if (c.isLoading('ready') && c.ready.isEmpty) return const CustomSpinLoader();
            if (c.ready.isEmpty) return _empty('No ready goods.\nLots appear here after packing.');
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: c.ready.length,
              itemBuilder: (_, i) {
                final r = c.ready[i];
                final detail = [
                  if ('${r['colour']}'.isNotEmpty) r['colour'],
                  if ('${r['size']}'.isNotEmpty) 'Size ${r['size']}',
                ].join(' · ');
                return _card(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Design ${r['dNo']}', style: _t(15, bold: true)),
                        if (detail.isNotEmpty) Text(detail, style: _t(13, color: AppColors.textColor)),
                        const SizedBox(height: 3),
                        Text('Packed ${fmtQty(r['packed'])} · Dispatched ${fmtQty(r['dispatched'])} · Sold ${fmtQty(r['sold'])}',
                            style: _t(12, color: AppColors.hintTextColor)),
                      ]),
                    ),
                    Text('${fmtQty(r['balance'])} pcs',
                        style: _t(16, bold: true, color: toNum(r['balance']) > 0 ? AppColors.greenColor : AppColors.hintTextColor)),
                  ]),
                );
              },
            );
          }),
        ),
      ),
    ]);
  }
}

/* ------------------------------------------------------------------ sale bills */

class _SalesTab extends StatelessWidget {
  const _SalesTab({required this.c});
  final StockController c;

  String _company() {
    final raw = GetStorageData.readString(GetStorageData.loginData);
    return raw == null || raw.isEmpty ? '' : '${(jsonDecode(raw) as Map)['company'] ?? ''}';
  }

  Future<void> _billAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      ToastWidget.showToastCustom('Could not make the PDF', color: Colors.red);
    }
  }

  Future<void> _view(Map<String, dynamic> row) async {
    final b = await c.saleBill(row['_id']) ?? row;
    final lines = (b['items'] as List? ?? []).cast<Map>();
    Widget kv(String k, String v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(k, style: _t(14, color: AppColors.textColor))),
            Text(v, style: _t(bold ? 16 : 14, bold: bold)),
          ]),
        );
    _sheet('Bill #${b['billNo']}', [
      Text('${b['customerName']}', style: _t(16, bold: true)),
      Text(
        [fmtDate(b['date']), if ('${b['customerMobile'] ?? ''}'.isNotEmpty) b['customerMobile'], if ('${b['customerGstin'] ?? ''}'.isNotEmpty) 'GSTIN ${b['customerGstin']}']
            .join(' · '),
        style: _t(13, color: AppColors.hintTextColor),
      ),
      const Divider(height: 24),
      ...lines.map((l) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(
                child: Text('${l['dNo']} ${l['colour'] ?? ''} ${l['size'] ?? ''}'.trim(), style: _t(14, bold: true)),
              ),
              Text('${fmtQty(l['pcs'])} × ${fmtMoney(l['rate'])}', style: _t(13, color: AppColors.hintTextColor)),
              const SizedBox(width: 10),
              Text(fmtMoney(l['amount']), style: _t(14)),
            ]),
          )),
      const Divider(height: 24),
      kv('Total pieces', fmtQty(b['totalPcs'])),
      kv('Sub total', fmtMoney(b['subTotal'])),
      if (toNum(b['discount']) > 0) kv('Discount', '- ${fmtMoney(b['discount'])}'),
      if (toNum(b['gstPercent']) > 0) kv('GST ${fmtQty(b['gstPercent'])}%', fmtMoney(b['gstAmount'])),
      kv('Total', fmtMoney(b['total']), bold: true),
      if ('${b['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Note: ${b['note']}', style: _t(13))),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(children: [
          Expanded(
            child: appSecondaryButton('Print / PDF', () => _billAction(() => printSaleBill(b, _company())), icon: Icons.print_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: appPrimaryButton('Share', () => _billAction(() => shareSaleBill(b, _company())), icon: Icons.share_outlined),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SizedBox(
          width: double.infinity,
          child: appSecondaryButton('Delete bill', () async {
            if (await _confirmDelete('Delete bill #${b['billNo']}?', 'Its pieces go back to ready stock.')) {
              if (await c.deleteSale(b['_id'])) _close();
            }
          }, icon: Icons.delete_outline),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Column(children: [
        _searchBox(c.saleSearch, 'Search customer or bill no.', c.loadSales),
        Expanded(
          child: RefreshIndicator(
            onRefresh: c.loadSales,
            child: Obx(() {
              if (c.isLoading('sales') && c.sales.isEmpty) return const CustomSpinLoader();
              if (c.sales.isEmpty) return _empty('No sale bills yet.');
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                itemCount: c.sales.length,
                itemBuilder: (_, i) {
                  final b = c.sales[i];
                  return _card(
                    onTap: () => _view(b),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('#${b['billNo']}  ${b['customerName']}', style: _t(15, bold: true)),
                          const SizedBox(height: 3),
                          Text('${fmtDate(b['date'])} · ${fmtQty(b['totalPcs'])} pcs', style: _t(12.5, color: AppColors.hintTextColor)),
                        ]),
                      ),
                      Text(fmtMoney(b['total']), style: _t(15, bold: true)),
                    ]),
                  );
                },
              );
            }),
          ),
        ),
      ]),
      _fab('New bill', () => Get.to(() => NewSaleBillScreen(c: c))),
    ]);
  }
}

class _Line {
  _Line(this.ready) : pcs = TextEditingController(), rate = TextEditingController();
  final Map<String, dynamic> ready;
  final TextEditingController pcs;
  final TextEditingController rate;
  String get label => [
        'Design ${ready['dNo']}',
        if ('${ready['colour']}'.isNotEmpty) ready['colour'],
        if ('${ready['size']}'.isNotEmpty) 'Size ${ready['size']}',
      ].join(' · ');
  double get amount => toNum(pcs.text) * toNum(rate.text);
}

/// New sale bill: customer, lines picked from ready stock, discount and GST.
class NewSaleBillScreen extends StatefulWidget {
  const NewSaleBillScreen({super.key, required this.c});
  final StockController c;

  @override
  State<NewSaleBillScreen> createState() => _NewSaleBillScreenState();
}

class _NewSaleBillScreenState extends State<NewSaleBillScreen> {
  final name = TextEditingController();
  final mobile = TextEditingController();
  final gstin = TextEditingController();
  final address = TextEditingController();
  final discount = TextEditingController();
  final note = TextEditingController();
  final date = DateTime.now().obs;
  int gst = 0;
  final lines = <_Line>[];

  StockController get c => widget.c;

  double get subTotal => lines.fold(0, (s, l) => s + l.amount);
  double get taxable => (subTotal - toNum(discount.text)).clamp(0, double.infinity).toDouble();
  double get gstAmount => taxable * gst / 100;
  double get total => taxable + gstAmount;

  @override
  void initState() {
    super.initState();
    if (c.ready.isEmpty || !c.readyInStockOnly.value) {
      c.readyInStockOnly.value = true;
      c.loadReady();
    }
  }

  Future<void> _addLine() async {
    final q = ''.obs;
    final picked = await Get.bottomSheet<Map<String, dynamic>>(
      Container(
        height: Get.height * 0.75,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(children: [
          Text('Select from ready stock', style: _t(18, bold: true)),
          const SizedBox(height: 10),
          TextField(onChanged: (v) => q.value = v.toLowerCase(), decoration: _dec('Search design, colour, size')),
          const SizedBox(height: 8),
          Expanded(
            child: Obx(() {
              final list = c.ready
                  .where((r) => toNum(r['balance']) > 0)
                  .where((r) => '${r['dNo']} ${r['colour']} ${r['size']}'.toLowerCase().contains(q.value))
                  .toList();
              if (list.isEmpty) return _empty('Nothing in ready stock');
              return ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final line = _Line(list[i]);
                  return ListTile(
                    title: Text(line.label, style: _t(15, bold: true)),
                    trailing: Text('${fmtQty(list[i]['balance'])} pcs', style: _t(14, color: AppColors.greenColor)),
                    onTap: () => _close(list[i]),
                  );
                },
              );
            }),
          ),
        ]),
      ),
      isScrollControlled: true,
    );
    if (picked != null) setState(() => lines.add(_Line(picked)));
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty) {
      Get.snackbar('Required', 'Customer name is required', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    if (lines.isEmpty) {
      Get.snackbar('Required', 'Add at least one item to the bill', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final saved = await c.addSale({
      'date': isoDay(date.value),
      'customerName': name.text.trim(),
      'customerMobile': mobile.text.trim(),
      'customerGstin': gstin.text.trim(),
      'customerAddress': address.text.trim(),
      'gstPercent': gst,
      'discount': discount.text.trim(),
      'note': note.text.trim(),
      'items': lines
          .map((l) => {
                'dNo': l.ready['dNo'],
                'colour': l.ready['colour'],
                'size': l.ready['size'],
                'pcs': int.tryParse(l.pcs.text.trim()) ?? 0,
                'rate': l.rate.text.trim(),
              })
          .toList(),
    });
    if (saved) _close();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: AppColors.bgCream),
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: commonAppBar(title: 'New sale bill'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _field(name, 'Customer name *'),
            Row(children: [
              Expanded(child: _field(mobile, 'Mobile')),
              const SizedBox(width: 10),
              Expanded(child: _field(gstin, 'GSTIN')),
            ]),
            _field(address, 'Address'),
            _DateField(date: date),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text('Items', style: _t(16, bold: true))),
              appActionButton('Add item', Icons.add, _addLine),
            ]),
            if (lines.isEmpty) Text('Tap "Add item" to pick from ready stock.', style: _t(13, color: AppColors.hintTextColor)),
            ...lines.asMap().entries.map((e) {
              final l = e.value;
              return _card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(l.label, style: _t(14.5, bold: true))),
                    Text('${fmtQty(l.ready['balance'])} in stock', style: _t(12, color: AppColors.hintTextColor)),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => setState(() => lines.removeAt(e.key)),
                    ),
                  ]),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: l.pcs,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: _dec('Pieces'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: l.rate,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                        decoration: _dec('Rate ₹'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                  Align(alignment: Alignment.centerRight, child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(fmtMoney(l.amount), style: _t(14, bold: true)),
                  )),
                ]),
              );
            }),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _label('Discount (₹)'),
                  TextField(
                    controller: discount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: _dec('0'),
                    onChanged: (_) => setState(() {}),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _dropdown<int>(
                  label: 'GST',
                  value: gst,
                  options: const {0: '0%', 5: '5%', 12: '12%', 18: '18%'},
                  onChanged: (v) => setState(() => gst = v ?? 0),
                ),
              ),
            ]),
            _field(note, 'Note'),
            const SizedBox(height: 16),
            _card(
              child: Column(children: [
                _totalRow('Sub total', fmtMoney(subTotal)),
                if (toNum(discount.text) > 0) _totalRow('Discount', '- ${fmtMoney(discount.text)}'),
                if (gst > 0) _totalRow('GST $gst%', fmtMoney(gstAmount)),
                const Divider(),
                _totalRow('Total', fmtMoney(total), bold: true),
              ]),
            ),
            _saveButton(c, 'Save bill', _save),
          ],
        ),
      ),
    ]);
  }

  Widget _totalRow(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: _t(14, color: AppColors.textColor))),
          Text(v, style: _t(bold ? 17 : 14, bold: bold)),
        ]),
      );
}
