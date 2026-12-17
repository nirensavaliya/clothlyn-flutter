import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide Response;

import '../View/Common/Get_storage_data.dart';
import '../View/Common/Toast.dart';
import '../View/Constant/Api_Service.dart';

/// Stock inventory (Clothlyn server, /api/stock): raw material items, inward, issue to lot,
/// ready goods and sale bills. Same data as the website's Stock pages.
/// Shown only when the super admin turned on the Stock module for this client.

const stockUnits = ['meter', 'kg', 'pcs', 'roll', 'dozen', 'box'];
const stockCategories = {'fabric': 'Fabric (kapad)', 'accessory': 'Accessory'};

double toNum(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

String fmtQty(dynamic v) {
  final n = toNum(v);
  return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
}

String fmtMoney(dynamic v) {
  final n = toNum(v);
  final parts = n.toStringAsFixed(2).split('.');
  var whole = parts[0];
  final neg = whole.startsWith('-');
  if (neg) whole = whole.substring(1);
  // Indian grouping: 12,34,567
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final chunks = <String>[];
    while (rest.length > 2) {
      chunks.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) chunks.insert(0, rest);
    grouped = '${chunks.join(',')},$last3';
  }
  return '${neg ? '-' : ''}₹$grouped.${parts[1]}';
}

String fmtDate(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')} ${m[l.month - 1]} ${l.year}';
}

String isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Whether this client has the Stock module (asked once per login).
class StockFeature {
  static final RxBool enabled = false.obs;
  static String? _loadedFor;

  static Future<void> load() async {
    final token = GetStorageData.readString(GetStorageData.token);
    if (token == null || token == _loadedFor) return;
    _loadedFor = token;
    try {
      final res = await ApiService().getRequest('app/features', headers: {'Authorization': 'Bearer $token'});
      final data = res.data is Map ? res.data['data'] : null;
      enabled.value = data is Map && data['stock'] == true;
    } catch (_) {
      enabled.value = false;
      _loadedFor = null; // try again the next time the menu opens
    }
  }
}

class StockController extends GetxController {
  final ApiService _api = ApiService();

  final summary = Rxn<Map<String, dynamic>>();
  final items = <Map<String, dynamic>>[].obs;
  final inwards = <Map<String, dynamic>>[].obs;
  final issues = <Map<String, dynamic>>[].obs;
  final ready = <Map<String, dynamic>>[].obs;
  final sales = <Map<String, dynamic>>[].obs;

  final loading = <String, bool>{}.obs;
  final RxBool saving = false.obs;
  final RxString itemCategory = ''.obs; // '' = all
  final RxBool readyInStockOnly = true.obs;

  final itemSearch = TextEditingController();
  final inwardSearch = TextEditingController();
  final issueSearch = TextEditingController();
  final readySearch = TextEditingController();
  final saleSearch = TextEditingController();

  Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${GetStorageData.readString(GetStorageData.token) ?? ''}'};

  bool isLoading(String key) => loading[key] == true;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  Future<void> refreshAll() async {
    await Future.wait([loadSummary(), loadItems(), loadInwards(), loadIssues(), loadReady(), loadSales()]);
  }

