import 'package:get/get.dart';

import '../View/Common/Get_storage_data.dart';
import '../View/Constant/Api_Service.dart';
import 'Stock_Controller.dart';

/// Lot stages in floor order (values of currentStatus), same as the website dashboard.
const dashboardStages = [
  ('Unloading', 'Loading', 0xFF7FB2E5),
  ('rc', 'RC', 0xFFA99BEA),
  ('doracut', 'Doracut sent', 0xFFF2A97E),
  ('Doracut Received', 'Doracut received', 0xFFEBC07A),
  ('logo', 'Logo', 0xFFE89AB0),
  ('checking', 'Checking', 0xFF8C7BD8),
  ('press', 'Press', 0xFF7CCBA4),
  ('packing', 'Packing', 0xFF6FC3C9),
  ('billscan', 'Bill scan', 0xFF5C8FC7),
];

/// One block of the dashboard. Each loads on its own so a slow call never blanks the page.
class Block<T> {
  final data = Rxn<T>();
  final loading = true.obs;
  final failed = false.obs;
}

/// Admin dashboard: the same APIs and numbers as the website's Dashboard page.
class DashboardController extends GetxController {
  final ApiService _api = ApiService();

  final lots = Block<Map<String, dynamic>>();
  final month = Block<Map<String, dynamic>>();
  final alter = Block<int>();
  final paid = Block<List<Map<String, dynamic>>>();
  final bills = Block<List<Map<String, dynamic>>>();
  final stock = Block<Map<String, dynamic>>();

  @override
  void onInit() {
    super.onInit();
    refreshAll();
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) async {
    final token = GetStorageData.readString(GetStorageData.token) ?? '';
    final res = await _api.getRequest(path, queryParams: query, headers: {'Authorization': 'Bearer $token'});
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> _load<T>(Block<T> b, Future<T?> Function() fn) async {
    b.loading.value = true;
    b.failed.value = false;
    try {
      b.data.value = await fn();
    } catch (_) {
      b.data.value = null;
      b.failed.value = true;
    } finally {
      b.loading.value = false;
    }
  }

  static int _int(dynamic v) => toNum(v).round();

  static List<Map<String, dynamic>> _maps(dynamic v) =>
      v is List ? v.map((e) => Map<String, dynamic>.from(e as Map)).toList() : <Map<String, dynamic>>[];

  Future<void> refreshAll() async {
    await Future.wait([
      _load(lots, _lots),
      _load(month, () => _get('dashboard/admin/salary-report-new', {'page': 1, 'limit': 8})),
      _load(alter, () async {
        final r = await _get('dashboard/alter-count', {'page': 1, 'limit': 1});
        return _int(r['pagination']?['total'] ?? r['total']);
      }),
      _load(paid, () async {
        final r = await _get('paid-salaries', {'page': 1, 'limit': 6});
        return _maps(r['data']?['paidSalaries']);
      }),
      _load(bills, _bills),
      _load(stock, () async {
        await StockFeature.load();
        if (!StockFeature.enabled.value) return null;
        final r = await _get('stock/summary');
        return Map<String, dynamic>.from(r['data'] as Map);
      }),
    ]);
  }

  Future<Map<String, dynamic>> _lots() async {
    Future<Map<String, dynamic>> one(String status) async {
      final r = await _get('dashboard/search', {'limit': 1, 'exactTotal': 1, if (status.isNotEmpty) 'status': status});
      return Map<String, dynamic>.from(r['data'] as Map? ?? {});
    }

    final results = await Future.wait([one(''), one('Complete'), ...dashboardStages.map((s) => one(s.$1))]);
    final total = _int(results[0]['pagination']?['total']);
    final done = _int(results[1]['pagination']?['total']);
    return {
      'total': total,
      'inProduction': total - done < 0 ? 0 : total - done,
      'pieces': _int(results[0]['dashboardStats']?['totalPicInSystem']),
      'stages': [for (var i = 0; i < dashboardStages.length; i++) _int(results[i + 2]['pagination']?['total'])],
    };
  }

  Future<List<Map<String, dynamic>>> _bills() async {
    final dates = await _get('companies/billing/dates', {'page': 1, 'limit': 4});
    return Future.wait(_maps(dates['data']).map((d) async {
      try {
        final r = await _get('companies/billing/details', {'date': d['date'], 'limit': 1});
        return {'date': d['date'], 'total': r['grandTotal'] ?? 0, 'lots': r['pagination']?['total'] ?? 0};
      } catch (_) {
        return {'date': d['date'], 'total': null, 'lots': null};
      }
    }));
  }
}
