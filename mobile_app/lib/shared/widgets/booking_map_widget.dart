import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Default service-area map coordinates centered in Ghorahi, Dang, Nepal.
const LatLng kGhorahiCenter = LatLng(28.0422, 82.4872);

/// Interactive or read-only OpenStreetMap service location selector/viewer
/// backed by `flutter_map` (zero live GPS tracking; displays the customer's
/// chosen service pin).
class BookingMapWidget extends StatefulWidget {
  const BookingMapWidget({
    super.key,
    required this.latitude,
    required this.longitude,
    this.interactive = false,
    this.height = 190,
    this.onLocationSelected,
  });

  final double latitude;
  final double longitude;
  final bool interactive;
  final double height;
  final void Function(double lat, double lng)? onLocationSelected;

  @override
  State<BookingMapWidget> createState() => _BookingMapWidgetState();
}

class _BookingMapWidgetState extends State<BookingMapWidget> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    final point = LatLng(widget.latitude, widget.longitude);

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSoft),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: point,
              initialZoom: 15.0,
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? InteractiveFlag.all
                    : InteractiveFlag.none,
              ),
              onTap: widget.interactive
                  ? (_, latLng) {
                      widget.onLocationSelected?.call(
                        double.parse(latLng.latitude.toStringAsFixed(6)),
                        double.parse(latLng.longitude.toStringAsFixed(6)),
                      );
                    }
                  : null,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'np.com.gharsewa.app',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point,
                    width: 44,
                    height: 44,
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.accent,
                      size: 38,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderSoft),
              ),
              child: Text(
                widget.interactive
                    ? 'Tap map to move pin (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})'
                    : 'Approximate service pin (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.hearth,
                ),
              ),
            ),
          ),
          if (widget.interactive)
            Positioned(
              right: 10,
              top: 10,
              child: Material(
                color: Colors.white.withValues(alpha: 0.94),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: AppColors.borderSoft),
                ),
                child: IconButton(
                  tooltip: 'Reset pin to Ghorahi',
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: const EdgeInsets.all(6),
                  icon: const Icon(
                    Icons.my_location_rounded,
                    size: 18,
                    color: AppColors.hearth,
                  ),
                  onPressed: () {
                    _mapController.move(kGhorahiCenter, 15.0);
                    widget.onLocationSelected?.call(
                      kGhorahiCenter.latitude,
                      kGhorahiCenter.longitude,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
