import 'package:flutter/material.dart';

/// Tema bağımsız ortak marka renkleri (Özgün Rota tasarım sistemi).
class BeenHereBrandColors {
  BeenHereBrandColors._();

  /// Adaçayı-lime vurgu (#74D680)
  static const Color accent = Color(0xFF74D680);

  /// Uyarı / puan sarısı (#FBBF24)
  static const Color warning = Color(0xFFFBBF24);

  /// Uyarı sarısı üzerindeki metin (#1C1917)
  static const Color onWarning = Color(0xFF1C1917);
}

/// Koyu tema paleti: derin arduvaz-lacivert yüzeyler, adaçayı-lime vurgu.
///
/// Kaynak: Özgün Rota Travel Discovery Design System.
class BeenHereDarkColors {
  BeenHereDarkColors._();

  // --- Material 3 renk rolleri (tasarım sistemi) ---
  static const Color primary = Color(0xFF90F399);
  static const Color onPrimary = Color(0xFF003912);
  static const Color primaryContainer = Color(0xFF74D680);
  static const Color onPrimaryContainer = Color(0xFF003912);
  static const Color secondary = Color(0xFFA9D1A7);
  static const Color onSecondary = Color(0xFF14371A);
  static const Color secondaryContainer = Color(0xFF2A3147);
  static const Color onSecondaryContainer = Color(0xFFE2E8F0);
  static const Color tertiary = Color(0xFFFFD3CD);
  static const Color onTertiary = Color(0xFF54201B);
  static const Color error = Color(0xFFFFB4AB);
  static const Color onError = Color(0xFF690005);
  static const Color background = Color(0xFF131622);
  static const Color onBackground = Color(0xFFF1F5F9);
  static const Color surface = Color(0xFF1B1F2E);
  static const Color surfaceDim = Color(0xFF131622);
  static const Color surfaceBright = Color(0xFF2A3045);
  static const Color surfaceContainerLowest = Color(0xFF131622);
  static const Color surfaceContainerLow = Color(0xFF1E2233);
  static const Color surfaceContainer = Color(0xFF24293D);
  static const Color surfaceContainerHigh = Color(0xFF2E344B);
  static const Color surfaceContainerHighest = Color(0xFF383F59);
  static const Color onSurface = Color(0xFFF8FAFC);
  static const Color onSurfaceVariant = Color(0xFF9CA6BE);
  static const Color outline = Color(0xFF6E7891);
  static const Color outlineVariant = Color(0xFF333A52);
  static const Color scrim = Color(0xFF090B12);

  // --- Tema bağımsız ortak tonlar ---
  static const Color accent = BeenHereBrandColors.accent;
  static const Color warning = BeenHereBrandColors.warning;
  static const Color onWarning = BeenHereBrandColors.onWarning;

  // --- Mevcut ekranların kullandığı eski isimler (yeni paletle eşlendi) ---

  /// Yükseltilmiş yüzeyler, etiket/buton konteynerları (surfaceContainerHigh)
  static const Color surfaceElevated = surfaceContainerHigh;

  /// Birincil rota/aksiyon vurgusu (primary)
  static const Color primaryCompass = primary;

  /// İkincil vurgu (secondary)
  static const Color secondaryAmber = secondary;

  /// Birincil metin (onSurface)
  static const Color textPrimary = onSurface;

  /// İkincil açıklama metinleri (onSurfaceVariant)
  static const Color textSecondary = onSurfaceVariant;

  /// Kart kenarlıkları ve ince bölücüler (outlineVariant)
  static const Color borderSubtle = outlineVariant;

  /// Doğrulanmış rozetler ve yeşil bayraklar (accent)
  static const Color verifiedEmerald = accent;

  /// Puan yıldızı, gezgin ligleri ve madalyalar (warning)
  static const Color goldLeague = warning;
}

/// Aydınlık tema paleti: açık adaçayı yüzeyler, koyu botanik yeşil vurgu.
///
/// Kaynak: Özgün Rota Travel Discovery Design System.
class BeenHereLightColors {
  BeenHereLightColors._();

