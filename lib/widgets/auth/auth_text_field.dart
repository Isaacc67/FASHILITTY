import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class AuthTextField extends StatelessWidget {
  const AuthTextField({
    required this.label,
    required this.controller,
    super.key,
    this.hintText,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
    this.uppercase = false,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final Widget? suffixIcon;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textCapitalization: uppercase
              ? TextCapitalization.characters
              : textCapitalization,
          inputFormatters: uppercase ? [_uppercaseFormatter] : null,
          obscureText: obscureText,
          validator: validator,
          onFieldSubmitted: onFieldSubmitted,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hintText,
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}

final _uppercaseFormatter = TextInputFormatter.withFunction((_, value) {
  if (!value.composing.isCollapsed) return value;
  final name = value.text.toUpperCase();
  if (name == value.text) return value;
  final selection = value.selection;
  return value.copyWith(
    text: name,
    selection: selection.isValid
        ? selection.copyWith(
            baseOffset: value.text
                .substring(0, selection.baseOffset)
                .toUpperCase()
                .length,
            extentOffset: value.text
                .substring(0, selection.extentOffset)
                .toUpperCase()
                .length,
          )
        : selection,
  );
});
