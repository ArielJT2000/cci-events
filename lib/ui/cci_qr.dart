import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app/theme.dart';

/// QR de CCI con el globo en el centro (ECC alta para que escanee).
class CciQrCode extends StatelessWidget {
  const CciQrCode({super.key, required this.data, this.size = 220});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Placa blanca + logo (~22%): se lee bien y no “rompe” los módulos.
    final plate = size * 0.26;
    final logo = plate * 0.78;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          QrImageView(
            data: data,
            size: size,
            backgroundColor: CciColors.white,
            padding: const EdgeInsets.all(8),
            errorCorrectionLevel: QrErrorCorrectLevel.H,
            // true = módulos negros sólidos (sin rejilla blanca).
            gapless: true,
            eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: Colors.black,
            ),
            dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Colors.black,
            ),
          ),
          Container(
            width: plate,
            height: plate,
            decoration: BoxDecoration(
              color: CciColors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            padding: const EdgeInsets.all(4),
            child: Image.asset(
              CciAssets.logoGloboGris,
              fit: BoxFit.contain,
              width: logo,
              height: logo,
              filterQuality: FilterQuality.high,
            ),
          ),
        ],
      ),
    );
  }
}
