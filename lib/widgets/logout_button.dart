import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';

/// Tombol dan helper logout yang ditampilkan khusus di platform Web & Desktop (Windows/macOS/Linux).
class LogoutButton extends StatelessWidget {
  final bool onDarkBackground;
  final bool compact;

  const LogoutButton({
    super.key,
    this.onDarkBackground = false,
    this.compact = false,
  });

  /// Bernilai true jika berjalan di Web atau Desktop (termasuk Windows).
  static bool get isWebOrDesktop =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  /// Menampilkan dialog konfirmasi lalu melakukan sign out dan mengarahkan ke halaman login.
  static Future<void> confirmAndLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Keluar dari Akun',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600),
        ),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari aplikasi?',
          style: TextStyle(fontFamily: 'Poppins', fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    SupabaseService.isPasswordRecoveryFlow = false;
    SupabaseService.isHandlingRecoveryOtp = false;
    NotificationService.dispose();
    try {
      await SupabaseService.signOut();
    } catch (_) {}

    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isWebOrDesktop) return const SizedBox.shrink();

    final foregroundColor = onDarkBackground ? Colors.white : AppColors.error;
    final backgroundColor = onDarkBackground
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.error.withValues(alpha: 0.08);
    final borderColor = onDarkBackground
        ? Colors.white.withValues(alpha: 0.3)
        : AppColors.error.withValues(alpha: 0.25);

    if (compact) {
      return IconButton(
        onPressed: () => confirmAndLogout(context),
        tooltip: 'Keluar',
        icon: Icon(Icons.logout_rounded, color: foregroundColor),
        style: IconButton.styleFrom(backgroundColor: backgroundColor),
      );
    }

    return OutlinedButton.icon(
      onPressed: () => confirmAndLogout(context),
      icon: Icon(Icons.logout_rounded, size: 18, color: foregroundColor),
      label: Text(
        'Keluar',
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: foregroundColor,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: backgroundColor,
        side: BorderSide(color: borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