  // --- Material 3 renk rolleri (tasarım sistemi) ---
  static const Color primary = Color(0xFF006E29);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFF74D680);
  static const Color onPrimaryContainer = Color(0xFF003912);
  static const Color secondary = Color(0xFF436745);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFC1EABF);
  static const Color onSecondaryContainer = Color(0xFF14371A);
  static const Color tertiary = Color(0xFF8D4C45);
  static const Color onTertiary = Color(0xFFFFFFFF);
  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF6FBF1);
  static const Color onBackground = Color(0xFF171D17);
  static const Color surface = Color(0xFFF6FBF1);
  static const Color surfaceDim = Color(0xFFD6DCD2);
  static const Color surfaceBright = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF0F5EB);
  static const Color surfaceContainer = Color(0xFFEAF0E5);
  static const Color surfaceContainerHigh = Color(0xFFE4EAE0);
  static const Color surfaceContainerHighest = Color(0xFFDFE4DA);
  static const Color onSurface = Color(0xFF171D17);
  static const Color onSurfaceVariant = Color(0xFF3F4A3E);
  static const Color outline = Color(0xFF6F7A6D);
  static const Color outlineVariant = Color(0xFFBECABA);
  static const Color scrim = Color(0xFF000000);

  // --- Tema bağımsız ortak tonlar ---
  static const Color accent = BeenHereBrandColors.accent;
  static const Color warning = BeenHereBrandColors.warning;
  static const Color onWarning = BeenHereBrandColors.onWarning;

  // --- Mevcut ekranların kullandığı eski isimler (yeni paletle eşlendi) ---

  /// Yükseltilmiş yüzeyler, etiket/buton konteynerları (surfaceContainerHigh)
  static const Color surfaceElevated = surfaceContainerHigh;

  /// Birincil rota/aksiyon vurgusu (primary)
  static const Color primaryCompass = primary;

  /// İkincil vurgu (secondary)
  static const Color secondaryAmber = secondary;

  /// Birincil metin (onSurface)
  static const Color textPrimary = onSurface;

  /// İkincil açıklama metinleri (onSurfaceVariant)
  static const Color textSecondary = onSurfaceVariant;

  /// Kart kenarlıkları ve ince bölücüler (outlineVariant)
  static const Color borderSubtle = outlineVariant;

  /// Doğrulanmış rozetler ve yeşil bayraklar (primary)
  static const Color verifiedEmerald = primary;

  /// Puan yıldızı, gezgin ligleri ve madalyalar (warning)
  static const Color goldLeague = warning;

  /// Açık adaçayı konteyner tonu (secondaryContainer)
  static const Color softSky = secondaryContainer;
}

/// Uygulama Genelinde Reaktif Tema Kontrolcüsü
class BeenHereThemeController extends ChangeNotifier {
  BeenHereThemeController._();

  static final BeenHereThemeController instance = BeenHereThemeController._();

  ThemeMode _themeMode = ThemeMode.dark;

  ThemeMode get themeMode => _themeMode;

  bool get isDark => _themeMode == ThemeMode.dark;

  void toggleTheme() {
    _themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setDark() {
    if (_themeMode != ThemeMode.dark) {
      _themeMode = ThemeMode.dark;
      notifyListeners();
    }
  }

  void setLight() {
    if (_themeMode != ThemeMode.light) {
      _themeMode = ThemeMode.light;
      notifyListeners();
    }
  }
}

/// Aktif temaya göre dinamik renk dönen arayüz. Eski isimler geriye dönük
/// uyumluluk için korunur; yeni kodda Material 3 rol isimlerini tercih et.
class BeenHereColors {
  BeenHereColors._();

  static bool get _isDark => BeenHereThemeController.instance.isDark;

  static Color _pick(Color dark, Color light) => _isDark ? dark : light;

