import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app/theme.dart';

/// QR de CCI con el globo en el centro (ECC alta para que escanee).
///
/// [onDark]: módulos y logo blancos, sin placa de fondo (para UI oscura).
class CciQrCode extends StatelessWidget {
  const CciQrCode({
    super.key,
    required this.data,
    this.size = 220,
    this.onDark = false,
  });

  final String data;
  final double size;

  /// QR blanco + logo blanco sin fondo, para pantallas oscuras.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final plate = size * 0.26;
    final logo = plate * 0.78;
    final moduleColor = onDark ? CciColors.white : Colors.black;
    final bgColor = onDark ? Colors.transparent : CciColors.white;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          QrImageView(
            data: data,
            size: size,
            backgroundColor: bgColor,
            padding: EdgeInsets.all(onDark ? 4 : 8),
            errorCorrectionLevel: QrErrorCorrectLevel.H,
            gapless: true,
            eyeStyle: QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: moduleColor,
            ),
            dataModuleStyle: QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: moduleColor,
            ),
          ),
          if (onDark)
            Image.asset(
              CciAssets.logoGloboBlanco,
              fit: BoxFit.contain,
              width: logo,
              height: logo,
              filterQuality: FilterQuality.high,
            )
          else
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
