import 'package:plumm/theme.dart';
import 'package:flutter/material.dart';

void plummSnackBar(
  BuildContext context,
  String message, {
    Color? color,
    SnackBarAction? action,
    TextStyle? textStyle,
  }) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message, style: textStyle),
        backgroundColor: color ?? AppTheme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)),
        action: action,
      ));
  }