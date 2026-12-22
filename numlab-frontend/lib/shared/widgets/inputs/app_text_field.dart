import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:numlab_frontend/core/theme/app_typography.dart';

enum AppInputStyle { text, equation, number, multiline }

/// Styling/keyboard hints only. No normalization, parsing or hidden controller.
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.onSaved,
    this.validator,
    this.focusNode,
    this.hint,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffix,
    this.inputStyle = AppInputStyle.text,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.autocorrect = false,
    this.enableSuggestions = false,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.autovalidateMode = AutovalidateMode.disabled,
    this.minLines,
    this.maxLines,
    this.maxLength,
    super.key,
  }) : assert(
         controller == null || initialValue == null,
         'Supply either controller or initialValue, not both.',
       );

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldSetter<String>? onSaved;
  final FormFieldValidator<String>? validator;
  final FocusNode? focusNode;
  final String? hint;
  final String? helperText;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffix;
  final AppInputStyle inputStyle;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final AutovalidateMode autovalidateMode;
  final int? minLines;
  final int? maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final multiline = inputStyle == AppInputStyle.multiline;
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      onSaved: onSaved,
      validator: validator,
      focusNode: focusNode,
      enabled: enabled,
      readOnly: readOnly,
      obscureText: obscureText,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      autofillHints: autofillHints,
      autovalidateMode: autovalidateMode,
      keyboardType:
          keyboardType ??
          switch (inputStyle) {
            AppInputStyle.number => const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            AppInputStyle.multiline => TextInputType.multiline,
            _ => TextInputType.text,
          },
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      minLines: obscureText ? 1 : minLines ?? (multiline ? 3 : 1),
      maxLines: obscureText ? 1 : maxLines ?? (multiline ? 5 : 1),
      maxLength: maxLength,
      style: inputStyle == AppInputStyle.equation || multiline
          ? AppTypography.inputMono.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            )
          : Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helperText,
        errorText: errorText,
        alignLabelWithHint: multiline,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
        suffixIcon: suffix,
      ),
    );
  }
}
