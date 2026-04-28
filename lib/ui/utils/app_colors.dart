import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  
  static const primaryDarkSlate = Color(0xFF1A2B3C);
  static const secondaryActionBlue = Color(0xFFD2E4FB);
  static const backgroundLightGray = Color(0xFFF8F9FA);
  
  static const textPrimary = Color(0xFF041627);
  static const textSecondary = Color(0xFF4F6073);
  
  static const alertWarning = Color(0xFFFDE2E1); // Soft red background for warnings
  static const expenseRed = Color(0xFFD32F2F); // For expense foreground elements
  
  static const successGreenBg = Color(0xFFE8F5E9); // Light green background
  static const successGreen = Color(0xFF2E7D32); // Professional green
  
  static const borderTonal = Color(0xFFE2E8F0); // Solid light gray for border-/15 look

  // Keeping native color mappings so existing widgets don't break
  static const clrWhite = Colors.white;
  static const clrBlack = Colors.black;
  static const clrTransparent = Colors.transparent;
}
