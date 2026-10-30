import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'background.dart';

/// Empuja una pantalla con transición fluida (slide corto + fade).
Future<T?> cciPush<T extends Object?>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(_CciPageRoute<T>(page: page));
}

Future<T?> cciPushReplacement<T extends Object?, TO extends Object?>(
  BuildContext context,
  Widget page, {
  TO? result,
}) {
  return Navigator.of(
    context,
  ).pushReplacement<T, TO>(_CciPageRoute<T>(page: page), result: result);
}

class _CciPageRoute<T> extends PageRouteBuilder<T> {
  _CciPageRoute({required Widget page})
    : super(
        opaque: true,
        barrierColor: CciColors.gradientBottom,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) {
          return CciBackground(child: page);
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final incoming = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          final outgoing = CurvedAnimation(
            parent: secondaryAnimation,
            curve: Curves.easeOutCubic,
          );

          return SlideTransition(
            position: Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(-0.08, 0),
            ).animate(outgoing),
            child: FadeTransition(
              opacity: Tween<double>(begin: 1, end: 0.86).animate(outgoing),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.12, 0),
                  end: Offset.zero,
                ).animate(incoming),
                child: FadeTransition(
                  opacity: Tween<double>(begin: 0, end: 1).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
                    ),
                  ),
                  child: child,
                ),
              ),
            ),
          );
        },
      );
}
