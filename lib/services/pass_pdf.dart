import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/attendee.dart';
import '../domain/event_info.dart';
import '../domain/phone.dart';

Future<Uint8List> buildPassPdf({
  required Attendee attendee,
  required Uint8List logoBytes,
  Uint8List? qrLogoBytes,
}) async {
  final logo = pw.MemoryImage(logoBytes);
  final qrLogo = pw.MemoryImage(qrLogoBytes ?? logoBytes);
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'),
  );
  final orange = PdfColor.fromHex('#FF6A00');
  final muted = PdfColor.fromHex('#C8C8C8');
  final document = pw.Document();

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      build: (context) {
        return pw.Container(
          width: double.infinity,
          color: PdfColors.black,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Image(logo, height: 88, fit: pw.BoxFit.contain),
              pw.SizedBox(height: 10),
              pw.Text(
                EventInfo.brand,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.4,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                EventInfo.tagline,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(color: muted, fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                '${EventInfo.church} · ${EventInfo.location}',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(color: muted, fontSize: 9),
              ),
              pw.SizedBox(height: 16),
              pw.Container(height: 2, width: 64, color: orange),
              pw.SizedBox(height: 16),
              pw.Text(
                'PASE DE INGRESO',
                style: pw.TextStyle(
                  color: orange,
                  fontSize: 11,
                  letterSpacing: 2,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                attendee.name,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                formatPhone(attendee.phone),
                style: pw.TextStyle(color: muted, fontSize: 12),
              ),
              if (attendee.email.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  attendee.email,
                  style: pw.TextStyle(color: muted, fontSize: 11),
                ),
              ],
              pw.SizedBox(height: 10),
              ...attendee.opsSummaryLines.map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  child: pw.Text(
                    line,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(color: PdfColors.white, fontSize: 11),
                  ),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: orange, width: 1.2),
                  borderRadius: pw.BorderRadius.circular(20),
                ),
                child: pw.Text(
                  'Pase de acceso',
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 11),
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(16),
                ),
                child: pw.SizedBox(
                  width: 200,
                  height: 200,
                  child: pw.Stack(
                    alignment: pw.Alignment.center,
                    children: [
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(
                          errorCorrectLevel: pw.BarcodeQRCorrectionLevel.high,
                        ),
                        data: attendee.qrPayload,
                        width: 200,
                        height: 200,
                        drawText: false,
                        color: PdfColors.black,
                      ),
                      pw.Container(
                        width: 58,
                        height: 58,
                        color: PdfColors.white,
                        padding: const pw.EdgeInsets.all(3),
                        child: pw.Image(qrLogo, fit: pw.BoxFit.contain),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Código manual  ${attendee.tokenLabel}',
                style: pw.TextStyle(color: PdfColors.white, fontSize: 12),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Este pase es personal. En la entrada se escanea el QR.',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(color: muted, fontSize: 9),
              ),
            ],
          ),
        );
      },
    ),
  );

  return document.save();
}
