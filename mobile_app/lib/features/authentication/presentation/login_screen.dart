import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/services/health_service.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String? _serverStatus;

  @override
  void initState() {
    super.initState();
    _checkBackendHealth();
  }

  Future<void> _checkBackendHealth() async {
    try {
      final health = await ref.read(healthServiceProvider).checkHealth();
      if (mounted) {
        setState(() => _serverStatus = 'Connected (${health['database']})');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _serverStatus = 'Server unreachable (offline mode)');
      }
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;
    final phone = _phoneCtrl.text.trim();
    final result = await ref.read(authControllerProvider.notifier).login(
          phoneNumber: phone,
          password: _passwordCtrl.text,
        );
    if (!mounted) return;
    if (result == 'authenticated') {
      final role = ref.read(authControllerProvider).user?.role ?? 'CUSTOMER';
      context.go(role == 'TECHNICIAN' ? '/technician' : '/customer');
    } else if (result == 'needs_verification') {
      context.push('/verify-phone', extra: phone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: GharSewaCircleBackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/customer');
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.sm,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Official Main GHARSEWA Logo
                    Center(
                      child: Image.asset(
                        'assets/images/main_logo.png',
                        height: 54,
                        fit: BoxFit.contain,
                        semanticLabel: 'GHARSEWA Logo',
                        errorBuilder: (_, _, _) => const SizedBox(height: 54),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'Welcome back',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sign in with your Nepalese mobile number to continue.',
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
                    GharSewaTextField(
                      controller: _phoneCtrl,
                      label: 'Mobile Number',
                      hintText: '98XXXXXXXX',
                      isNepalPhone: true,
                      validator: (v) {
                        final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                        if (digits.length < 10) {
                          return 'Enter a valid 10-digit Nepalese mobile number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GharSewaTextField(
                      controller: _passwordCtrl,
                      label: 'Password',
                      isPassword: true,
                      prefixIcon: Icons.lock_outline_rounded,
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Password is required' : null,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    GharSewaButton(
                      label: 'Sign In',
                      isLoading: authState.isLoading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GharSewaButton(
                      label: 'Create New Account',
                      variant: GharSewaButtonVariant.outlined,
                      onPressed: () {
                        ref.read(authControllerProvider.notifier).clearError();
                        context.push('/register');
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: () {
                        ref.read(authControllerProvider.notifier).clearError();
                        context.go('/customer');
                      },
                      child: const Text('Browse services as Guest'),
                    ),
                    if (_serverStatus != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'API: $_serverStatus',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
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
