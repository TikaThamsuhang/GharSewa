import 'dart:async';
import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../features/authentication/presentation/auth_controller.dart';
import '../../features/customer/models/customer_models.dart';
import '../../features/customer/notifications/notifications_screen.dart';

/// Formats an ISO notification timestamp into a concise relative or clock label.
String formatNotificationRelativeTime(String isoString) {
  final dt = DateTime.tryParse(isoString)?.toLocal();
  if (dt == null) return 'Just now';
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${dt.day}/${dt.month}/${dt.year}';
}

/// Shared notification bell widget that:
/// 1. Displays live unread count indicator badge from backend notifications.
/// 2. Watches/polls gently for newly arrived unread notifications while active.
/// 3. Displays a clean non-marking temporary detail tag directly beneath the bell
///    for ~4.5 seconds when a new notification arrives (queued sequentially).
class NotificationBellWithPopup extends ConsumerStatefulWidget {
  const NotificationBellWithPopup({
    super.key,
    required this.isGuest,
    required this.isTechnician,
    required this.onTap,
    this.boxedSurface = false,
  });

  final bool isGuest;
  final bool isTechnician;
  final VoidCallback onTap;
  final bool boxedSurface;

  @override
  ConsumerState<NotificationBellWithPopup> createState() =>
      _NotificationBellWithPopupState();
}

class _NotificationBellWithPopupState
    extends ConsumerState<NotificationBellWithPopup> {
  final LayerLink _layerLink = LayerLink();
  final Queue<NotificationModel> _pendingQueue = Queue<NotificationModel>();
  final Set<String> _knownIds = <String>{};

  bool _baselineCaptured = false;
  OverlayEntry? _popupEntry;
  Timer? _dismissTimer;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startPollingIfNeeded();
  }

  @override
  void didUpdateWidget(covariant NotificationBellWithPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isGuest != widget.isGuest) {
      _knownIds.clear();
      _baselineCaptured = false;
      _pendingQueue.clear();
      _removePopup();
      _startPollingIfNeeded();
    }
  }

  void _startPollingIfNeeded() {
    _pollTimer?.cancel();
    if (widget.isGuest) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!mounted || widget.isGuest) return;
      ref.invalidate(notificationsListProvider);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _dismissTimer?.cancel();
    _removePopup();
    super.dispose();
  }

  void _removePopup() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _popupEntry?.remove();
    _popupEntry = null;
  }

  void _handleNotificationSnapshot(List<NotificationModel> list) {
    if (widget.isGuest) return;

    if (!_baselineCaptured) {
      _baselineCaptured = true;
      for (final n in list) {
        _knownIds.add(n.id);
        // Surface very fresh (<30s old) unread alerts arriving right on entry.
        if (!n.isRead) {
          final created = DateTime.tryParse(n.createdAt)?.toUtc();
          if (created != null &&
              DateTime.now().toUtc().difference(created).inSeconds <= 30) {
            _pendingQueue.add(n);
          }
        }
      }
    } else {
      for (final n in list) {
        if (!_knownIds.contains(n.id)) {
          _knownIds.add(n.id);
          if (!n.isRead) {
            _pendingQueue.add(n);
          }
        }
      }
    }

    if (_popupEntry == null && _pendingQueue.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showNextPopup();
      });
    }
  }

  void _showNextPopup() {
    if (!mounted || _popupEntry != null || _pendingQueue.isEmpty) return;
    final next = _pendingQueue.removeFirst();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    _popupEntry = OverlayEntry(
      builder: (overlayCtx) => Stack(
        children: [
          CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomRight,
                followerAnchor: Alignment.topRight,
                offset: const Offset(0, 8),
                child: Material(
                  color: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 288, minWidth: 220),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        _removePopup();
                        _openNotificationDestination(next);
                        _showNextPopup();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.hearth.withValues(alpha: 0.16),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: AppColors.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    next.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.hearth,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () {
                                    _removePopup();
                                    _showNextPopup();
                                  },
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: AppColors.textSubtle,
                                  ),
                                ),
                              ],
                            ),
                            if (next.body.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                next.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  formatNotificationRelativeTime(next.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSubtle,
                                  ),
                                ),
                                const Text(
                                  'Tap to view',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
      ),
    );

    overlay.insert(_popupEntry!);
    _dismissTimer = Timer(const Duration(milliseconds: 4500), () {
      _removePopup();
      if (mounted && _pendingQueue.isNotEmpty) {
        _showNextPopup();
      }
    });
  }

  void _openNotificationDestination(NotificationModel notification) {
    if (!mounted) return;
    if (notification.referenceType == 'BOOKING' &&
        notification.referenceId != null &&
        notification.referenceId!.isNotEmpty) {
      final isTech = widget.isTechnician ||
          ref.read(authControllerProvider).user?.role == 'TECHNICIAN';
      context.push(
        isTech
            ? '/technician/bookings/${notification.referenceId}'
            : '/customer/bookings/${notification.referenceId}',
      );
      return;
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = widget.isGuest
        ? 0
        : (ref
                .watch(notificationsListProvider)
                .value
                ?.where((n) => !n.isRead)
                .length ??
            0);

    if (!widget.isGuest) {
      ref.listen<AsyncValue<List<NotificationModel>>>(
        notificationsListProvider,
        (_, next) {
          final items = next.value;
          if (items != null) {
            _handleNotificationSnapshot(items);
          }
        },
      );
    }

    final bellStack = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Icon(
          unreadCount > 0
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          color: widget.boxedSurface ? AppColors.accent : AppColors.hearth,
          size: 23,
        ),
        if (unreadCount > 0)
          Positioned(
            right: widget.boxedSurface ? 5 : -4,
            top: widget.boxedSurface ? 5 : -4,
            child: Container(
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.surface,
                  width: 1.5,
                ),
              ),
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
          ),
      ],
    );

    return CompositedTransformTarget(
      link: _layerLink,
      child: widget.boxedSurface
          ? Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: widget.onTap,
                child: SizedBox(width: 42, height: 42, child: bellStack),
              ),
            )
          : IconButton(
              tooltip: 'Notifications',
              onPressed: widget.onTap,
              icon: bellStack,
            ),
    );
  }
}
