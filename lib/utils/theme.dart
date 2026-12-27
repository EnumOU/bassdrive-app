import 'package:flutter/material.dart';

import '../ui/theme/app_theme_tokens.dart';
import '../ui/theme/component_theme_extensions.dart';
import '../ui/theme/interaction.dart';

class AppTheme {
  static ThemeData get darkTheme => forStyle(AppStyle.jacket);

  static ThemeData forStyle(AppStyle style) {
    final colorScheme = ColorScheme.dark(
      primary: style.signal,
      onPrimary: style.onSignal,
      primaryContainer: style.surfaceRaised,
      onPrimaryContainer: style.signal,
      secondary: style.signal,
      onSecondary: style.onSignal,
      secondaryContainer: style.surfaceOverlay,
      onSecondaryContainer: style.textPrimary,
      tertiary: style.onAir,
      onTertiary: style.isShortwave ? style.textPrimary : style.onSignal,
      tertiaryContainer: style.onAirSurface,
      onTertiaryContainer: style.onAir,
      surface: style.surface,
      onSurface: style.textPrimary,
      onSurfaceVariant: style.textSecondary,
      surfaceContainerLowest: style.backgroundDeep,
      surfaceContainerLow: style.background,
      surfaceContainer: style.surface,
      surfaceContainerHigh: style.surfaceRaised,
      surfaceContainerHighest: style.surfaceOverlay,
      outline: style.outlineStrong,
      outlineVariant: style.outline,
      error: style.error,
      onError: style.onSignal,
    );
    final textTheme = style.textTheme(colorScheme);
    final squareish = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.md),
    );

    const menuPadding = EdgeInsets.all(5);
    final menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadii.control + 5)),
      side: BorderSide(color: style.outlineStrong),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: style.background,
      canvasColor: style.surfaceRaised,
      primaryColor: style.signal,
      colorScheme: colorScheme,
      textTheme: textTheme,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      focusColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: style.hover,
      appBarTheme: AppBarTheme(
        backgroundColor: style.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: style.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: AppSpacing.md,
        titleTextStyle: textTheme.displaySmall,
      ),
      cardTheme: CardThemeData(
        color: style.surface,
        elevation: AppElevation.card,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: style.outline),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
          style: InteractionLayer.buttonStyle(const CircleBorder())),
      switchTheme:
          const SwitchThemeData(overlayColor: InteractionLayer.transparent),
      listTileTheme: ListTileThemeData(
        shape: InteractionLayer.row,
        iconColor: style.textSecondary,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
        selectedColor: style.signal,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: style.textPrimary,
        unselectedLabelColor: style.textMuted,
        labelStyle: textTheme.headlineSmall,
        unselectedLabelStyle: textTheme.headlineSmall,
        indicatorColor: style.signal,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(AppRadii.xs),
          borderSide: BorderSide(color: style.signal, width: 3),
        ),
        dividerColor: style.outline,
        labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        splashBorderRadius: BorderRadius.circular(AppRadii.control),
        overlayColor: InteractionLayer.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        hoverColor: style.hover,
        filled: true,
        fillColor: style.surface,
        hintStyle: textTheme.bodyMedium?.copyWith(color: style.textMuted),
        prefixIconColor: style.textMuted,
        suffixIconColor: style.textMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: style.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: style.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: style.signal, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: style.surface,
        selectedColor: style.signalSurface,
        deleteIconColor: style.textSecondary,
        side: BorderSide(color: style.outline),
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: style.backgroundDeep,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 74,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? style.signal : style.textMuted,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? style.textPrimary : style.textMuted,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: style.outline,
        thickness: 1,
        space: 1,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: style.signal,
        inactiveTrackColor: style.outline,
        thumbColor: style.signal,
        overlayColor: Colors.transparent,
        trackHeight: style.isShortwave ? 4 : 3,
        thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: style.isShortwave ? 7 : 6),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: style.signal,
        linearTrackColor: style.outline,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: InteractionLayer.buttonStyle(squareish, onSignal: true)
            .merge(ElevatedButton.styleFrom(
          foregroundColor: style.onSignal,
          backgroundColor: style.signal,
          elevation: 0,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          textStyle: textTheme.labelLarge,
        )),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: InteractionLayer.buttonStyle(squareish, onSignal: true)
            .merge(FilledButton.styleFrom(
          foregroundColor: style.onSignal,
          backgroundColor: style.signal,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          textStyle: textTheme.labelLarge,
        )),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: InteractionLayer.buttonStyle(squareish)
            .merge(OutlinedButton.styleFrom(
          foregroundColor: style.textPrimary,
          backgroundColor: style.surface,
          side: BorderSide(color: style.outlineStrong),
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          textStyle: textTheme.labelLarge,
        )),
      ),
      textButtonTheme: TextButtonThemeData(
        style:
            InteractionLayer.buttonStyle(squareish).merge(TextButton.styleFrom(
          foregroundColor: style.signal,
          textStyle: textTheme.labelLarge,
        )),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: style.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: style.outlineStrong),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        modalBackgroundColor: style.surface,
        backgroundColor: style.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: style.surfaceOverlay,
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: style.textPrimary),
        actionTextColor: style.signal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: style.outlineStrong),
        ),
      ),
      menuTheme: MenuThemeData(
          style: MenuStyle(
        padding: WidgetStatePropertyAll(menuPadding),
        shape: WidgetStatePropertyAll(menuShape),
        backgroundColor: WidgetStatePropertyAll(style.surfaceRaised),
        surfaceTintColor: InteractionLayer.transparent,
      )),
      popupMenuTheme: PopupMenuThemeData(
        menuPadding: menuPadding,
        color: style.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyLarge,
        shape: menuShape,
      ),
      iconTheme: IconThemeData(color: style.textSecondary),
      extensions: <ThemeExtension<dynamic>>[
        style,
        TransportControlTheme.standard(style),
        NavigationChromeTheme.standard(style),
      ],
    );
  }
}
