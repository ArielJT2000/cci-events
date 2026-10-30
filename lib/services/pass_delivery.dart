import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../domain/attendee.dart';
import '../domain/cci_event.dart';
import '../domain/event_info.dart';
import 'pass_pdf.dart';

enum PassDeliveryStatus { sent, notConfigured, failed }

class PassDeliveryResult {
  const PassDeliveryResult({required this.status, this.message});

  final PassDeliveryStatus status;
  final String? message;

  bool get sent => status == PassDeliveryStatus.sent;
}

String passMessage(Attendee attendee, {String? eventName}) {
  final event = eventName ?? EventInfo.fullName;
  return 'Hola ${attendee.name}. Tu pase para $event está listo. '
      'Ábrelo desde el correo para agregarlo a Apple Wallet o descargar el PDF.';
}

Future<Uint8List> _buildPdfBytes(Attendee attendee) async {
  final logo = await rootBundle.load(CciAssets.logoGloboGris);
  // Globo gris oscuro sobre placa blanca (se ve bien en el centro del QR).
  final qrLogo = await rootBundle.load(CciAssets.logoGloboGris);
  return buildPassPdf(
    attendee: attendee,
    logoBytes: logo.buffer.asUint8List(),
    qrLogoBytes: qrLogo.buffer.asUint8List(),
  );
}

Future<void> sharePassPdf(Attendee attendee, {Rect? origin}) async {
  final bytes = await _buildPdfBytes(attendee);
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          bytes,
          mimeType: 'application/pdf',
          name: 'pase-${attendee.token}.pdf',
        ),
      ],
      text: passMessage(attendee),
      subject: 'Pase ${EventInfo.fullName}',
      sharePositionOrigin: origin,
    ),
  );
}

/// Envía el pase por correo vía Cloud Function (PDF en base64; Storage es opcional).
///
/// [uploadToStorage]: en importaciones masivas conviene `false` (más rápido;
/// el PDF ya va en base64). En envío individual puede quedar en `true`.
Future<PassDeliveryResult> deliverPassSilently(
  Attendee attendee, {
  CciEvent? event,
  bool uploadToStorage = true,
  Duration timeout = const Duration(seconds: 45),
}) async {
  if (attendee.email.isEmpty) {
    return const PassDeliveryResult(
      status: PassDeliveryStatus.failed,
      message: 'Este registro no tiene correo.',
    );
  }

  try {
    final bytes = await _buildPdfBytes(attendee).timeout(timeout);
    final pdfBase64 = base64Encode(bytes);
    String? pdfUrl;

    // Storage es opcional; en web a menudo tarda o cuelga por CORS/reglas.
    if (uploadToStorage) {
      try {
        final fileName = 'pase-${attendee.token}.pdf';
        final ref = FirebaseStorage.instance.ref('passes/$fileName');
        await ref
            .putData(bytes, SettableMetadata(contentType: 'application/pdf'))
            .timeout(const Duration(seconds: 12));
        pdfUrl = await ref.getDownloadURL().timeout(const Duration(seconds: 8));
      } catch (error) {
        debugPrint('Storage upload skipped: $error');
      }
    }

    final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
        .httpsCallable(
          'sendPassEmail',
          options: HttpsCallableOptions(timeout: timeout),
        );

    await callable.call(<String, dynamic>{
      'email': attendee.email,
      'name': attendee.name,
      'token': attendee.token,
      'qrPayload': attendee.qrPayload,
      'pdfBase64': pdfBase64,
      'pdfUrl': ?pdfUrl,
      'eventName': event?.name ?? EventInfo.fullName,
      'eventId': attendee.eventId,
      'durationDays': event?.days ?? 1,
      'startsAt': event?.startsAt?.toUtc().toIso8601String(),
      'location': '${EventInfo.church}, ${EventInfo.location}',
    });

    return const PassDeliveryResult(status: PassDeliveryStatus.sent);
  } on TimeoutException catch (error) {
    debugPrint('Email delivery timeout: $error');
    return const PassDeliveryResult(
      status: PassDeliveryStatus.failed,
      message:
          'El envío tardó demasiado. El pase quedó registrado; reintenta el correo desde Personas.',
    );
  } on FirebaseFunctionsException catch (error) {
    debugPrint('Email function error: ${error.code} ${error.message}');
    if (error.code == 'failed-precondition' ||
        error.code == 'not-found' ||
        error.code == 'unimplemented') {
      return PassDeliveryResult(
        status: PassDeliveryStatus.notConfigured,
        message: error.message,
      );
    }
    return PassDeliveryResult(
      status: PassDeliveryStatus.failed,
      message: error.message ?? 'No se pudo enviar el correo.',
    );
  } catch (error) {
    debugPrint('Email delivery error: $error');
    final text = '$error';
    if (text.contains('object-not-found') || text.contains('storage')) {
      return const PassDeliveryResult(
        status: PassDeliveryStatus.notConfigured,
        message:
            'Firebase Storage o la function sendPassEmail aún no están listos. Ver firebase/EMAIL_WALLET.md.',
      );
    }
    return PassDeliveryResult(status: PassDeliveryStatus.failed, message: text);
  }
}
