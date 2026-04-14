import 'dart:typed_data';

import 'package:flutter/material.dart' show BuildContext;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/customer.dart';
import '../models/order.dart';

class InvoiceService {
  // ── Brand palette (mirrors app theme #176B87) ─────────────────────────────

  static final _cPrimary = PdfColor.fromHex('176B87');
  static final _cPrimaryLight = PdfColor.fromHex('B4D4FF');
  static final _cDarkHeader = PdfColor.fromHex('0D4F63');
  static final _cBg = PdfColor.fromHex('EEF5FF');
  static final _cDark = PdfColor.fromHex('1A1A2E');
  static final _cGrey = PdfColor.fromHex('6B7280');
  static final _cError = PdfColor.fromHex('B00020');
  static final _cSuccess = PdfColor.fromHex('2E7D32');
  static final _cErrorBg = PdfColor.fromHex('FFF0F0');
  static final _cSuccessBg = PdfColor.fromHex('E8F5E9');

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Builds the PDF and returns raw bytes. Loads Noto Sans from Google Fonts
  /// for full Unicode support (₹ symbol). Falls back to built-in Helvetica if
  /// offline, using "Rs." in that case.
  Future<Uint8List> generateInvoicePdf(
    Order order, {
    Customer? customer,
  }) async {
    // Load Unicode-capable fonts (requires one-time internet fetch per device)
    pw.Font baseFont;
    pw.Font boldFont;
    bool hasUnicode = true;
    try {
      baseFont = await PdfGoogleFonts.notoSansRegular();
      boldFont = await PdfGoogleFonts.notoSansBold();
    } catch (_) {
      baseFont = pw.Font.helvetica();
      boldFont = pw.Font.helveticaBold();
      hasUnicode = false;
    }

    final theme = pw.ThemeData.withFont(base: baseFont, bold: boldFont);
    final doc = pw.Document(theme: theme);

    final invoiceNumber = _makeInvoiceNumber(order);
    final invoiceDate = DateFormat('dd MMM yyyy').format(order.date);
    final generatedAt =
        DateFormat("dd MMM yyyy 'at' hh:mm a").format(DateTime.now());

    // Currency prefix — uses ₹ only when Unicode font loaded, else "Rs."
    final currency = hasUnicode ? '₹ ' : 'Rs. ';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        theme: theme,
        header: (_) => _buildPageHeader(invoiceNumber, invoiceDate),
        footer: (_) => _buildPageFooter(generatedAt),
        build: (_) => [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(40, 28, 40, 8),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _buildBillTo(order, customer),
                pw.SizedBox(height: 24),
                _buildOrderTable(order),
                pw.SizedBox(height: 24),
                _buildPaymentSummary(order, currency),
                pw.SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Opens the system print/share sheet with the generated PDF.
  Future<void> openInvoicePreview(BuildContext context, Uint8List bytes) async {
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'Invoice',
    );
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  String _makeInvoiceNumber(Order order) {
    final d = DateFormat('yyyyMMdd').format(order.date);
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    final suffix = ts.length >= 4 ? ts.substring(ts.length - 4) : ts;
    return 'INV-$d-$suffix';
  }

  // ── Page header ────────────────────────────────────────────────────────────

  pw.Widget _buildPageHeader(String invoiceNumber, String invoiceDate) {
    return pw.Container(
      color: _cPrimary,
      padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 28),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Left — branding
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'TWETTER FACTORY',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Garment Inventory Management',
                style: pw.TextStyle(color: _cPrimaryLight, fontSize: 9),
              ),
            ],
          ),
          // Right — invoice meta
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'INVOICE',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 30,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                invoiceNumber,
                style: pw.TextStyle(color: _cPrimaryLight, fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                invoiceDate,
                style: pw.TextStyle(color: _cPrimaryLight, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Bill to card ───────────────────────────────────────────────────────────

  pw.Widget _buildBillTo(Order order, Customer? customer) {
    final contact = customer?.contactNo;
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _cBg,
        border: pw.Border.all(color: _cPrimaryLight, width: 1),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'BILL TO',
            style: pw.TextStyle(
              color: _cPrimary,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            order.customerName,
            style: pw.TextStyle(
              color: _cDark,
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          if (contact != null && contact.isNotEmpty) ...[
            pw.SizedBox(height: 4),
            pw.Text(
              'Contact: $contact',
              style: pw.TextStyle(color: _cGrey, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  // ── Order items table ──────────────────────────────────────────────────────

  pw.Widget _buildOrderTable(Order order) {
    final headerStyle = pw.TextStyle(
      color: _cPrimary,
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      letterSpacing: 1,
    );
    final bodyStyle = pw.TextStyle(color: _cDark, fontSize: 11);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Piece badge
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding:
              const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: pw.BoxDecoration(
            color: _cPrimary,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Text(
            'PIECE: ${order.piece}',
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        // Size / qty table
        pw.Table(
          border: pw.TableBorder(
            top: pw.BorderSide(color: _cPrimary, width: 2),
            left: const pw.BorderSide(color: PdfColors.grey300),
            right: const pw.BorderSide(color: PdfColors.grey300),
            bottom: const pw.BorderSide(color: PdfColors.grey300),
            horizontalInside:
                const pw.BorderSide(color: PdfColors.grey200),
            verticalInside: const pw.BorderSide(color: PdfColors.grey200),
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(2),
          },
          children: [
            // Header row
            pw.TableRow(
              decoration: pw.BoxDecoration(color: _cBg),
              children: [
                _tableCell('SIZE', style: headerStyle),
                _tableCell('QTY ORDERED', style: headerStyle),
              ],
            ),
            // Data rows
            ...order.sizesQuantityMap.entries.map(
              (e) => pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.white),
                children: [
                  _tableCell(e.key, style: bodyStyle),
                  _tableCell(e.value.toString(), style: bodyStyle),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Payment summary box ────────────────────────────────────────────────────

  pw.Widget _buildPaymentSummary(Order order, String currency) {
    final hasDue = order.paymentDue > 0;
    final balanceColor = hasDue ? _cError : _cSuccess;
    final balanceBg = hasDue ? _cErrorBg : _cSuccessBg;

    return pw.Container(
      padding: const pw.EdgeInsets.all(20),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _cPrimaryLight),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Column(
        children: [
          _payRow('Total Amount',
              '$currency${order.totalPayment.toStringAsFixed(2)}'),
          pw.Divider(color: PdfColors.grey200, height: 1),
          pw.SizedBox(height: 8),
          _payRow('Payment Received',
              '$currency${order.paymentDone.toStringAsFixed(2)}'),
          pw.SizedBox(height: 12),
          // Balance due — highlighted
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(
                horizontal: 16, vertical: 12),
            decoration: pw.BoxDecoration(
              color: balanceBg,
              borderRadius:
                  const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Balance Due',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: balanceColor,
                  ),
                ),
                pw.Text(
                  '$currency${order.paymentDue.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: balanceColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Page footer ────────────────────────────────────────────────────────────

  pw.Widget _buildPageFooter(String generatedAt) {
    return pw.Column(
      children: [
        // Thin accent line above footer
        pw.Container(height: 2, color: _cPrimary),
        pw.Container(
          color: _cDarkHeader,
          padding: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Thank you for your business!',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Generated: $generatedAt',
                style: pw.TextStyle(color: _cPrimaryLight, fontSize: 8),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Reusable widgets ───────────────────────────────────────────────────────

  pw.Widget _tableCell(String text, {required pw.TextStyle style}) {
    return pw.Padding(
      padding:
          const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: pw.Text(text, style: style),
    );
  }

  pw.Widget _payRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(color: _cDark, fontSize: 12)),
          pw.Text(value,
              style: pw.TextStyle(
                  color: _cDark,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }
}
