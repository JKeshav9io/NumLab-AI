import 'dart:async';

import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Editing resources and presentation shared by scalar and structured inputs.
/// Parsing remains supplied by the existing type-specific field.
class SolverValueField extends StatefulWidget {
  const SolverValueField({
    required this.config,
    required this.value,
    required this.onChanged,
    required this.parse,
    required this.format,
    this.errorText,
    this.enabled = true,
    this.lastInput = false,
    this.multiline = false,
    this.hint,
    this.helper,
    super.key,
  });

  final SolverInputFieldConfig config;
  final dynamic value;
  final ValueChanged<dynamic> onChanged;
  final dynamic Function(String) parse;
  final String Function(dynamic) format;
  final String? errorText;
  final bool enabled;
  final bool lastInput;
  final bool multiline;
  final String? hint;
  final String? helper;

  @override
  State<SolverValueField> createState() => _SolverValueFieldState();
}

class _SolverValueFieldState extends State<SolverValueField> {
  late final TextEditingController _controller;
  late final FocusNode _focus;
  final _pendingEdits = <dynamic>[];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.format(widget.value));
    _focus = FocusNode(debugLabel: widget.config.name)
      ..addListener(_revealInput);
  }

  void _revealInput() {
    if (!_focus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focus.hasFocus) return;
      unawaited(
        Scrollable.ensureVisible(
          context,
          duration: AppMotion.duration(context, AppMotion.selection),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  void _changed(String raw) {
    final value = widget.parse(raw);
    if (value != widget.value) _pendingEdits.add(value);
    widget.onChanged(value);
  }

  @override
  void didUpdateWidget(SolverValueField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    // BLoC echoes carry the parsed value; do not reformat the user's raw edit,
    // move its caret, or drop trailing separators needed to finish a list.
    final pending = _pendingEdits.indexOf(widget.value);
    if (pending >= 0) {
      _pendingEdits.removeRange(0, pending + 1);
      return;
    }
    _pendingEdits.clear();
    final text = widget.format(widget.value);
    if (_controller.text != text) {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_revealInput)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.config.type;
    final numeric =
        type == SolverInputFieldType.number ||
        type == SolverInputFieldType.integer;
    final required = widget.config.validation.isRequired;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppTextField(
        key: Key('field_${widget.config.name}'),
        label: required ? '${widget.config.label} *' : widget.config.label,
        controller: _controller,
        focusNode: _focus,
        enabled: widget.enabled,
        inputStyle: widget.multiline
            ? AppInputStyle.multiline
            : type == SolverInputFieldType.equation
            ? AppInputStyle.equation
            : numeric
            ? AppInputStyle.number
            : AppInputStyle.text,
        keyboardType: widget.multiline
            ? TextInputType.multiline
            : numeric
            ? TextInputType.numberWithOptions(
                signed: true,
                decimal: type == SolverInputFieldType.number,
              )
            : TextInputType.text,
        textInputAction: widget.multiline
            ? TextInputAction.newline
            : widget.lastInput
            ? TextInputAction.done
            : TextInputAction.next,
        hint: widget.config.placeholder ?? widget.hint,
        helperText: [
          if (!required && !widget.config.label.contains('(Optional)'))
            'Optional.',
          if (widget.config.helperText != null) widget.config.helperText!,
          if (widget.helper != null &&
              widget.helper != widget.config.helperText)
            widget.helper!,
        ].join(' '),
        errorText: widget.errorText,
        minLines: widget.multiline ? 3 : null,
        maxLines: widget.multiline ? 6 : null,
        onChanged: _changed,
      ),
    );
  }
}
