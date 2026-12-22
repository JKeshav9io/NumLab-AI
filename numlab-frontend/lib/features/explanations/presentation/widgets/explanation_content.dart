import 'package:flutter/material.dart';
import 'package:numlab_frontend/shared/widgets/math/math_markdown.dart';

/// Selectable Markdown text. HTML, links, images, and code are never executed.
///
/// Uses the shared Markdown and mathematics renderer.
class ExplanationContent extends StatelessWidget {
  const ExplanationContent({
    required this.content,
    this.style,
    this.isStreaming = false,
    super.key,
  });

  final String content;
  final TextStyle? style;
  final bool isStreaming;

  @override
  Widget build(BuildContext context) =>
      MathMarkdown(content: content, style: style, isStreaming: isStreaming);
}
