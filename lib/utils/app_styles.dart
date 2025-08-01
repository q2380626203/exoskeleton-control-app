import 'package:flutter/material.dart';

class AppStyles {
  static const Color primaryColor = Color(0xFF4F46E5);
  static const Color primaryColorDark = Color(0xFF4338CA);
  static const Color successColor = Color(0xFF22C55E);
  static const Color successColorDark = Color(0xFF16A34A);
  static const Color dangerColor = Color(0xFFDC2626);
  static const Color dangerColorDark = Color(0xFFB91C1C);
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);
  static const Color backgroundColor = Color(0xFFF1F5F9);
  static const Color cardColor = Colors.white;
  static const Color grayBg = Color(0xFFE5E7EB);
  
  // 活动状态背景色
  static const Color activityUnknownBg = Color(0xFFE5E7EB);
  static const Color activityUnknownText = Color(0xFF374151);
  static const Color activityStandstillBg = Color(0xFFE5E7EB);
  static const Color activityStandstillText = Color(0xFF374151);
  static const Color activityWalkingBg = Color(0xFFE0E7FF);
  static const Color activityWalkingText = Color(0xFF3730A3);
  static const Color activityClimbingBg = Color(0xFFFEFCE8);
  static const Color activityClimbingText = Color(0xFFA16207);
  static const Color activityClimbingSteepBg = Color(0xFFFFEDD5);
  static const Color activityClimbingSteepText = Color(0xFF9A3412);
  static const Color disabledBg = Color(0xFFFEE2E2);
  static const Color disabledText = Color(0xFF991B1B);
  
  static ThemeData get theme => ThemeData(
    primaryColor: primaryColor,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      primary: primaryColor,
      secondary: primaryColor,
      background: backgroundColor,
      surface: cardColor,
    ),
    scaffoldBackgroundColor: backgroundColor,
    // 使用卡片颜色和形状属性直接设置，避免使用cardTheme
    cardColor: cardColor,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: primaryColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
    ),
    textTheme: TextTheme(
      headlineLarge: TextStyle(
        color: textPrimary,
        fontSize: 24,
        fontWeight: FontWeight.bold,
      ),
      headlineMedium: TextStyle(
        color: textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
      headlineSmall: TextStyle(
        color: textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      bodyLarge: TextStyle(
        color: textSecondary,
        fontSize: 16,
      ),
      bodyMedium: TextStyle(
        color: textSecondary,
        fontSize: 14,
      ),
      bodySmall: TextStyle(
        color: textMuted,
        fontSize: 12,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: grayBg,
      thickness: 1,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: primaryColor,
      inactiveTrackColor: grayBg,
      thumbColor: primaryColor,
      overlayColor: primaryColor.withOpacity(0.2),
      trackHeight: 4,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: MaterialStateProperty.resolveWith<Color>((Set<MaterialState> states) {
        if (states.contains(MaterialState.disabled)) {
          return Colors.grey.shade400;
        }
        if (states.contains(MaterialState.selected)) {
          return primaryColor;
        }
        return Colors.grey;
      }),
      trackColor: MaterialStateProperty.resolveWith<Color>((Set<MaterialState> states) {
        if (states.contains(MaterialState.selected)) {
          return primaryColor.withOpacity(0.5);
        }
        return Colors.grey.shade300;
      }),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: MaterialStateProperty.resolveWith<Color>((Set<MaterialState> states) {
        if (states.contains(MaterialState.disabled)) {
          return Colors.grey.shade400;
        }
        if (states.contains(MaterialState.selected)) {
          return primaryColor;
        }
        return Colors.transparent;
      }),
      checkColor: MaterialStateProperty.all(Colors.white),
      side: BorderSide(color: primaryColor),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
  
  static Color getActivityBgColor(String activity) {
    switch (activity) {
      case "静止":
        return activityStandstillBg;
      case "平地行走":
        return activityWalkingBg;
      case "爬楼":
        return activityClimbingBg;
      case "大幅度爬楼":
        return activityClimbingSteepBg;
      default:
        return activityUnknownBg;
    }
  }
  
  static Color getActivityTextColor(String activity) {
    switch (activity) {
      case "静止":
        return activityStandstillText;
      case "平地行走":
        return activityWalkingText;
      case "爬楼":
        return activityClimbingText;
      case "大幅度爬楼":
        return activityClimbingSteepText;
      default:
        return activityUnknownText;
    }
  }
} 