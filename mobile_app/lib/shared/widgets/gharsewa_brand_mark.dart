import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Vector brand mark and compact lockup matching the GHARSEWA Logo Showcase:
/// Hearth Teal architectural G + Roof Amber pitched roof and 4-pane window.
class GharSewaBrandMark extends StatelessWidget {
  const GharSewaBrandMark({
    super.key,
    this.size = 30,
    this.showWordmark = true,
    this.inverted = false,
    this.subtitle,
  });

  final double size;
  final bool showWordmark;
  final bool inverted;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _GharSewaMarkPainter(inverted: inverted),
          ),
          if (showWordmark) ...[
            const SizedBox(width: 9),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Ghar',
                      style: TextStyle(
                        fontFamily: AppFontFamily.brand,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        height: 1.0,
                        color: inverted ? Colors.white : AppColors.hearth,
                      ),
                    ),
                    IntrinsicWidth(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Sewa',
                            style: TextStyle(
                              fontFamily: AppFontFamily.brand,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              height: 1.0,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Container(
                            height: 2,
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                      color: inverted ? Colors.white70 : AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GharSewaMarkPainter extends CustomPainter {
  const _GharSewaMarkPainter({this.inverted = false});

  final bool inverted;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 64.0;
    final sy = size.height / 64.0;
    canvas.save();
    canvas.scale(sx, sy);

    final amberPaint = Paint()
      ..color = AppColors.accent
      ..style = PaintingStyle.fill;

    final hearthPaint = Paint()
      ..color = inverted ? Colors.white : AppColors.hearth
      ..style = PaintingStyle.fill;

    // Pitched roof
    final roof = Path()
      ..moveTo(10, 26)
      ..lineTo(32, 10)
      ..lineTo(54, 26)
      ..lineTo(54, 33)
      ..lineTo(32, 17)
      ..lineTo(10, 33)
      ..close();
    canvas.drawPath(roof, amberPaint);

    // 4-pane window
    const r = Radius.circular(0.7);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(26, 23, 5, 5), r), amberPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(33, 23, 5, 5), r), amberPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(26, 30, 5, 5), r), amberPaint);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(33, 30, 5, 5), r), amberPaint);

    // Geometric G foundation
    final gPath = Path()
      ..moveTo(11, 36.5)
      ..lineTo(11, 41)
      ..cubicTo(11, 50.9, 19.8, 57, 32, 57)
      ..cubicTo(43.5, 57, 52, 50.4, 52, 40.5)
      ..lineTo(52, 37.5)
      ..lineTo(32.5, 37.5)
      ..lineTo(32.5, 43.5)
      ..lineTo(45.2, 43.5)
      ..cubicTo(44, 48.2, 38.9, 51, 32, 51)
      ..cubicTo(23.5, 51, 17.5, 46.7, 17.5, 39.8)
      ..lineTo(17.5, 32.5)
      ..close();
    canvas.drawPath(gPath, hearthPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
