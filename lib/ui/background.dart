import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Fondo degradado al estilo de la app CCI SPS.
class CciBackground extends StatelessWidget {
  const CciBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(decoration: cciBackgroundDecoration(), child: child);
  }
}
