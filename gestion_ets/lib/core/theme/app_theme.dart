import 'package:flutter/material.dart';

/// Tema de la aplicación basado en **Material Design 3** con la identidad
/// visual de la **ESCOM · IPN**: azul institucional (`#006699`) sobre fondos
/// blancos y azul hielo, con acentos azul cobalto/cian para los realces.
///
/// Se construye sobre un [ColorScheme.fromSeed] (para garantizar combinaciones
/// accesibles en claro y oscuro) pero fija el azul ESCOM exacto como color
/// primario, de modo que la marca se respete con fidelidad.
abstract final class AppTheme {
  /// Azul institucional de la ESCOM-IPN (idéntico al escudo oficial).
  static const Color azulEscom = Color(0xFF006699);
  static const Color azulEscomClaro = Color(0xFF0088CC);
  static const Color azulEscomOscuro = Color(0xFF00446B);

  /// Acento azul cian para realces sutiles (íconos, indicadores, chips).
  static const Color azulAcento = Color(0xFF0284C7);

  /// Fondo blanco con un matiz azulado muy sutil para que las tarjetas blancas
  /// destaquen con limpieza.
  static const Color fondoClaro = Color(0xFFF3F8FC);

  /// Degradado azul ESCOM usado en encabezados y emblemas institucionales.
  static const LinearGradient gradienteEscom = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[azulEscomClaro, azulEscomOscuro],
  );

  static ThemeData get claro => _construir(Brightness.light);

  static ThemeData get oscuro => _construir(Brightness.dark);

  static ThemeData _construir(Brightness brillo) {
    final bool esClaro = brillo == Brightness.light;

    final ColorScheme base = ColorScheme.fromSeed(
      seedColor: azulEscom,
      brightness: brillo,
    );
    final ColorScheme esquema = base.copyWith(
      primary: esClaro ? azulEscom : const Color(0xFF7CC8F8),
      onPrimary: esClaro ? Colors.white : azulEscomOscuro,
      primaryContainer: esClaro ? const Color(0xFFD6EEF9) : const Color(0xFF0A3D5C),
      onPrimaryContainer: esClaro ? azulEscomOscuro : const Color(0xFFD6EEF9),
      secondary: esClaro ? const Color(0xFF1D5B79) : const Color(0xFF9CD3F5),
      secondaryContainer: esClaro ? const Color(0xFFE3F2FA) : const Color(0xFF143A52),
      onSecondaryContainer: esClaro ? azulEscomOscuro : const Color(0xFFE3F2FA),
      tertiary: esClaro ? azulAcento : const Color(0xFF38BDF8),
      tertiaryContainer: esClaro ? const Color(0xFFE0F2FE) : const Color(0xFF0C4A6E),
      onTertiaryContainer: esClaro ? const Color(0xFF075985) : const Color(0xFFE0F2FE),
    );

    final Color fondo = esClaro ? fondoClaro : const Color(0xFF0B1622);

    return ThemeData(
      useMaterial3: true,
      brightness: brillo,
      colorScheme: esquema,
      scaffoldBackgroundColor: fondo,
      appBarTheme: AppBarTheme(
        backgroundColor: esClaro ? azulEscom : const Color(0xFF0F2030),
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 3,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Color(0xCCFFFFFF),
        indicatorColor: Colors.white,
        dividerColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: esClaro ? Colors.white : const Color(0xFF132638),
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: esClaro ? const Color(0x1A006699) : esquema.outlineVariant,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: esClaro ? azulEscom : esquema.primaryContainer,
        foregroundColor: esClaro ? Colors.white : esquema.onPrimaryContainer,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: esClaro
            ? azulEscom.withValues(alpha: 0.04)
            : esquema.surfaceContainerHighest.withValues(alpha: 0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: esClaro
                ? azulEscom.withValues(alpha: 0.16)
                : esquema.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: esquema.primary, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: esClaro ? Colors.white : const Color(0xFF0F2030),
        indicatorColor: esquema.primary.withValues(alpha: esClaro ? 0.14 : 0.30),
        elevation: 3,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (Set<WidgetState> estados) => TextStyle(
            fontSize: 12,
            fontWeight: estados.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: estados.contains(WidgetState.selected)
                ? esquema.primary
                : esquema.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> estados) => IconThemeData(
            color: estados.contains(WidgetState.selected)
                ? esquema.primary
                : esquema.onSurfaceVariant,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: esClaro ? const Color(0xFFEAF4FA) : esquema.surfaceContainerHigh,
        selectedColor: esquema.primaryContainer,
        labelStyle: TextStyle(color: esquema.onSurface, fontWeight: FontWeight.w500),
        side: BorderSide(
          color: esClaro ? const Color(0x22006699) : Colors.transparent,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll<Color>(
          esClaro ? const Color(0xFFEAF4FA) : esquema.surfaceContainerHigh,
        ),
        dataRowMinHeight: 52,
        dataRowMaxHeight: 64,
      ),
      dividerTheme: DividerThemeData(
        color: esquema.outlineVariant.withValues(alpha: 0.5),
        space: 24,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
