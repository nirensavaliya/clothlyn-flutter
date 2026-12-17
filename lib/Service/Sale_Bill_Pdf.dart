import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../Controller/Stock_Controller.dart';

/// The sale bill as an A4 PDF, same content as the website's printed bill.
Future<Uint8List> saleBillPdf(Map<String, dynamic> b, String company) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
  final lines = (b['items'] as List? ?? []).cast<Map>();
  final gst = toNum(b['gstPercent']);
  final half = (toNum(b['gstAmount']) / 2 * 100).round() / 100;
  String s(dynamic v) => '${v ?? ''}';
  const muted = pw.TextStyle(color: PdfColors.grey700);
  final strong = pw.TextStyle(fontWeight: pw.FontWeight.bold);

  pw.Widget total(String k, String v, {bool grand = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(k, style: grand ? strong.copyWith(fontSize: 14) : null),
          pw.Text(v, style: grand ? strong.copyWith(fontSize: 14) : null),
        ]),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (_) => [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(company.isEmpty ? 'Tax Invoice' : company, style: strong.copyWith(fontSize: 20)),
          pw.Text(gst > 0 ? 'Tax Invoice' : 'Bill of Supply', style: muted),
        ]),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text('Bill no: ${s(b['billNo'])}', style: strong),
          pw.Text('Date: ${fmtDate(b['date'])}'),
        ]),
      ]),
      pw.SizedBox(height: 16),
      pw.Container(
        width: 250,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('Bill to', style: muted),
          pw.Text(s(b['customerName']), style: strong),
          if (s(b['customerAddress']).isNotEmpty) pw.Text(s(b['customerAddress'])),
          if (s(b['customerMobile']).isNotEmpty) pw.Text('Mobile: ${s(b['customerMobile'])}'),
          if (s(b['customerGstin']).isNotEmpty) pw.Text('GSTIN: ${s(b['customerGstin'])}'),
        ]),
      ),
      pw.SizedBox(height: 16),
      pw.TableHelper.fromTextArray(
        headers: ['#', 'D.No', 'Colour', 'Size', 'Pcs', 'Rate', 'Amount'],
        data: [
          for (var i = 0; i < lines.length; i++)
            [
              '${i + 1}',
              s(lines[i]['dNo']),
              s(lines[i]['colour']),
              s(lines[i]['size']),
              fmtQty(lines[i]['pcs']),
              fmtMoney(lines[i]['rate']),
              fmtMoney(lines[i]['amount']),
            ],
        ],
        headerStyle: strong,
        headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3EEE6)),
        border: pw.TableBorder.all(color: PdfColors.grey400),
        cellAlignments: {4: pw.Alignment.centerRight, 5: pw.Alignment.centerRight, 6: pw.Alignment.centerRight},
      ),
      pw.SizedBox(height: 10),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.SizedBox(
          width: 230,
          child: pw.Column(children: [
            total('Total pcs', fmtQty(b['totalPcs'])),
            total('Sub total', fmtMoney(b['subTotal'])),
            if (toNum(b['discount']) > 0) total('Discount', '- ${fmtMoney(b['discount'])}'),
            if (gst > 0) total('CGST ${fmtQty(gst / 2)}%', fmtMoney(half)),
            if (gst > 0) total('SGST ${fmtQty(gst / 2)}%', fmtMoney(toNum(b['gstAmount']) - half)),
            pw.Divider(),
            total('Total', fmtMoney(b['total']), grand: true),
          ]),
        ),
      ),
      if (s(b['note']).isNotEmpty) pw.Text('Note: ${s(b['note'])}', style: muted),
      pw.SizedBox(height: 48),
      pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Authorised signature', style: muted)),
    ],
  ));
  return doc.save();
}

/// Opens the phone's print dialog (which can also save as PDF).
Future<void> printSaleBill(Map<String, dynamic> b, String company) async {
  final bytes = await saleBillPdf(b, company);
  await Printing.layoutPdf(name: 'Bill-${b['billNo']}', onLayout: (_) async => bytes);
}

/// Opens the share sheet (WhatsApp, mail, ...) with the PDF attached.
Future<void> shareSaleBill(Map<String, dynamic> b, String company) async {
  await Printing.sharePdf(bytes: await saleBillPdf(b, company), filename: 'Bill-${b['billNo']}.pdf');
}
