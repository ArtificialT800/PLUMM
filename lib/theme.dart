import 'package:flutter/material.dart';

class AppTheme {
  static const primary = Color(0xFF7C4DFF);
  static const secondary = Color(0xFFE91E8C);
  static const background = Color(0xFF0F0A1E);
  static const surface = Color(0xFF1A0533);

  static const double radiusSmall = 8;
  static const double radiusMedium = 12;
  static const double radiusLarge = 16;
  static const double radiusXL = 20;
  static const double radiusFull = 999;

  static const bottomSheetShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(radiusXL)),
  );
}