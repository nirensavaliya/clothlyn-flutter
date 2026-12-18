import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../Controller/Add_product_Controller.dart';
import '../../Controller/Stock_Controller.dart';
import '../Common/Get_storage_data.dart';
import '../Common/Toast.dart';
import '../Constant/Api_Constants.dart';
import '../Constant/Api_Service.dart';
import '../Constant/App_Colors.dart';
import '../Constant/App_Font.dart';
import 'Custom_TextField.dart';

/// Add one lot by hand: same fields and rules as the website's "Add Lot"
/// (date, lot no., design, colour, size, pic, layer, master, category, worker codes,
/// and fabric taken from stock). Saved with POST dashboard/lots.
class AddLotDialog extends StatefulWidget {
  const AddLotDialog({super.key});

  @override
  State<AddLotDialog> createState() => _AddLotDialogState();
}

class _FabricRow {
  String? itemId;
  final qty = TextEditingController();
}

class _AddLotDialogState extends State<AddLotDialog> {
  final _api = ApiService();
  final _formKey = GlobalKey<FormState>();

  DateTime _date = DateTime.now();
  final _lotNo = TextEditingController();
  final _colour = TextEditingController();
  final _size = TextEditingController();
  final _pic = TextEditingController();
  final _layer = TextEditingController();
  final _master = TextEditingController();
  final _category = TextEditingController(text: 'main');
  final _layering = TextEditingController();
  final _cutting = TextEditingController();
  final _sorting = TextEditingController();
  final _pocket = TextEditingController();

  String? _design;
  List<String> _designs = [];
  List<Map<String, dynamic>> _items = [];
  final List<_FabricRow> _fabric = [_FabricRow()];
  bool _designsLoaded = false;
  bool _saving = false;
  String _fabricError = '';

  Map<String, String> get _auth => {'Authorization': 'Bearer ${GetStorageData.readString(GetStorageData.token) ?? ''}'};

  @override
  void initState() {
    super.initState();
    _loadDesigns();
    StockFeature.load().then((_) {
      if (StockFeature.enabled.value) _loadItems();
    });
  }

