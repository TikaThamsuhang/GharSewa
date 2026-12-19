import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/customer/models/customer_models.dart';
import '../../shared/widgets/gharsewa_button.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Launches WhatsApp or the device dialer to contact GHARSEWA Support.
class SupportContactLauncher {
  SupportContactLauncher._();

  static String _normalizeWhatsAppDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('977')) return digits;
    if (digits.length == 10) return '977$digits';
    return '977${digits.replaceFirst(RegExp(r'^0+'), '')}';
  }

  static String _normalizeTel(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.length == 10) return '+977$cleaned';
    if (cleaned.startsWith('977')) return '+$cleaned';
    return cleaned;
  }

  static Future<bool> openWhatsApp({
    required String whatsappNumber,
    required String message,
  }) async {
    final digits = _normalizeWhatsAppDigits(whatsappNumber);
    if (digits.isEmpty) return false;
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> callPhone({required String phoneNumber}) async {
    final cleaned = _normalizeTel(phoneNumber);
    if (cleaned.isEmpty) return false;
    final uri = Uri.parse('tel:$cleaned');
    return launchUrl(uri);
  }

  /// Presents the two Managed options when a customer chooses a service:
  /// Option A: Chat on WhatsApp / Call Support (no form required)
  /// Option B: Fill Booking Form
  static Future<void> showManagedServiceChoiceSheet(
    BuildContext context, {
    required ServiceItemModel service,
    required String supportPhone,
    required String supportWhatsapp,
    required VoidCallback onFillBookingForm,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                service.categoryName.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: AppColors.textSubtle,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                service.name,
                style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                      color: AppColors.hearth,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              if (service.description.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  service.description,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: const Text(
                  'Choose how you would like to proceed. You can message or call GHARSEWA Support directly without filling any form, or submit a request form below.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    openWhatsApp(
                      whatsappNumber: supportWhatsapp,
                      message:
                          'Namaste GHARSEWA Support, I would like to enquire about ${service.name}.',
                    );
                  },
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('Option A: Enquire on WhatsApp'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    callPhone(phoneNumber: supportPhone);
                  },
                  icon: const Icon(Icons.call_outlined),
                  label: Text('Call Support ($supportPhone)'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GharSewaButton(
                label: 'Option B: Fill Booking Form',
                icon: Icons.edit_note_rounded,
                onPressed: () {
                  Navigator.pop(ctx);
                  onFillBookingForm();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
