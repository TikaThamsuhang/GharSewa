import 'package:material_ui/material_ui.dart';

import '../../core/constants/api_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../features/customer/models/customer_models.dart';

/// Displays clearly labelled **Before Work** and **After Work** photo evidence
/// sections with optional upload actions (for Technicians while `IN_PROGRESS`)
/// and full-screen interactive zoom/swipe preview across all lifecycle stages,
/// including `COMPLETED` and post-review states.
class CustomerProblemPhotosSection extends StatelessWidget {
  const CustomerProblemPhotosSection({
    super.key,
    required this.photos,
  });

  final List<BookingAttachmentModel> photos;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    return _PhotoCategoryCard(
      title: 'Customer Problem Photos',
      emptyHint: 'No problem photos attached.',
      photos: photos,
      badgeLabel: 'ISSUE',
      badgeColor: AppColors.accent,
      badgeBg: AppColors.accentSoft,
      canUpload: false,
      busy: false,
      uploadLabel: '',
      onUpload: null,
      onTapPhoto: (idx) {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => _FullScreenBookingPhotoViewer(
              photos: photos,
              initialIndex: idx,
            ),
          ),
        );
      },
    );
  }
}

class BookingPhotosSection extends StatelessWidget {
  const BookingPhotosSection({
    super.key,
    required this.beforePhotos,
    required this.afterPhotos,
    this.canUpload = false,
    this.busy = false,
    this.onUploadBefore,
    this.onUploadAfter,
  });

  final List<BookingAttachmentModel> beforePhotos;
  final List<BookingAttachmentModel> afterPhotos;
  final bool canUpload;
  final bool busy;
  final VoidCallback? onUploadBefore;
  final VoidCallback? onUploadAfter;

  void _openViewer(
    BuildContext context, {
    required List<BookingAttachmentModel> allPhotos,
    required int initialIndex,
  }) {
    if (allPhotos.isEmpty) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenBookingPhotoViewer(
          photos: allPhotos,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final combinedPhotos = [...beforePhotos, ...afterPhotos];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PhotoCategoryCard(
          title: 'Before Work Photos',
          emptyHint: canUpload
              ? 'Capture the work area before starting repairs.'
              : 'No before-work photos uploaded for this booking.',
          photos: beforePhotos,
          badgeLabel: 'BEFORE',
          badgeColor: AppColors.primary,
          badgeBg: AppColors.primarySoft,
          canUpload: canUpload,
          busy: busy,
          uploadLabel: 'Add Before Photo',
          onUpload: onUploadBefore,
          onTapPhoto: (idx) => _openViewer(
            context,
            allPhotos: combinedPhotos,
            initialIndex: idx,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _PhotoCategoryCard(
          title: 'After Work Photos',
          emptyHint: canUpload
              ? 'Upload photos showing the completed repair.'
              : 'No after-work photos uploaded yet.',
          photos: afterPhotos,
          badgeLabel: 'AFTER',
          badgeColor: AppColors.success,
          badgeBg: AppColors.successSoft,
          canUpload: canUpload,
          busy: busy,
          uploadLabel: 'Add After Photo',
          onUpload: onUploadAfter,
          onTapPhoto: (idx) => _openViewer(
            context,
            allPhotos: combinedPhotos,
            initialIndex: beforePhotos.length + idx,
          ),
        ),
      ],
    );
  }
}

class _PhotoCategoryCard extends StatelessWidget {
  const _PhotoCategoryCard({
    required this.title,
    required this.emptyHint,
    required this.photos,
    required this.badgeLabel,
    required this.badgeColor,
    required this.badgeBg,
    required this.canUpload,
    required this.busy,
    required this.uploadLabel,
    required this.onUpload,
    required this.onTapPhoto,
  });

  final String title;
  final String emptyHint;
  final List<BookingAttachmentModel> photos;
  final String badgeLabel;
  final Color badgeColor;
  final Color badgeBg;
  final bool canUpload;
  final bool busy;
  final String uploadLabel;
  final VoidCallback? onUpload;
  final ValueChanged<int> onTapPhoto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontFamily: AppFontFamily.display,
                              fontWeight: FontWeight.w700,
                              color: AppColors.hearth,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${photos.length}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (canUpload && onUpload != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: busy ? null : onUpload,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: const BorderSide(color: AppColors.primary),
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 15),
                  label: Text(uploadLabel),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (photos.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderSoft),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.photo_library_outlined,
                    size: 18,
                    color: AppColors.textSubtle,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      emptyHint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final photo = photos[idx];
                  final url = ApiConstants.resolveMediaUrl(photo.fileUrl);
                  return Material(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onTapPhoto(idx),
                      child: SizedBox(
                        width: 100,
                        height: 100,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (url != null)
                              Image.network(
                                url,
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                errorBuilder: (_, _, _) => const Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: AppColors.textSubtle,
                                  ),
                                ),
                                loadingBuilder: (_, child, progress) {
                                  if (progress == null) return child;
                                  return const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  );
                                },
                              )
                            else
                              const Center(
                                child: Icon(
                                  Icons.image_outlined,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                            Positioned(
                              left: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ),
                            const Positioned(
                              right: 6,
                              top: 6,
                              child: Icon(
                                Icons.fullscreen_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _FullScreenBookingPhotoViewer extends StatefulWidget {
  const _FullScreenBookingPhotoViewer({
    required this.photos,
    required this.initialIndex,
  });

  final List<BookingAttachmentModel> photos;
  final int initialIndex;

  @override
  State<_FullScreenBookingPhotoViewer> createState() =>
      _FullScreenBookingPhotoViewerState();
}

class _FullScreenBookingPhotoViewerState
    extends State<_FullScreenBookingPhotoViewer> {
  late final PageController _pageCtrl;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _pageCtrl = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.photos[_currentIndex];
    final isBefore = current.attachmentType == 'BEFORE_PHOTO';
    final isCustomer = current.attachmentType == 'CUSTOMER_PHOTO';
    final labelText = isCustomer
        ? 'PROBLEM PHOTO'
        : (isBefore ? 'BEFORE WORK' : 'AFTER WORK');
    final badgeBgColor = isCustomer
        ? AppColors.accent
        : (isBefore ? AppColors.primary : AppColors.success);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                labelText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${_currentIndex + 1} / ${widget.photos.length}',
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageCtrl,
              itemCount: widget.photos.length,
              onPageChanged: (idx) => setState(() => _currentIndex = idx),
              itemBuilder: (_, idx) {
                final url = ApiConstants.resolveMediaUrl(widget.photos[idx].fileUrl);
                if (url == null) {
                  return const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      size: 56,
                      color: Colors.white54,
                    ),
                  );
                }
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        size: 56,
                        color: Colors.white54,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (current.description.isNotEmpty || current.uploadedByName != null)
            SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                color: Colors.black87,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (current.uploadedByName != null)
                      Text(
                        'Uploaded by ${current.uploadedByName}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (current.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        current.description,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
