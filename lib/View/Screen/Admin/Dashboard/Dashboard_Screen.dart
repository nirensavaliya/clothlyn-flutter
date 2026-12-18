import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../Controller/Admin_Home_Controller.dart';
import '../../../../Controller/Dashboard_Controller.dart';
import '../../../../Controller/Stock_Controller.dart';
import '../../../Common/Get_storage_data.dart';
import '../../../Constant/App_Colors.dart';
import '../../../Constant/App_Font.dart';
import '../../../Utills/App_Routes.dart';
import '../../../Utills/Global.dart';
import '../../../Widget/App_Buttons.dart';
import '../../../Widget/Custom_Appbar.dart';

TextStyle _t(double size, {bool bold = false, Color? color}) => TextStyle(
      fontSize: size,
      fontFamily: bold ? FontFamily.hanKenBold : FontFamily.hanKenMedium,
      color: color ?? AppColors.titleColor,
    );

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Whole rupees, Indian grouping; amounts under ₹10 keep paise (same as the website).
String _money(dynamic v) {
  final n = toNum(v);
  if (n != 0 && n.abs() < 10) return fmtMoney(n);
  return fmtMoney(n.roundToDouble()).replaceAll('.00', '');
}

String _ago(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  if (d == null) return '';
  final mins = DateTime.now().difference(d).inMinutes;
  if (mins < 1) return 'just now';
  if (mins < 60) return '$mins min ago';
  if (mins < 1440) return '${(mins / 60).round()} hr ago';
  return fmtDate(iso);
}

String _worker(dynamic u) {
  if (u is! Map) return '-';
  final full = [u['firstName'], u['lastName']].where((e) => '${e ?? ''}'.isNotEmpty).join(' ');
  for (final v in [u['nickname'], full, u['employeeName']]) {
    if ('${v ?? ''}'.isNotEmpty) return '$v';
  }
  return '-';
}

class DashboardScreen extends StatelessWidget {
  DashboardScreen({super.key, this.embedded = false});

  /// true: just the page content (the Admin home shows it as its first tab).
  final bool embedded;

  final DashboardController c = Get.put(DashboardController());

  String get _greeting {
    final h = DateTime.now().hour;
    final g = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
    final raw = GetStorageData.readString(GetStorageData.loginData);
    var name = '';
    if (raw != null && raw.isNotEmpty) name = '${(jsonDecode(raw) as Map)['username'] ?? ''}';
    return name.isEmpty ? g : '$g, $name';
  }

  void _go(String route) => Get.toNamed(route);

