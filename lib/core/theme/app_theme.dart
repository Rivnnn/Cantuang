import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class AppFonts {
  AppFonts._();
  static String get family => GoogleFonts.plusJakartaSans().fontFamily ?? 'PlusJakartaSans';
}

class AppColors {
  AppColors._();

  // Brand Primary (Slate-Teal)
  static const Color slateTeal = Color(0xFF3A6680);
  static const Color slateTealDark = Color(0xFF264659);
  static const Color slateTealLight = Color(0xFF669BBC);

  // Light Surfaces & Text
  static const Color canvasBg = Color(0xFFF3F5F8);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color inkPrimary = Color(0xFF14181F);
  static const Color inkSecondary = Color(0xFF5F6B7C);
  static const Color inkMuted = Color(0xFF94A0B2);
  static const Color borderSubtle = Color(0xFFE2E8F0);

  // Dark Surfaces & Text
  static const Color darkCanvasBg = Color(0xFF0E1318);
  static const Color darkCardSurface = Color(0xFF171E26);
  static const Color darkElevatedSurface = Color(0xFF212B36);
  static const Color darkInkPrimary = Color(0xFFF1F5F9);
  static const Color darkInkSecondary = Color(0xFF94A3B8);
  static const Color darkBorderSubtle = Color(0xFF283442);

  // Semantic & Accent Tokens
  static const Color insightBlueBg = Color(0xFFEAF4FF);
  static const Color darkInsightBlueBg = Color(0xFF17293D);
  static const Color insightBlueAccent = Color(0xFF2B8CEE);

  static const Color positiveGreen = Color(0xFF1B8A5A);
  static const Color positiveGreenBg = Color(0xFFE2F9EE);
  static const Color darkPositiveGreenBg = Color(0xFF133326);

  static const Color coralCard = Color(0xFFF06292);
  static const Color cyanCard = Color(0xFF38BDF8);
  static const Color redCard = Color(0xFFD9383A);
  static const Color darkNavPill = Color(0xFF12151A);

  static const LinearGradient spectrumGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[
      Color(0xFF38BDF8),
      Color(0xFF60A5FA),
      Color(0xFFFBBF24),
      Color(0xFFFB7185),
      Color(0xFFF06292),
    ],
  );

  static const List<Color> spectrumColors = <Color>[
    Color(0xFF38BDF8),
    Color(0xFF60A5FA),
    Color(0xFFFBBF24),
    Color(0xFFFB7185),
    Color(0xFFF06292),
  ];
}

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final bgColor = isDark ? AppColors.darkCanvasBg : AppColors.canvasBg;
    final surfaceColor =
        isDark ? AppColors.darkCardSurface : AppColors.cardSurface;
    final elevatedColor =
        isDark ? AppColors.darkElevatedSurface : const Color(0xFFE9EEF5);
    final primaryText =
        isDark ? AppColors.darkInkPrimary : AppColors.inkPrimary;
    final secondaryText =
        isDark ? AppColors.darkInkSecondary : AppColors.inkSecondary;
    final borderColor =
        isDark ? AppColors.darkBorderSubtle : AppColors.borderSubtle;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? AppColors.slateTealLight : AppColors.slateTeal,
      onPrimary: isDark ? const Color(0xFF0A1922) : Colors.white,
      primaryContainer:
          isDark ? AppColors.slateTealDark : const Color(0xFFDCEBF4),
      onPrimaryContainer: isDark ? Colors.white : AppColors.slateTealDark,
      secondary: AppColors.insightBlueAccent,
      onSecondary: Colors.white,
      secondaryContainer:
          isDark ? AppColors.darkInsightBlueBg : AppColors.insightBlueBg,
      onSecondaryContainer:
          isDark ? const Color(0xFFBAE6FD) : AppColors.slateTealDark,
      tertiary: isDark ? const Color(0xFF4ADE80) : AppColors.positiveGreen,
      onTertiary: isDark ? const Color(0xFF052E16) : Colors.white,
      tertiaryContainer:
          isDark ? AppColors.darkPositiveGreenBg : AppColors.positiveGreenBg,
      onTertiaryContainer:
          isDark ? const Color(0xFFBBF7D0) : const Color(0xFF115E3C),
      error: isDark ? const Color(0xFFF87171) : AppColors.redCard,
      onError: isDark ? const Color(0xFF450A0A) : Colors.white,
      errorContainer:
          isDark ? const Color(0xFF3E191B) : const Color(0xFFFFEBEE),
      onErrorContainer:
          isDark ? const Color(0xFFFFCDD2) : const Color(0xFFB71C1C),
      surface: surfaceColor,
      onSurface: primaryText,
      surfaceContainerLow:
          isDark ? const Color(0xFF131920) : const Color(0xFFF8FAFC),
      surfaceContainerHighest: elevatedColor,
      onSurfaceVariant: secondaryText,
      outline: borderColor,
      outlineVariant: borderColor,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bgColor,
    );

    final jakartaTextTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
      bodyColor: primaryText,
      displayColor: primaryText,
    );

    return base.copyWith(
      textTheme: jakartaTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor:
            isDark ? AppColors.darkCardSurface : AppColors.slateTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceColor,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? colorScheme.primary : secondaryText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? colorScheme.primary : secondaryText,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surfaceColor,
        indicatorColor: colorScheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: colorScheme.primary),
        unselectedIconTheme: IconThemeData(color: secondaryText),
        selectedLabelTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.primary,
        ),
        unselectedLabelTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: secondaryText,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor:
            isDark ? AppColors.slateTealLight : AppColors.slateTeal,
        foregroundColor: isDark ? const Color(0xFF0A1922) : Colors.white,
        elevation: 4,
        highlightElevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor, width: 0.9),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: secondaryText.withValues(alpha: 0.4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: primaryText,
        ),
        contentTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          color: secondaryText,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 0.9,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.slateTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor:
              isDark ? AppColors.slateTealLight : AppColors.slateTeal,
          side: BorderSide(color: borderColor, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: elevatedColor,
        selectedColor: colorScheme.primaryContainer,
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: primaryText,
        ),
        secondaryLabelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.onPrimaryContainer,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide(color: borderColor, width: 0.6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            isDark ? AppColors.darkElevatedSurface : const Color(0xFFF8FAFC),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        labelStyle:
            GoogleFonts.plusJakartaSans(fontSize: 13, color: secondaryText),
        hintStyle:
            GoogleFonts.plusJakartaSans(fontSize: 13, color: secondaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkNavPill,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          color: Colors.white,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