  // --- Material 3 renk rolleri ---
  static Color get primary =>
      _pick(BeenHereDarkColors.primary, BeenHereLightColors.primary);
  static Color get onPrimary =>
      _pick(BeenHereDarkColors.onPrimary, BeenHereLightColors.onPrimary);
  static Color get primaryContainer =>
      _pick(BeenHereDarkColors.primaryContainer, BeenHereLightColors.primaryContainer);
  static Color get onPrimaryContainer =>
      _pick(BeenHereDarkColors.onPrimaryContainer, BeenHereLightColors.onPrimaryContainer);
  static Color get secondary =>
      _pick(BeenHereDarkColors.secondary, BeenHereLightColors.secondary);
  static Color get onSecondary =>
      _pick(BeenHereDarkColors.onSecondary, BeenHereLightColors.onSecondary);
  static Color get secondaryContainer =>
      _pick(BeenHereDarkColors.secondaryContainer, BeenHereLightColors.secondaryContainer);
  static Color get onSecondaryContainer =>
      _pick(BeenHereDarkColors.onSecondaryContainer, BeenHereLightColors.onSecondaryContainer);
  static Color get tertiary =>
      _pick(BeenHereDarkColors.tertiary, BeenHereLightColors.tertiary);
  static Color get onTertiary =>
      _pick(BeenHereDarkColors.onTertiary, BeenHereLightColors.onTertiary);
  static Color get error =>
      _pick(BeenHereDarkColors.error, BeenHereLightColors.error);
  static Color get onError =>
      _pick(BeenHereDarkColors.onError, BeenHereLightColors.onError);
  static Color get background =>
      _pick(BeenHereDarkColors.background, BeenHereLightColors.background);
  static Color get onBackground =>
      _pick(BeenHereDarkColors.onBackground, BeenHereLightColors.onBackground);
  static Color get surface =>
      _pick(BeenHereDarkColors.surface, BeenHereLightColors.surface);
  static Color get surfaceDim =>
      _pick(BeenHereDarkColors.surfaceDim, BeenHereLightColors.surfaceDim);
  static Color get surfaceBright =>
      _pick(BeenHereDarkColors.surfaceBright, BeenHereLightColors.surfaceBright);
  static Color get surfaceContainerLowest =>
      _pick(BeenHereDarkColors.surfaceContainerLowest, BeenHereLightColors.surfaceContainerLowest);
  static Color get surfaceContainerLow =>
      _pick(BeenHereDarkColors.surfaceContainerLow, BeenHereLightColors.surfaceContainerLow);
  static Color get surfaceContainer =>
      _pick(BeenHereDarkColors.surfaceContainer, BeenHereLightColors.surfaceContainer);
  static Color get surfaceContainerHigh =>
      _pick(BeenHereDarkColors.surfaceContainerHigh, BeenHereLightColors.surfaceContainerHigh);
  static Color get surfaceContainerHighest =>
      _pick(BeenHereDarkColors.surfaceContainerHighest, BeenHereLightColors.surfaceContainerHighest);
  static Color get onSurface =>
      _pick(BeenHereDarkColors.onSurface, BeenHereLightColors.onSurface);
  static Color get onSurfaceVariant =>
      _pick(BeenHereDarkColors.onSurfaceVariant, BeenHereLightColors.onSurfaceVariant);
  static Color get outline =>
      _pick(BeenHereDarkColors.outline, BeenHereLightColors.outline);
  static Color get outlineVariant =>
      _pick(BeenHereDarkColors.outlineVariant, BeenHereLightColors.outlineVariant);
  static Color get scrim =>
      _pick(BeenHereDarkColors.scrim, BeenHereLightColors.scrim);

  // --- Ortak tonlar ---
  static Color get accent => BeenHereBrandColors.accent;
  static Color get warning => BeenHereBrandColors.warning;
  static Color get onWarning => BeenHereBrandColors.onWarning;

  // --- Eski isimler ---
  static Color get surfaceElevated =>
      _pick(BeenHereDarkColors.surfaceElevated, BeenHereLightColors.surfaceElevated);
  static Color get primaryCompass =>
      _pick(BeenHereDarkColors.primaryCompass, BeenHereLightColors.primaryCompass);
  static Color get secondaryAmber =>
      _pick(BeenHereDarkColors.secondaryAmber, BeenHereLightColors.secondaryAmber);
  static Color get verifiedEmerald =>
      _pick(BeenHereDarkColors.verifiedEmerald, BeenHereLightColors.verifiedEmerald);
  static Color get goldLeague =>
      _pick(BeenHereDarkColors.goldLeague, BeenHereLightColors.goldLeague);
  static Color get textPrimary =>
      _pick(BeenHereDarkColors.textPrimary, BeenHereLightColors.textPrimary);
  static Color get textSecondary =>
      _pick(BeenHereDarkColors.textSecondary, BeenHereLightColors.textSecondary);
  static Color get borderSubtle =>
      _pick(BeenHereDarkColors.borderSubtle, BeenHereLightColors.borderSubtle);
}

class BeenHereTheme {
  BeenHereTheme._();

