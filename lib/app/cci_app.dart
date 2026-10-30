import 'package:flutter/material.dart';

import '../domain/event_info.dart';
import '../ui/background.dart';
import '../ui/splash_page.dart';
import 'theme.dart';

class CciApp extends StatelessWidget {
  const CciApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: EventInfo.brand,
      debugShowCheckedModeBanner: false,
      theme: buildCciTheme(),
      builder: (context, child) {
        final width = MediaQuery.sizeOf(context).width;
        final maxWidth = cciAppMaxWidth(width);
        return CciBackground(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: const SplashPage(),
    );
  }
}
