import 'package:equatable/equatable.dart';
import 'package:numlab_frontend/features/explanations/domain/entities/ai_explanation_result.dart';

/// Provider text already received, or an explicitly completed explanation.
class ExplanationUpdate extends Equatable {
  const ExplanationUpdate({this.text = '', this.result});
  final String text;
  final AiExplanationResult? result;
  bool get isComplete => result != null;
  @override
  List<Object?> get props => [text, result];
}