  /// Uygulama genelinde kullanılan birincil font ailesi.
  static const String fontFamily = 'Poppins';

  /// Koyu tema konfigürasyonu (Özgün Rota koyu paleti).
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: BeenHereDarkColors.background,
      colorScheme: const ColorScheme.dark(
        primary: BeenHereDarkColors.primary,
        onPrimary: BeenHereDarkColors.onPrimary,
        primaryContainer: BeenHereDarkColors.primaryContainer,
        onPrimaryContainer: BeenHereDarkColors.onPrimaryContainer,
        secondary: BeenHereDarkColors.secondary,
        onSecondary: BeenHereDarkColors.onSecondary,
        secondaryContainer: BeenHereDarkColors.secondaryContainer,
        onSecondaryContainer: BeenHereDarkColors.onSecondaryContainer,
        tertiary: BeenHereDarkColors.tertiary,
        onTertiary: BeenHereDarkColors.onTertiary,
        error: BeenHereDarkColors.error,
        onError: BeenHereDarkColors.onError,
        surface: BeenHereDarkColors.surface,
        surfaceDim: BeenHereDarkColors.surfaceDim,
        surfaceBright: BeenHereDarkColors.surfaceBright,
        surfaceContainerLowest: BeenHereDarkColors.surfaceContainerLowest,
        surfaceContainerLow: BeenHereDarkColors.surfaceContainerLow,
        surfaceContainer: BeenHereDarkColors.surfaceContainer,
        surfaceContainerHigh: BeenHereDarkColors.surfaceContainerHigh,
        surfaceContainerHighest: BeenHereDarkColors.surfaceContainerHighest,
        onSurface: BeenHereDarkColors.onSurface,
        onSurfaceVariant: BeenHereDarkColors.onSurfaceVariant,
        outline: BeenHereDarkColors.outline,
        outlineVariant: BeenHereDarkColors.outlineVariant,
        scrim: BeenHereDarkColors.scrim,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: BeenHereDarkColors.background,
        foregroundColor: BeenHereDarkColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: BeenHereDarkColors.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(
            color: BeenHereDarkColors.outlineVariant,
            width: 1,
          ),
        ),
      ),
      dividerColor: BeenHereDarkColors.outlineVariant,
    );
  }

  /// Aydınlık tema konfigürasyonu (Özgün Rota aydınlık paleti).
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: BeenHereLightColors.background,
      colorScheme: const ColorScheme.light(
        primary: BeenHereLightColors.primary,
        onPrimary: BeenHereLightColors.onPrimary,
        primaryContainer: BeenHereLightColors.primaryContainer,
        onPrimaryContainer: BeenHereLightColors.onPrimaryContainer,
        secondary: BeenHereLightColors.secondary,
        onSecondary: BeenHereLightColors.onSecondary,
        secondaryContainer: BeenHereLightColors.secondaryContainer,
        onSecondaryContainer: BeenHereLightColors.onSecondaryContainer,
        tertiary: BeenHereLightColors.tertiary,
        onTertiary: BeenHereLightColors.onTertiary,
        error: BeenHereLightColors.error,
        onError: BeenHereLightColors.onError,
        surface: BeenHereLightColors.surface,
        surfaceDim: BeenHereLightColors.surfaceDim,
        surfaceBright: BeenHereLightColors.surfaceBright,
        surfaceContainerLowest: BeenHereLightColors.surfaceContainerLowest,
        surfaceContainerLow: BeenHereLightColors.surfaceContainerLow,
        surfaceContainer: BeenHereLightColors.surfaceContainer,
        surfaceContainerHigh: BeenHereLightColors.surfaceContainerHigh,
        surfaceContainerHighest: BeenHereLightColors.surfaceContainerHighest,
        onSurface: BeenHereLightColors.onSurface,
        onSurfaceVariant: BeenHereLightColors.onSurfaceVariant,
        outline: BeenHereLightColors.outline,
        outlineVariant: BeenHereLightColors.outlineVariant,
        scrim: BeenHereLightColors.scrim,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: BeenHereLightColors.background,
        foregroundColor: BeenHereLightColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: BeenHereLightColors.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(
            color: BeenHereLightColors.outlineVariant,
            width: 1,
          ),
        ),
      ),
      dividerColor: BeenHereLightColors.outlineVariant,
    );
  }
}
