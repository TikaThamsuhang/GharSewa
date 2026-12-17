import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import 'gharsewa_button.dart';

/// Prompts a guest user to sign in or register before accessing booking/profile actions.
Future<void> showGuestAuthSheet(
  BuildContext context, {
  required String actionTitle,
  String? subtitle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.hearth,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      actionTitle,
                      style: Theme.of(sheetCtx).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle ??
                    'Sign in with your phone number to request verified technicians, save Ghorahi addresses, and track price estimates.',
                style: Theme.of(sheetCtx).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              GharSewaButton(
                label: 'Sign In',
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/login');
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              GharSewaButton(
                label: 'Create New Account',
                variant: GharSewaButtonVariant.outlined,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/register');
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
