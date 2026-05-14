import 'package:plumm/theme.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});
  
  static const List<String> _specialThanks = ['El', 'Rose', 'Keira', 'Kitten Whiskers', 'Sophia'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Credits', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // App identity
          Center(
            child: Column(
              children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                    child: Image.asset('assets/icon/icon_setting.png')
                ),
                const SizedBox(height: 16),
                const Text('PLUMM', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 4)),
                const SizedBox(height: 4),
                Text('A music player built with love', style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.4))),
              ],
            ),
          ),

          const SizedBox(height: 40),
          _creditCard(
            label: 'PROGRAMMED & DESIGNED BY',
            name: 'Arti',
            icon: Icons.code_rounded,
            socials: [
                _socialChip(context, Icons.open_in_new_rounded, 'Instagram', 'https://instagram.com/ArtificialT800'),
                _socialChip(context, Icons.open_in_new_rounded, 'GitHub', 'https://github.com/ArtificialT800'),
            ],
          ),

          const SizedBox(height: 12),
          _specialThanksCard(),
        ],
      ),
    );
  }

  Widget _creditCard({
    required String label,
    required String name,
    required IconData icon,
    required List<Widget> socials,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 18),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.4), letterSpacing: 1.5)),
                  const SizedBox(height: 2),
                  Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                ],
              ),
            ],
          ),
          if (socials.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, children: socials),
          ],
        ],
      ),
    );
  }

  Widget _socialChip(BuildContext context, IconData icon, String label, String url) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white54),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  Widget _copyChip(BuildContext context, IconData icon, String label, String value) {
    return GestureDetector(
      onTap: () {
        Clipboard.setData(ClipboardData(text: value));
        plummSnackBar(context, '$label: $value', color: AppTheme.surface);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white54),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  Widget _specialThanksCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Icon(Icons.favorite_rounded, color: AppTheme.primary, size: 18),
              ),
              const SizedBox(width: 12),
              Text('SPECIAL THANKS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.4), letterSpacing: 1.5)),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _specialThanks.map((name) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                border: Border.all(color: AppTheme.primary.withOpacity(0.25), width: 1),
              ),
              child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
            )).toList(),
          ),
        ],
      ),
    );
  }

}