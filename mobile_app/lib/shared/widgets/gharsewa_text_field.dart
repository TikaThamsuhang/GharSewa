import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Consistent form input supporting Nepalese +977 phone prefix and password toggles.
class GharSewaTextField extends StatefulWidget {
  const GharSewaTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hintText,
    this.keyboardType,
    this.validator,
    this.isPassword = false,
    this.isNepalPhone = false,
    this.prefixIcon,
    this.maxLines = 1,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label;
  final String? hintText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final bool isPassword;
  final bool isNepalPhone;
  final IconData? prefixIcon;
  final int maxLines;
  final bool enabled;

  @override
  State<GharSewaTextField> createState() => _GharSewaTextFieldState();
}

class _GharSewaTextFieldState extends State<GharSewaTextField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    Widget? prefix;
    if (widget.isNepalPhone) {
      prefix = const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Text(
          '+977',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
            fontSize: 15,
          ),
        ),
      );
    } else if (widget.prefixIcon != null) {
      prefix = Icon(widget.prefixIcon, size: 20, color: AppColors.textSecondary);
    }

    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      keyboardType: widget.isNepalPhone ? TextInputType.phone : widget.keyboardType,
      obscureText: widget.isPassword ? _obscure : false,
      maxLines: widget.isPassword ? 1 : widget.maxLines,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hintText,
        prefixIcon: prefix,
        prefixIconConstraints: widget.isNepalPhone ? const BoxConstraints(minWidth: 0, minHeight: 0) : null,
        suffixIcon: widget.isPassword
            ? IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: AppColors.textSecondary,
                ),
              )
            : null,
      ),
    );
  }
}
