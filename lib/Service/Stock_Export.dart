import 'dart:io';

import 'package:flutter/material.dart';
import 'package:media_store_plus/media_store_plus.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../Controller/Stock_Controller.dart';
import '../View/Common/Toast.dart';
import 'Xlsx_Writer.dart';

/// Excel download for the Stock tabs: same file names and columns as the website.
Future<void> exportStockTab(StockController c, int tab) async {
  final (file, sheet, rows) = switch (tab) {
    0 => (
        'Stock-balance',
        'Stock',
        [
          for (final r in c.items)
            <String, dynamic>{
              'Item': r['name'],
              'Type': r['category'] == 'fabric' ? 'Fabric' : 'Accessory',
              'Unit': r['unit'],
              'In (purchase)': r['inward'],
              'Given to lots': r['issued'],
              'Balance': r['balance'],
              'Low stock at': r['minQty'] ?? 0,
              'Avg rate': r['avgRate'],
              'Stock value': r['stockValue'],
              'Low stock': r['lowStock'] == true ? 'Yes' : '',
            }
        ],
      ),
    1 => (
        'Purchase-inward',
        'Purchase',
        [
          for (final r in c.inwards)
            <String, dynamic>{
              'Date': fmtDate(r['date']),
              'Item': r['itemName'],
              'Supplier': r['supplier'],
              'Bill no': r['billNo'],
              'Taka / roll': toNum(r['rolls']) > 0 ? r['rolls'] : '',
              'Quantity': r['qty'],
              'Unit': r['unit'],
              'Rate': r['rate'],
              'Amount': r['amount'],
              'Note': r['note'],
            }
        ],
      ),
    2 => (
        'Issue-to-lot',
        'Issue to lot',
        [
          for (final r in c.issues)
            <String, dynamic>{
              'Date': fmtDate(r['date']),
              'Lot no': r['lotNo'],
              'D.No': r['dNo'],
              'Lot pcs': r['lotPcs'],
              'Item': r['itemName'],
              'Given': r['qty'],
              'Unit': r['unit'],
              'Per piece': toNum(r['lotPcs']) > 0 ? (toNum(r['qty']) / toNum(r['lotPcs']) * 100).round() / 100 : '',
              'Note': r['note'],
            }
        ],
      ),
    3 => (
        'Ready-stock',
        'Ready stock',
        [
          for (final r in c.ready)
            <String, dynamic>{
              'D.No': r['dNo'],
              'Colour': r['colour'],
              'Size': r['size'],
              'Lots': r['lots'] is List ? (r['lots'] as List).join(', ') : r['lots'],
              'Packed': r['packed'],
              'Bill scan (dispatch)': r['dispatched'],
              'Sold': r['sold'],
              'In stock': r['balance'],
            }
        ],
      ),
    _ => (
        'Sale-bills',
        'Sale bills',
        [
          for (final b in c.sales)
            for (final l in (b['items'] as List? ?? []))
              <String, dynamic>{
                'Bill no': b['billNo'],
                'Date': fmtDate(b['date']),
                'Customer': b['customerName'],
                'GSTIN': b['customerGstin'],
                'D.No': l['dNo'],
                'Colour': l['colour'],
                'Size': l['size'],
                'Pcs': l['pcs'],
                'Rate': l['rate'],
                'Amount': l['amount'],
                'GST %': b['gstPercent'],
                'Bill total': b['total'],
              }
        ],
      ),
  };
  if (rows.isEmpty) {
    ToastWidget.showToastCustom('Nothing to download', color: Colors.orange);
    return;
  }

  try {
    final stamp = isoDay(DateTime.now());
    final dir = await getTemporaryDirectory();
    final temp = File('${dir.path}/$file-$stamp.xlsx');
    await temp.writeAsBytes(buildXlsx(sheet, rows), flush: true);
    // saveFile removes the temp file it is given, so hand it a copy and keep this one to open
    final copy = await temp.copy('${(await dir.createTemp('xlsx')).path}/$file-$stamp.xlsx');
    final saved = await MediaStore().saveFile(
      tempFilePath: copy.path,
      relativePath: FilePath.root,
      dirType: DirType.download,
      dirName: DirName.download,
    );
    if (saved == null) throw Exception('not saved');
    ToastWidget.showToastCustom('Saved in Download folder: $file-$stamp.xlsx', color: const Color(0xFF2E7D32));
    await OpenFilex.open(temp.path); // opens it if the phone has a spreadsheet app
  } catch (_) {
    ToastWidget.showToastCustom('Could not save the Excel file', color: Colors.red);
  }
}