  @override
  void dispose() {
    for (final c in [_lotNo, _colour, _size, _pic, _layer, _master, _category, _layering, _cutting, _sorting, _pocket]) {
      c.dispose();
    }
    for (final f in _fabric) {
      f.qty.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDesigns() async {
    try {
      final res = await _api.getRequest(ApiConstants.designNumbers, headers: _auth);
      final raw = res.data is Map ? (res.data['data'] ?? res.data) : res.data;
      final list = raw is List ? raw : (raw is Map && raw['records'] is List ? raw['records'] as List : const []);
      final names = <String>{};
      for (final e in list) {
        final v = e is String ? e : (e is Map ? '${e['designNumber'] ?? ''}' : '');
        if (v.trim().isNotEmpty) names.add(v.trim());
      }
      final sorted = names.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      if (mounted) setState(() => _designs = sorted);
    } catch (_) {}
    if (mounted) setState(() => _designsLoaded = true);
  }

  Future<void> _loadItems() async {
    try {
      final res = await _api.getRequest('stock/items', headers: _auth);
      final raw = res.data is Map ? res.data['data'] : null;
      if (raw is List && mounted) {
        setState(() => _items = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList());
      }
    } catch (_) {}
  }

  String _two(int n) => n.toString().padLeft(2, '0');
  String get _dateText => '${_two(_date.day)}/${_two(_date.month)}/${_date.year}';
  String get _dateIso => '${_date.year}-${_two(_date.month)}-${_two(_date.day)}';

  List<String> _codes(String v) => v.split(RegExp(r'[,\s]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  String _qty(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);

  String _itemLabel(Map<String, dynamic> i) {
    final code = '${i['code'] ?? ''}';
    final bal = (i['balance'] is num) ? _qty(i['balance'] as num) : '${i['balance'] ?? 0}';
    return '${code.isEmpty ? '' : '$code · '}${i['name']} — $bal ${i['unit']} in stock';
  }

  String? _required(String? v, String what) => (v == null || v.trim().isEmpty) ? '$what is required' : null;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_design == null) {
      ToastWidget.showToastCustom('Select the design (D. No.)', color: Colors.red);
      return;
    }
    final picked = _fabric.where((f) => f.itemId != null || f.qty.text.trim().isNotEmpty).toList();
    var fabricError = '';
    for (final f in picked) {
      final item = _items.cast<Map<String, dynamic>?>().firstWhere((i) => i?['_id'] == f.itemId, orElse: () => null);
      final q = double.tryParse(f.qty.text.trim()) ?? 0;
      if (f.itemId == null) {
        fabricError = 'Select the fabric';
      } else if (q <= 0) {
        fabricError = 'Enter fabric quantity';
      } else if (item != null && item['balance'] is num && q > (item['balance'] as num)) {
        fabricError = 'Only ${_qty(item['balance'] as num)} ${item['unit']} of ${item['name']} in stock';
      }
      if (fabricError.isNotEmpty) break;
    }
    setState(() => _fabricError = fabricError);
    if (fabricError.isNotEmpty) return;

    setState(() => _saving = true);
    try {
      final res = await _api.postRequest(
        'dashboard/lots',
        headers: _auth,
        data: {
          'date': _dateIso,
          'lotNo': _lotNo.text.trim(),
          'dNo': _design,
          'colour': _colour.text.trim(),
          'size': _size.text.trim(),
          'pic': _pic.text.trim(),
          'layer': _layer.text.trim(),
          'master': _master.text.trim(),
          'category': _category.text.trim().isEmpty ? 'main' : _category.text.trim(),
          'layering': _codes(_layering.text),
          'cutting': _codes(_cutting.text),
          'sorting': _codes(_sorting.text),
          'pocket': _codes(_pocket.text),
          'fabric': [for (final f in picked) {'itemId': f.itemId, 'qty': double.tryParse(f.qty.text.trim()) ?? 0}],
        },
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final errs = (res.data is Map && res.data['data'] is Map ? res.data['data']['fabricErrors'] : null);
        if (Get.isRegistered<AddProductController>()) Get.find<AddProductController>().loadFirstPage();
        if (mounted) Navigator.pop(context);
        ToastWidget.showToastCustom('Lot ${_lotNo.text.trim()} added', color: Colors.green);
        if (errs is List) {
          for (final m in errs) {
            ToastWidget.showToastCustom('Fabric: $m', color: Colors.red);
          }
        }
      } else {
        ToastWidget.showToastCustom('Could not add the lot', color: Colors.red);
      }
    } catch (e) {
      ToastWidget.showToastCustom(e.toString().replaceFirst('Exception: ', ''), color: Colors.red);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---------------------------------------------------------------- UI

  TextStyle get _labelStyle => TextStyle(fontFamily: FontFamily.hanKenSemiBold, fontSize: 13, color: AppColors.titleColor);

  InputDecoration _decoration({String? hint}) => InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.hintTextColor, fontSize: 14, fontFamily: FontFamily.hanKenMedium),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.grey, width: 1.5)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.borderColor)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.floatingBtnColor, width: 1.5)),
      );

  Widget _label(String text, {bool required = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: RichText(
          text: TextSpan(
            text: text,
            style: _labelStyle,
            children: required ? const [TextSpan(text: ' *', style: TextStyle(color: Colors.red))] : const [],
          ),
        ),
      );

  Widget _field(String title, TextEditingController c,
      {String? hint, bool required = false, TextInputType? type, String? Function(String?)? validator, List<TextInputFormatter>? formatters}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(title, required: required),
          CommonTextField(
            controller: c,
            hintText: hint ?? 'Enter ${title.toLowerCase()}',
            textInputType: type,
            textInputAction: TextInputAction.next,
            inputFormatters: formatters,
            validator: validator ?? (required ? (v) => _required(v, title) : null),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, [String? note]) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontFamily: FontFamily.hanKenBold, fontSize: 14, color: AppColors.titleColor)),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(note, style: TextStyle(fontFamily: FontFamily.hanKenRegular, fontSize: 12, color: AppColors.hintTextColor)),
              ),
          ],
        ),
      );

  Widget _dateField() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('Date', required: true),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
                if (d != null) setState(() => _date = d);
              },
              child: InputDecorator(
                decoration: _decoration().copyWith(suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18)),
                child: Text(_dateText, style: TextStyle(fontSize: 14, fontFamily: FontFamily.hanKenBold, color: AppColors.textColor)),
              ),
            ),
          ],
        ),
      );

  Widget _designField() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('D. No.', required: true),
            DropdownButtonFormField<String>(
              value: _design,
              isExpanded: true,
              decoration: _decoration(hint: !_designsLoaded ? 'Loading designs...' : (_designs.isEmpty ? 'No design yet. Add a design first' : 'Select design')),
              style: TextStyle(fontSize: 14, fontFamily: FontFamily.hanKenBold, color: AppColors.textColor),
              items: [for (final d in _designs) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) => setState(() => _design = v),
            ),
          ],
        ),
      );

  Widget _fabricSection() {
    return Obx(() {
      if (!StockFeature.enabled.value) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _section('Fabric from stock (optional)', 'This much fabric is taken out of stock for this lot.'),
          for (var i = 0; i < _fabric.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    value: _fabric[i].itemId,
                    isExpanded: true,
                    decoration: _decoration(hint: 'Select fabric / accessory'),
                    style: TextStyle(fontSize: 13, fontFamily: FontFamily.hanKenMedium, color: AppColors.textColor),
                    items: [
                      for (final it in _items)
                        DropdownMenuItem(value: '${it['_id']}', child: Text(_itemLabel(it), overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _fabric[i].itemId = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: CommonTextField(
                          controller: _fabric[i].qty,
                          hintText: 'Quantity',
                          textInputType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        onPressed: _fabric.length == 1
                            ? null
                            : () => setState(() {
                                  _fabric[i].qty.dispose();
                                  _fabric.removeAt(i);
                                }),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (_fabricError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(_fabricError, style: const TextStyle(color: Colors.red, fontSize: 12)),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _fabric.add(_FabricRow())),
              icon: const Icon(Icons.add, size: 18),
              label: Text('Add another fabric', style: TextStyle(fontFamily: FontFamily.hanKenSemiBold, fontSize: 13)),
              style: TextButton.styleFrom(foregroundColor: AppColors.floatingBtnColor, padding: EdgeInsets.zero),
            ),
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.bgCream,
      insetPadding: const EdgeInsets.all(16),
      titlePadding: EdgeInsets.zero,
      contentPadding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
        child: Row(
          children: [
            Expanded(child: Text('Add Lot', style: TextStyle(fontFamily: FontFamily.hanKenBold, color: AppColors.accentBrown, fontSize: 16))),
            IconButton(onPressed: _saving ? null : () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ],
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _dateField(),
                      _field('Lot No.', _lotNo, required: true),
                      _designField(),
                      _field('Colour', _colour, required: true),
                      _field('Size', _size, required: true),
                      _field('Pic', _pic, type: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
                      _field('Layer', _layer,
                          required: true,
                          type: TextInputType.number,
                          formatters: [FilteringTextInputFormatter.digitsOnly],
                          validator: (v) => (int.tryParse((v ?? '').trim()) ?? 0) > 0 ? null : 'Enter layer'),
                      _field('Master', _master, required: true),
                      _field('Category', _category, hint: 'main'),
                      _section('Workers (optional)', 'Worker codes, separated by comma. Example: 012, 013'),
                      _field('Layering', _layering, hint: 'e.g. 012, 013'),
                      _field('Cutting', _cutting, hint: 'e.g. 012, 013'),
                      _field('Sorting', _sorting, hint: 'e.g. 012, 013'),
                      _field('Pocket', _pocket, hint: 'e.g. 012, 013'),
                      _fabricSection(),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text('Cancel', style: TextStyle(fontFamily: FontFamily.hanKenMedium, fontSize: 14, color: Colors.black)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.floatingBtnColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text(_saving ? 'Saving...' : 'Save Lot', style: TextStyle(fontFamily: FontFamily.hanKenBold, fontSize: 14)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
