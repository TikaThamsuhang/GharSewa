import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import 'auth_controller.dart';

class VerifyPhoneScreen extends ConsumerStatefulWidget {
  const VerifyPhoneScreen({super.key, required this.phoneNumber});

  final String phoneNumber;

  @override
  ConsumerState<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends ConsumerState<VerifyPhoneScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpCtrl = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _otpCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (ref.read(authControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).verifyPhone(
          phoneNumber: widget.phoneNumber,
          otp: _otpCtrl.text.trim(),
        );
    if (ok && mounted) {
      final role = ref.read(authControllerProvider).user?.role ?? 'CUSTOMER';
      context.go(role == 'TECHNICIAN' ? '/technician' : '/customer');
    }
  }

  Future<void> _resend() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .resendOtp(phoneNumber: widget.phoneNumber);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verification code sent (check backend console in dev).'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final code = _otpCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: const GharSewaCircleBackButton(),
        title: const Text('Verification'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Enter 6-digit OTP',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Enter the 6-digit verification code sent to ${widget.phoneNumber}.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    if (authState.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          authState.errorMessage!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Sajilo Sewa 6-box visual OTP slots synced to single accessible numeric input
                    GestureDetector(
                      onTap: () => _focusNode.requestFocus(),
                      child: Row(
                        children: List.generate(6, (idx) {
                          final char = idx < code.length ? code[idx] : '';
                          final isActive = idx == code.length && _focusNode.hasFocus;
                          return Expanded(
                            child: Container(
                              height: 54,
                              margin: EdgeInsets.only(right: idx == 5 ? 0 : 8),
                              decoration: BoxDecoration(
                                color: char.isNotEmpty
                                    ? AppColors.surface
                                    : AppColors.surfaceSoft,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isActive || char.isNotEmpty
                                      ? AppColors.primary
                                      : AppColors.borderSoft,
                                  width: isActive ? 1.8 : 1.2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                char,
                                style: const TextStyle(
                                  fontFamily: AppFontFamily.display,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.hearth,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _otpCtrl,
                      focusNode: _focusNode,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: '6-digit Verification Code',
                        hintText: '123456',
                        counterText: '',
                        prefixIcon: Icon(Icons.sms_outlined),
                      ),
                      validator: (v) {
                        if (!RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())) {
                          return 'Enter the 6-digit numeric code';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    GharSewaButton(
                      label: 'Verify & Continue',
                      isLoading: authState.isLoading,
                      onPressed: _verify,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GharSewaButton(
                      label: 'Resend Code',
                      variant: GharSewaButtonVariant.outlined,
                      isLoading: authState.isLoading,
                      onPressed: _resend,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
