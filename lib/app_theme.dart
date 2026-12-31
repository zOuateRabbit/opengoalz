import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:opengoalz/constants.dart';

/// The look of the app: what is here does not need to be repeated in the pages
ThemeData getTheme(bool isDark) {
  final colors = ColorScheme.fromSeed(
    seedColor: Colors.green,
    brightness: isDark ? Brightness.dark : Brightness.light,
    primary: isDark ? Colors.green : Colors.green.shade800,
  );
  final base = ThemeData(colorScheme: colors);
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );

  return base.copyWith(
    textTheme: _textTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surfaceContainer,
      iconTheme: IconThemeData(color: colors.primary),
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontSize: fontSizeLarge,
        color: colors.onSurface,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: colors.primary,
      unselectedLabelColor: colors.onSurfaceVariant,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: colors.outlineVariant,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 12,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: colors.surfaceContainerLow,
    ),
    dialogTheme: DialogThemeData(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: rounded,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontSize: fontSizeLarge,
        color: colors.onSurface,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: rounded,
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 500),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant),
  );
}

/// The sizes of the base theme, smaller on the small screens and never bigger
TextTheme _textTheme(TextTheme base) {
  TextStyle? fit(TextStyle? style) {
    final size = style?.fontSize;
    return size == null ? style : style!.copyWith(fontSize: min(size.sp, size));
  }

  return base.copyWith(
    displayLarge: fit(base.displayLarge),
    displayMedium: fit(base.displayMedium),
    displaySmall: fit(base.displaySmall),
    headlineLarge: fit(base.headlineLarge),
    headlineMedium: fit(base.headlineMedium),
    headlineSmall: fit(base.headlineSmall),
    titleLarge: fit(base.titleLarge),
    titleMedium: fit(base.titleMedium),
    titleSmall: fit(base.titleSmall),
    bodyLarge: fit(base.bodyLarge),
    bodyMedium: fit(base.bodyMedium),
    bodySmall: fit(base.bodySmall),
    labelLarge: fit(base.labelLarge),
    labelMedium: fit(base.labelMedium),
    labelSmall: fit(base.labelSmall),
  );
}
