import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../features/authentication/presentation/auth_controller.dart';
import 'profile_photo_editor_screen.dart';

/// Shared workflow for picking, circularly cropping, previewing, and uploading
/// a profile photo for both Customer and Technician accounts.
Future<bool> pickCropAndUploadProfilePhoto({
  required BuildContext context,
  required WidgetRef ref,
}) async {
  try {
    final result = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (result == null || !context.mounted) return false;

    final rawBytes = await result.xFile.readAsBytes();
    if (!context.mounted) return false;

    if (rawBytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected image file appears empty.'),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }

    // Open circular cropper & preview screen
    final croppedBytes = await Navigator.of(context).push<Uint8List?>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ProfilePhotoEditorScreen(imageBytes: rawBytes),
      ),
    );

    if (croppedBytes == null || !context.mounted) {
      return false;
    }

    await ref.read(authControllerProvider.notifier).updateProfilePhoto(
          bytes: croppedBytes,
          fileName: 'profile_photo.png',
        );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated!')),
      );
    }
    return true;
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update profile photo: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
    return false;
  }
}