  String _message(Object e) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map && d['message'] != null) return d['message'].toString();
      return e.message ?? 'Something went wrong';
    }
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<dynamic> _call(String method, String path, {Map<String, dynamic>? query, dynamic body, bool quiet = false}) async {
    final url = 'stock$path';
    try {
      late Response res;
      switch (method) {
        case 'get':
          final q = <String, dynamic>{...?query}..removeWhere((k, v) => v == null || v == '');
          res = await _api.getRequest(url, queryParams: q, headers: _auth);
          break;
        case 'post':
          res = await _api.postRequest(url, data: body, headers: _auth);
          break;
        case 'patch':
          res = await _api.patchRequest(url, data: body, headers: _auth);
          break;
        case 'delete':
          res = await _api.deleteRequest(url, headers: _auth);
          break;
      }
      final b = res.data;
      return b is Map ? b['data'] : b;
    } catch (e) {
      final msg = _message(e);
      if (!quiet) ToastWidget.showToastCustom(msg, color: Colors.red);
      throw Exception(msg);
    }
  }

  Future<void> _load(String key, Future<void> Function() fn) async {
    loading[key] = true;
    try {
      await fn();
    } catch (_) {
      // message already shown
    } finally {
      loading[key] = false;
    }
  }

  List<Map<String, dynamic>> _list(dynamic d) =>
      d is List ? d.map((e) => Map<String, dynamic>.from(e as Map)).toList() : <Map<String, dynamic>>[];

  Future<void> loadSummary() => _load('summary', () async {
        final d = await _call('get', '/summary', quiet: true);
        summary.value = d is Map ? Map<String, dynamic>.from(d) : null;
      });

  Future<void> loadItems() => _load('items', () async {
        items.assignAll(_list(await _call('get', '/items', query: {
          'category': itemCategory.value,
          'search': itemSearch.text.trim(),
        })));
      });

  Future<void> loadInwards() => _load('inwards', () async {
        inwards.assignAll(_list(await _call('get', '/inwards', query: {'search': inwardSearch.text.trim()})));
      });

  Future<void> loadIssues() => _load('issues', () async {
        issues.assignAll(_list(await _call('get', '/issues', query: {'search': issueSearch.text.trim()})));
      });

  Future<void> loadReady() => _load('ready', () async {
        ready.assignAll(_list(await _call('get', '/ready', query: {
          'inStock': readyInStockOnly.value ? 'true' : null,
          'search': readySearch.text.trim(),
        })));
      });

  Future<void> loadSales() => _load('sales', () async {
        sales.assignAll(_list(await _call('get', '/sales', query: {'search': saleSearch.text.trim()})));
      });

  Future<List<Map<String, dynamic>>> lotOptions(String search) async {
    try {
      return _list(await _call('get', '/lots', query: {'search': search.trim()}, quiet: true));
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> itemHistory(String id) async {
    try {
      final d = await _call('get', '/items/$id/ledger');
      return d is Map ? Map<String, dynamic>.from(d) : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> saleBill(String id) async {
    try {
      final d = await _call('get', '/sales/$id');
      return d is Map ? Map<String, dynamic>.from(d) : null;
    } catch (_) {
      return null;
    }
  }

  /// Runs a save, shows [done] and reloads what changed. Returns true when saved.
  Future<bool> _save(Future<dynamic> Function() fn, String done, List<Future<void> Function()> reload) async {
    if (saving.value) return false;
    saving.value = true;
    try {
      await fn();
      ToastWidget.showToastCustom(done, color: const Color(0xFF2E7D32));
      await Future.wait([...reload.map((f) => f()), loadSummary()]);
      return true;
    } catch (_) {
      return false;
    } finally {
      saving.value = false;
    }
  }

  Future<bool> saveItem(Map<String, dynamic> body, {String? id}) => _save(
        () => id == null ? _call('post', '/items', body: body) : _call('patch', '/items/$id', body: body),
        id == null ? 'Item added' : 'Item updated',
        [loadItems],
      );

  Future<bool> deleteItem(String id) => _save(() => _call('delete', '/items/$id'), 'Item deleted', [loadItems]);

  Future<bool> addInward(Map<String, dynamic> body) =>
      _save(() => _call('post', '/inwards', body: body), 'Stock added', [loadInwards, loadItems]);

  Future<bool> deleteInward(String id) =>
      _save(() => _call('delete', '/inwards/$id'), 'Entry deleted', [loadInwards, loadItems]);

  Future<bool> addIssue(Map<String, dynamic> body) =>
      _save(() => _call('post', '/issues', body: body), 'Material given to lot', [loadIssues, loadItems]);

  Future<bool> deleteIssue(String id) =>
      _save(() => _call('delete', '/issues/$id'), 'Entry deleted', [loadIssues, loadItems]);

  Future<bool> addSale(Map<String, dynamic> body) =>
      _save(() => _call('post', '/sales', body: body), 'Sale bill saved', [loadSales, loadReady]);

  Future<bool> deleteSale(String id) =>
      _save(() => _call('delete', '/sales/$id'), 'Bill deleted', [loadSales, loadReady]);
}
