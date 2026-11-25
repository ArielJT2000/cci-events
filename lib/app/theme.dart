import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

abstract final class CciColors {
  /// Degradado oficial CCI SPS (`getGradientBackground` en CCI-App).
  static const gradientTop = Color(0xFF1A1A1A);
  static const gradientMid = Color(0xFF161616);
  static const gradientBottom = Color(0xFF000000);
  static const black = Color(0xFF000000);
  static const card = Color(0xFF2A2A2A);
  static const orange = Color(0xFFFF6A00);

  /// Teal del wordmark “Eventos” (referencia Canva #5cafad).
  static const eventsTeal = Color(0xFF5CAFAD);
  static const white = Color(0xFFFFFFFF);
  static const muted = Color(0xFF8E8E93);
  static const line = Color(0xFF2A2A2A);
  static const ok = Color(0xFF3DDC97);
  static const warn = Color(0xFFF4A340);
  static const bad = Color(0xFFFF5A5F);
}

abstract final class CciAssets {
  static const logo = 'assets/brand/logo_cci_globo.png';
  static const splashLogo = 'assets/brand/splash_logo.png';
  static const logoGloboGris = 'assets/brand/logo_globo_gris.png';
  static const logoGloboBlanco = 'assets/brand/logo_globo_blanco.png';

  /// Globo gris sobre fondo blanco para el centro del QR.
  static const qrLogo = 'assets/brand/qr_logo_cci.png';
  static const mundo = 'assets/brand/mundo.png';
}

/// Tipografía como en CCI SPS.
const String kFontFamily = 'SF Pro Display';
const String kEventsScriptFamily = 'Alpha Brights';

/// Ancho a partir del cual usamos layout de escritorio (rail + 2 columnas).
const double kCciWideBreakpoint = 900;

/// Columna tipo teléfono (móvil / ventana estrecha).
const double kCciPhoneMaxWidth = 560;

/// Contenido máximo en web / desktop.
const double kCciDesktopMaxWidth = 1180;

bool cciIsWideLayout(double width) => width >= kCciWideBreakpoint;

bool cciIsWide(BuildContext context) =>
    cciIsWideLayout(MediaQuery.sizeOf(context).width);

double cciAppMaxWidth(double screenWidth) {
  if (cciIsWideLayout(screenWidth)) return kCciDesktopMaxWidth;
  // Móvil / tablet: usa el ancho real (sin columna artificial de 560).
  return screenWidth;
}

BoxDecoration cciBackgroundDecoration() {
  return const BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        CciColors.gradientTop,
        CciColors.gradientMid,
        CciColors.gradientBottom,
      ],
      stops: [0.0, 0.6, 1.0],
    ),
  );
}

double cciHorizontalPadding(double screenWidth) {
  if (screenWidth < 360) return 20;
  if (screenWidth < 400) return 24;
  if (screenWidth < 600) return 28;
  if (screenWidth < 900) return 36;
  return 40;
}

TextStyle cciTitulo(double screenWidth) {
  final fontSize = screenWidth < 360 ? 42.0 : 56.0;
  return TextStyle(
    color: CciColors.white,
    fontFamily: kFontFamily,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.1,
    fontSize: fontSize,
    decoration: TextDecoration.none,
  );
}

TextStyle cciSubtitulo(double screenWidth) {
  final fontSize = screenWidth < 360 ? 20.0 : 24.0;
  return TextStyle(
    color: CciColors.muted,
    fontFamily: kFontFamily,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.38,
    height: 1.2,
    fontSize: fontSize,
    decoration: TextDecoration.none,
  );
}

TextStyle cciHero(double screenWidth) {
  final fontSize = screenWidth < 360
      ? 56.0
      : screenWidth >= kCciWideBreakpoint
      ? 64.0
      : 72.0;
  return TextStyle(
    color: CciColors.white,
    fontFamily: kFontFamily,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.0,
    height: 0.95,
    fontSize: fontSize,
    decoration: TextDecoration.none,
  );
}

TextStyle cciHeroSmall(double screenWidth) {
  final fontSize = screenWidth < 360
      ? 20.0
      : screenWidth >= kCciWideBreakpoint
      ? 22.0
      : 24.0;
  return TextStyle(
    color: CciColors.white,
    fontFamily: kFontFamily,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.2,
    fontSize: fontSize,
    decoration: TextDecoration.none,
  );
}

TextStyle cciSectionTitle(double screenWidth) {
  final fontSize = screenWidth < 360 ? 28.0 : 32.0;
  return TextStyle(
    color: CciColors.white,
    fontFamily: kFontFamily,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.1,
    fontSize: fontSize,
    decoration: TextDecoration.none,
  );
}

ThemeData buildCciTheme() {
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: CciColors.line),
  );

  // Tipografía nativa de iOS (San Francisco / Cupertino).
  final cupertinoTypography = Typography.material2021(
    platform: TargetPlatform.iOS,
  );
  final textTheme = cupertinoTypography.white.apply(
    bodyColor: CciColors.white,
    displayColor: CciColors.white,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    platform: TargetPlatform.iOS,
    typography: cupertinoTypography,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    // Opaco para que las rutas no dejen ver la pantalla de abajo.
    scaffoldBackgroundColor: CciColors.gradientBottom,
    canvasColor: CciColors.gradientBottom,
    colorScheme: const ColorScheme.dark(
      primary: CciColors.orange,
      onPrimary: CciColors.white,
      surface: CciColors.card,
      error: CciColors.bad,
    ),
    cupertinoOverrideTheme: const CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: CciColors.orange,
      scaffoldBackgroundColor: Colors.transparent,
      textTheme: CupertinoTextThemeData(
        primaryColor: CciColors.white,
        textStyle: TextStyle(
          fontFamily: '.SF Pro Text',
          color: CciColors.white,
          fontSize: 17,
        ),
        navTitleTextStyle: TextStyle(
          fontFamily: '.SF Pro Text',
          color: CciColors.white,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        navLargeTitleTextStyle: TextStyle(
          fontFamily: '.SF Pro Display',
          color: CciColors.white,
          fontSize: 34,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: CciColors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: 17,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xE6101010),
      indicatorColor: CciColors.orange.withValues(alpha: 0.22),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? CciColors.white : CciColors.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? CciColors.orange : CciColors.muted,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: CciColors.orange.withValues(alpha: 0.22),
      selectedIconTheme: const IconThemeData(color: CciColors.orange),
      unselectedIconTheme: const IconThemeData(color: CciColors.muted),
      selectedLabelTextStyle: const TextStyle(
        color: CciColors.white,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      unselectedLabelTextStyle: const TextStyle(
        color: CciColors.muted,
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CciColors.card.withValues(alpha: 0.92),
      hintStyle: const TextStyle(color: CciColors.muted),
      labelStyle: const TextStyle(color: CciColors.muted),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: CciColors.orange, width: 1.4),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: CciColors.card,
      contentTextStyle: TextStyle(color: CciColors.white),
      behavior: SnackBarBehavior.floating,
    ),
    filledButtonTheme: const FilledButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(shape)),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: CciColors.card),
  );
}
