import 'package:plumm/theme.dart';
import 'package:flutter/material.dart';

class SongOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  
  const SongOptionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });
  
  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          color: (color ?? AppTheme.primary).withOpacity(0.15),
        ),
        child: Icon(icon, color: color ?? AppTheme.primary, size: 20),
      ),
      title: Text(
        label,
        style: TextStyle(fontSize: 15, color: color ?? Colors.white, fontWeight: FontWeight.w500),
      ),
    );
  }
}