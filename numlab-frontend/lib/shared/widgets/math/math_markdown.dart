import 'package:flutter/material.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:numlab_frontend/core/theme/app_typography.dart';
import 'package:numlab_frontend/shared/widgets/math/math_expression.dart';

/// Shared selectable Markdown and safely typeset mathematics.
class MathMarkdown extends StatefulWidget {
  const MathMarkdown({
    required this.content,
    this.style,
    this.isStreaming = false,
    super.key,
  });
  final String content;
  final TextStyle? style;
  final bool isStreaming;
  @override
  State<MathMarkdown> createState() => _MathMarkdownState();
}

class _MathMarkdownState extends State<MathMarkdown> {
  late List<InlineSpan> _spans;

  @override
  void initState() {
    super.initState();
    _spans = _ExplanationTextRenderer(
      widget.content,
      isStreaming: widget.isStreaming,
    ).render();
  }

  @override
  void didUpdateWidget(MathMarkdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content ||
        oldWidget.isStreaming != widget.isStreaming) {
      _spans = _ExplanationTextRenderer(
        widget.content,
        isStreaming: widget.isStreaming,
      ).render();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: Text.rich(
        TextSpan(children: _spans),
        style: widget.style ?? AppTypography.bodyMedium,
        softWrap: true,
      ),
    );
  }
}

class _ExplanationTextRenderer {
  _ExplanationTextRenderer(this.content, {required this.isStreaming});

  final bool isStreaming;

  final String content;
  final List<String> _math = [];
  String _prefix = '\uE000math';

  List<InlineSpan> render() {
    if (content.trim().isEmpty) {
      return [const TextSpan(text: 'No explanation text was returned.')];
    }
    // Use collision-free placeholders before block parsing so Markdown cannot
    // change operators, underscores, backslashes, or lines inside mathematics.
    var marker = 0;
    while (content.contains(_prefix)) {
      marker++;
      _prefix = '\uE000math$marker';
    }
    var protected = content.replaceAllMapped(
      RegExp(
        r'(?<!\\)(\$\$[\s\S]*?(?:\$\$|$)|\$(?!\$)[^\n$]*(?:\$|(?=\n)|$)|\\\[[\s\S]*?(?:\\\]|$)|\\\([\s\S]*?(?:\\\)|$))',
      ),
      (match) {
        final token = '$_prefix${_math.length}\uE001';
        _math.add(match[0]!);
        return token;
      },
    );
    protected = protected.replaceAllMapped(
      RegExp(r'\\begin\{([a-zA-Z*]+)\}[\s\S]*?(?:\\end\{\1\}|$)'),
      (match) {
        final token = '$_prefix${_math.length}\uE001';
        final source = match[0]!;
        _math.add(
          source.contains('\\end{${match[1]}}')
              ? '\\[$source\\]'
              : '\\[$source',
        );
        return token;
      },
    );
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      // These nodes become Flutter text, never HTML output or a WebView.
      encodeHtml: false,
    ).parseLines(protected.split('\n'));
    return _blocks(nodes);
  }

  List<InlineSpan> _textSpans(String text) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(RegExp.escape(_prefix) + r'(\d+)' + '\uE001');
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(
            text: text
                .substring(cursor, match.start)
                .replaceAll(
                  RegExp(r'\\[a-zA-Z]+[^\n]*'),
                  isStreaming
                      ? 'Equation arriving...'
                      : 'Equation unavailable.',
                ),
          ),
        );
      }
      final index = int.tryParse(match[1]!);
      if (index == null || index >= _math.length) {
        // Markdown can decode a literal entity into a placeholder-shaped span.
        spans.add(const TextSpan(text: 'Equation unavailable.'));
        cursor = match.end;
        continue;
      }
      final source = _math[index];
      final delimiters = source.startsWith(r'$$')
          ? (r'$$', r'$$')
          : source.startsWith(r'\[')
          ? (r'\[', r'\]')
          : source.startsWith(r'\(')
          ? (r'\(', r'\)')
          : (r'$', r'$');
      final complete =
          source.length >= delimiters.$1.length + delimiters.$2.length &&
          source.endsWith(delimiters.$2);
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: complete
              ? MathExpression(
                  tex: source.substring(
                    delimiters.$1.length,
                    source.length - delimiters.$2.length,
                  ),
                )
              : Text(
                  isStreaming
                      ? 'Equation arriving...'
                      : 'Equation unavailable.',
                ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      // An unfinished command without delimiters must not leak raw TeX.
      final tail = text
          .substring(cursor)
          .replaceAll(
            RegExp(r'\\[a-zA-Z]+[^\n]*'),
            isStreaming ? 'Equation arriving...' : 'Equation unavailable.',
          );
      spans.add(
        TextSpan(
          text: isStreaming ? tail.replaceFirst(RegExp(r'\\$'), '') : tail,
        ),
      );
    }
    return spans;
  }

  List<InlineSpan> _blocks(List<md.Node> nodes) => [
    for (var index = 0; index < nodes.length; index++) ...[
      if (index > 0) const TextSpan(text: '\n\n'),
      _span(nodes[index]),
    ],
  ];

  InlineSpan _span(md.Node node) {
    if (node is md.Text) return TextSpan(children: _textSpans(node.text));
    final element = node as md.Element;
    final children = element.children ?? [];
    switch (element.tag) {
      case 'ul':
      case 'ol':
        final start = int.tryParse(element.attributes['start'] ?? '') ?? 1;
        return TextSpan(
          children: [
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0) const TextSpan(text: '\n'),
              TextSpan(
                text: element.tag == 'ol' ? '${start + index}. ' : '• ',
              ),
              _span(children[index]),
            ],
          ],
        );
      case 'li':
        return TextSpan(
          children: [
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0 &&
                  children[index] is md.Element &&
                  const {'p', 'ul', 'ol', 'pre', 'blockquote'}.contains(
                    (children[index] as md.Element).tag,
                  ))
                const TextSpan(text: '\n\n'),
              _span(children[index]),
            ],
          ],
        );
      case 'blockquote':
      case 'table':
      case 'thead':
      case 'tbody':
        return TextSpan(children: _blocks(children));
      case 'tr':
        return TextSpan(
          children: [
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0) const TextSpan(text: ' | '),
              _span(children[index]),
            ],
          ],
        );
      case 'pre':
        return TextSpan(
          children: _textSpans(element.textContent),
          style: const TextStyle(fontFamily: 'monospace'),
        );
      case 'code':
        return TextSpan(
          children: _textSpans(element.textContent),
          style: const TextStyle(fontFamily: 'monospace'),
        );
      case 'br':
        return const TextSpan(text: '\n');
      case 'hr':
        return const TextSpan(text: '—');
      case 'img':
        return TextSpan(children: _textSpans(element.attributes['alt'] ?? ''));
      default:
        final heading = RegExp(r'^h([1-6])$').firstMatch(element.tag);
        final style = heading != null
            ? TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22.0 - int.parse(heading[1]!),
              )
            : switch (element.tag) {
                'strong' => const TextStyle(fontWeight: FontWeight.bold),
                'em' => const TextStyle(fontStyle: FontStyle.italic),
                _ => null,
              };
        return TextSpan(
          style: style,
          children: children.map(_span).toList(),
        );
    }
  }
}
