import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/async_state_view.dart';
import '../../../shared/widgets/gharsewa_button.dart';
import '../../../shared/widgets/gharsewa_circle_back_button.dart';
import '../../../shared/widgets/gharsewa_loading_view.dart';
import '../../../shared/widgets/gharsewa_text_field.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/technician_repository.dart';
import '../models/technician_models.dart';

final techOwnProfileProvider = FutureProvider.autoDispose<TechnicianOwnProfileModel>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchOwnProfile();
});

final techVerificationLogsProvider = FutureProvider.autoDispose<List<VerificationLogModel>>((ref) {
  return ref.watch(technicianRepositoryProvider).fetchVerificationLogs();
});

class TechnicianVerificationScreen extends ConsumerStatefulWidget {
  const TechnicianVerificationScreen({super.key});

  @override
  ConsumerState<TechnicianVerificationScreen> createState() => _TechnicianVerificationScreenState();
}

class _TechnicianVerificationScreenState extends ConsumerState<TechnicianVerificationScreen> {
  String _docType = 'CITIZENSHIP';
  final _docNumCtrl = TextEditingController();
  Uint8List? _selectedBytes;
  String? _selectedFileName;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _docNumCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDocument() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (file != null) {
      final bytes = await file.xFile.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedBytes = bytes;
        _selectedFileName = file.name;
        _error = null;
      });
    }
  }

  Future<void> _submit() async {
    if (_selectedBytes == null || _selectedFileName == null) {
      setState(() => _error = 'Please select your Citizenship, NID, or License file first.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(technicianRepositoryProvider).submitVerificationDocument(
            bytes: _selectedBytes!,
            fileName: _selectedFileName!,
            idDocumentType: _docType,
            idDocumentNumber: _docNumCtrl.text.trim(),
          );
      ref.invalidate(techOwnProfileProvider);
      ref.invalidate(techVerificationLogsProvider);
      if (mounted) {
        setState(() {
          _submitting = false;
          _selectedBytes = null;
          _selectedFileName = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Verification document submitted for admin review.')),
        );
      }
    } on ApiException catch (e) {
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(techOwnProfileProvider);
    final logsAsync = ref.watch(techVerificationLogsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: const Center(child: GharSewaCircleBackButton()),
        title: const Text('Identity Verification'),
      ),
      body: profileAsync.when(
        loading: () => const GharSewaLoadingView(),
        error: (err, _) => AsyncStateView(
          icon: Icons.error_outline,
          isError: true,
          title: 'Failed to load verification status',
          message: err.toString(),
          onRetry: () => ref.invalidate(techOwnProfileProvider),
        ),
        data: (profile) {
          final canUpload =
              profile.verificationStatus == 'PENDING_VERIFICATION' ||
              profile.verificationStatus == 'REJECTED';

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              ref.invalidate(techVerificationLogsProvider);
              ref.invalidate(techOwnProfileProvider);
              try {
                await ref.read(techOwnProfileProvider.future);
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Current Status',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontFamily: AppFontFamily.display,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        AppStatusBadge(status: profile.verificationStatus),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      profile.isVerified
                          ? 'You are verified! Customers in Ghorahi can discover your profile and send bookings.'
                          : profile.verificationStatus == 'REJECTED'
                              ? 'Your submission was rejected. Please review the note below and upload a clearer document.'
                              : profile.verificationStatus == 'SUSPENDED'
                                  ? 'Your technician verification is currently suspended.'
                                  : 'Upload your Citizenship Certificate or National ID (NID). Only GHARSEWA admins can view it.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                    ),
                    if (profile.verificationNote.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Admin Note: ${profile.verificationNote}',
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (canUpload) ...[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  profile.verificationStatus == 'REJECTED'
                      ? 'Resubmit Corrected Document'
                      : 'Upload Identity Document',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontFamily: AppFontFamily.display,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.errorSoft,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Text(_error!, style: const TextStyle(color: AppColors.error)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _docType,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Document Type'),
                  items: const [
                    DropdownMenuItem(value: 'CITIZENSHIP', child: Text('Citizenship Certificate')),
                    DropdownMenuItem(value: 'NATIONAL_ID', child: Text('National ID (NID)')),
                    DropdownMenuItem(value: 'DRIVING_LICENSE', child: Text('Driving License')),
                  ],
                  onChanged: (v) => setState(() => _docType = v ?? 'CITIZENSHIP'),
                ),
                const SizedBox(height: AppSpacing.md),
                GharSewaTextField(
                  controller: _docNumCtrl,
                  label: 'Document Number (Optional)',
                  hintText: 'e.g. 52-01-75-00123',
                ),
                const SizedBox(height: AppSpacing.md),
                Material(
                  color: AppColors.surface,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.borderSoft),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.upload_file_rounded, color: AppColors.primary),
                    ),
                    title: Text(
                      _selectedFileName ?? 'Choose JPG, PNG, or PDF (max 5 MB)',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    subtitle: Text(
                      _selectedBytes != null
                          ? '${(_selectedBytes!.lengthInBytes / 1024).toStringAsFixed(1)} KB ready'
                          : 'Tap to browse files',
                    ),
                    onTap: _pickDocument,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                GharSewaButton(
                  label: profile.verificationStatus == 'REJECTED'
                      ? 'Resubmit Document'
                      : 'Submit for Verification',
                  isLoading: _submitting,
                  onPressed: _submit,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              Text(
                'VERIFICATION HISTORY',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.textSubtle,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              logsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (err, _) => Text('Failed to load history: $err'),
                data: (logs) {
                  if (logs.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderSoft),
                      ),
                      child: const Text(
                        'No verification submissions yet.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    );
                  }
                  return Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderSoft),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < logs.length; i++) ...[
                          ListTile(
                            leading: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: AppColors.primary,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              '${logs[i].action} → ${logs[i].toStatus.replaceAll('_', ' ')}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            subtitle: Text(
                              logs[i].reason.isNotEmpty ? logs[i].reason : 'Status updated',
                            ),
                          ),
                          if (i < logs.length - 1)
                            const Divider(
                              height: 1,
                              indent: 64,
                              color: AppColors.borderSoft,
                            ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
            ),
          );
        },
      ),
    );
  }
}