  /// Lots list: the Product tab of the Admin home.
  void _openLots() {
    if (embedded) {
      Get.find<AdminHomeController>().changeTab(1);
    } else {
      Get.back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = _months[DateTime.now().month - 1];
    final body = RefreshIndicator(
          onRefresh: c.refreshAll,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 12, 16, embedded ? 120 : 32), // room for the floating bottom bar
            children: [
              Text(_greeting, style: _t(21, bold: true)),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _quick('Lots', Icons.upload_outlined, _openLots),
                  _quick('Scan', Icons.qr_code_scanner, () => embedded ? Get.find<AdminHomeController>().changeTab(2) : _go(AppRoutes.scannerScreen)),
                  _quick('Pay salary', Icons.account_balance_wallet_outlined, () => _go(AppRoutes.adminSalaryPaidScreen)),
                  _quick('Bills', Icons.receipt_long_outlined, () => _go(AppRoutes.companyReportScreen)),
                ]),
              ),
              const SizedBox(height: 14),
              Obx(() {
                final l = c.lots.data.value, m = c.month.data.value;
                final totals = m?['totalsOverall'] as Map? ?? {};
                return _grid([
                  _kpi('Lots in production', Icons.layers_outlined, const Color(0xFFF3F0FD),
                      c.lots, l == null ? '-' : fmtQty(l['inProduction']), l == null ? '' : '${fmtQty(l['total'])} lots in total',
                      _openLots),
                  _kpi('Pieces scanned in $month', Icons.qr_code_scanner, const Color(0xFFEDF5FC),
                      c.month, m == null ? '-' : fmtQty(totals['totalPic']), m == null ? '' : '${fmtQty(m['pagination']?['total'])} salary lines',
                      () => _go(AppRoutes.adminSalaryReportScreen)),
                  _kpi('Salary earned in $month', Icons.currency_rupee, const Color(0xFFECF7F1),
                      c.month, m == null ? '-' : _money(totals['totalAllPrice']), m == null ? '' : 'piece-rate, all workers',
                      () => _go(AppRoutes.adminSalaryMasterScreen)),
                  _kpi('Lots with alter', Icons.content_cut, const Color(0xFFFDF2EA),
                      c.alter, c.alter.data.value == null ? '-' : fmtQty(c.alter.data.value), 'open alter pieces to finish',
                      () => _go(AppRoutes.alterScreen)),
                ]);
              }),
              Obx(() {
                final s = c.stock.data.value;
                if (s == null) return const SizedBox.shrink(); // no Stock module
                final low = (s['lowStock'] as List? ?? []);
                final sales = s['salesThisMonth'] as Map? ?? {};
                void open() => _go(AppRoutes.stockScreen);
                void openReady() => _go(AppRoutes.stockReadyScreen);
                void openSales() => _go(AppRoutes.stockSalesScreen);
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _grid([
                    _kpi('Fabric in stock', Icons.warehouse_outlined, const Color(0xFFFAF4E8),
                        c.stock, '${fmtQty(toNum(s['fabricMeters']).round())} m', '${_money(s['stockValue'])} stock value', open),
                    _kpi('Low stock items', Icons.warning_amber_outlined, low.isEmpty ? const Color(0xFFECF7F1) : const Color(0xFFFCEFF2),
                        c.stock, '${low.length}', low.isEmpty ? 'all items above limit' : low.take(2).map((i) => i['name']).join(', '), open),
                    _kpi('Ready goods', Icons.inventory_outlined, const Color(0xFFECF7F1),
                        c.stock, '${fmtQty(s['readyPcs'])} pcs', '${fmtQty(s['readyDesigns'])} designs packed', openReady),
                    _kpi('Sales in $month', Icons.receipt_outlined, const Color(0xFFEDF5FC),
                        c.stock, _money(sales['amount']), '${fmtQty(sales['bills'])} sale bills', openSales),
                  ]),
                );
              }),
              const SizedBox(height: 14),
              _section('Lots at each stage', Obx(() {
                final l = c.lots.data.value;
                if (c.lots.loading.value) return _spinner();
                if (l == null) return _note('Could not load');
                final counts = (l['stages'] as List).cast<int>();
                final max = counts.fold(1, (a, b) => b > a ? b : a);
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (var i = 0; i < dashboardStages.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        SizedBox(width: 115, child: Text(dashboardStages[i].$2, style: _t(13, color: AppColors.textColor))),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: counts[i] / max,
                              minHeight: 9,
                              backgroundColor: const Color(0xFFF4EFE8),
                              color: Color(dashboardStages[i].$3),
                            ),
                          ),
                        ),
                        SizedBox(width: 44, child: Text('${counts[i]}', textAlign: TextAlign.right, style: _t(13, bold: true))),
                      ]),
                    ),
                  _note('${fmtQty(l['pieces'])} pieces in the system · ${fmtQty(toNum(l['total']) - toNum(l['inProduction']))} lots complete'),
                ]);
              })),
              _section('Latest bills', Obx(() {
                if (c.bills.loading.value) return _spinner();
                final list = c.bills.data.value ?? [];
                if (list.isEmpty) return _note(c.bills.failed.value ? 'Could not load bills.' : 'No bills yet.');
                return Column(children: [
                  for (final b in list)
                    _row('${b['date']}', b['lots'] == null ? '-' : '${b['lots']} lots', b['total'] == null ? '-' : _money(b['total']),
                        onTap: () => _go(AppRoutes.companyReportScreen)),
                ]);
              })),
              _section('Latest work', Obx(() {
                if (c.month.loading.value) return _spinner();
                final lines = (c.month.data.value?['data'] as List? ?? []).cast<Map>();
                if (lines.isEmpty) return _note(c.month.failed.value ? 'Could not load.' : 'No work recorded in $month yet.');
                return Column(children: [
                  for (final r in lines)
                    _row(
                      _worker(r['user']),
                      [
                        'Lot ${r['lotNo']}',
                        '${r['model'] ?? ''}'.replaceAll(RegExp(r'Process$', caseSensitive: false), ''),
                        '${fmtQty(r['effectivePic'] ?? r['totalPic'] ?? r['pic'])} pcs',
                        _ago(r['createdAt']),
                      ].where((e) => e.isNotEmpty).join(' · '),
                      _money(r['netAmount'] ?? r['totalPicPrice']),
                      amountColor: toNum(r['netAmount'] ?? r['totalPicPrice']) < 0 ? const Color(0xFFB5562B) : AppColors.greenColor,
                    ),
                ]);
              })),
              _section('Latest payments', Obx(() {
                if (c.paid.loading.value) return _spinner();
                final list = c.paid.data.value ?? [];
                if (list.isEmpty) return _note(c.paid.failed.value ? 'Could not load.' : 'No payments yet.');
                return Column(children: [
                  for (final p in list)
                    _row(
                      _worker(p['employeeId']),
                      '${p['paymentType'] ?? (p['isUpad'] == true ? 'upad' : 'salary')} · ${_ago(p['createdAt'])}',
                      _money(p['paid']),
                      onTap: () => _go(AppRoutes.adminSalaryPaidScreen),
                    ),
                ]);
              })),
            ],
          ),
        );
    if (embedded) return body;
    return Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: AppColors.bgCream),
      const FigmaBackgroundBlur(),
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: commonAppBar(
          title: 'Dashboard',
          actions: IconButton(icon: const Icon(Icons.refresh, color: AppColors.iconColor), onPressed: c.refreshAll),
        ),
        body: body,
      ),
    ]);
  }

  Widget _quick(String label, IconData icon, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: appActionButton(label, icon, onTap),
      );

  /// Two tiles per row.
  Widget _grid(List<Widget> tiles) => Column(children: [
        for (var i = 0; i < tiles.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 10),
                Expanded(child: tiles[i + 1]),
              ]),
            ),
          ),
      ]);

  Widget _kpi(String label, IconData icon, Color bg, Block block, String value, String sub, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(label, style: _t(12.5, color: AppColors.textColor))),
              Icon(icon, size: 18, color: AppColors.textColor),
            ]),
            const SizedBox(height: 6),
            block.loading.value
                ? const SizedBox(height: 26, width: 26, child: CircularProgressIndicator(strokeWidth: 2))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: _t(23, bold: true))),
            const SizedBox(height: 3),
            Text(block.failed.value ? 'Could not load' : sub,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(11.5, color: AppColors.hintTextColor)),
          ]),
        ),
      );

  Widget _section(String title, Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEDE6DC)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: _t(15.5, bold: true)),
          const SizedBox(height: 8),
          child,
        ]),
      );

  Widget _row(String title, String sub, String amount, {VoidCallback? onTap, Color? amountColor}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: _t(14, bold: true)),
                Text(sub, style: _t(12, color: AppColors.hintTextColor)),
              ]),
            ),
            Text(amount, style: _t(14, bold: true, color: amountColor)),
          ]),
        ),
      );

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text, style: _t(12.5, color: AppColors.hintTextColor)),
      );

  Widget _spinner() => const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2))),
      );
}
