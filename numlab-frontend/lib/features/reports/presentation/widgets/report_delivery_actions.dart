import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/domain/entities/pdf_report.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/report_delivery_bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_delivery.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_sharing.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

bool isCurrentReport(
  BuildContext context, {
  required String runId,
  required String ownerId,
  required PdfReport report,
}) {
  if (!context.mounted) return false;
  final auth = context.read<AuthBloc>().state;
  final bloc = context.read<ReportBloc>();
  final current = bloc.state;
  return !bloc.isClosed &&
      auth is AuthAuthenticated &&
      auth.user.id == ownerId &&
      current is ReportSuccess &&
      current.runId == runId &&
      identical(current.report, report);
}

/// Borrows generation and delivery BLoCs; no bytes or operations are duplicated.
class ReportDeliveryActions extends StatelessWidget {
  const ReportDeliveryActions({
    required this.runId,
    required this.ownerId,
    required this.report,
    super.key,
  });
  final String runId;
  final String ownerId;
  final PdfReport report;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ReportDeliveryBloc, ReportDeliveryState>(
        builder: (context, delivery) {
          final matching = identical(delivery.report, report);
          final saving = delivery is ReportSaving;
          final busy = saving || delivery is ReportSharingInProgress;
          final message = !matching
              ? null
              : switch (delivery) {
                  ReportSaving() => 'Saving PDF…',
                  ReportSaveFailure() => delivery.failure.message,
                  ReportDelivered(:final outcome) => switch (outcome) {
                    ReportDeliveryOutcome.saved => 'PDF saved.',
                    ReportDeliveryOutcome.cancelled =>
                      'Save cancelled. The PDF is still ready.',
                    ReportDeliveryOutcome.downloadRequested =>
                      'Download requested. Check your browser downloads.',
                  },
                  _ => null,
                };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (context.read<ReportDeliveryBloc>().supportsSharing) ...[
                _ReportShareAction(
                  runId: runId,
                  ownerId: ownerId,
                  report: report,
                  state: delivery,
                  busy: busy,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppButton(
                key: const Key('report_save_button'),
                onPressed: busy || report.bytes.isEmpty
                    ? null
                    : () {
                        if (!isCurrentReport(
                          context,
                          runId: runId,
                          ownerId: ownerId,
                          report: report,
                        )) {
                          return;
                        }
                        context.read<ReportDeliveryBloc>().add(
                          ReportSaveRequested(report),
                        );
                      },
                icon: Icons.save_alt,
                label: saving ? 'Saving PDF…' : 'Save PDF',
                isLoading: saving,
                loadingLabel: 'Saving PDF…',
              ),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Semantics(
                  liveRegion: true,
                  child: AppNotice(
                    message: message,
                    status: delivery is ReportSaveFailure
                        ? AppStatus.error
                        : AppStatus.info,
                    key: const Key('report_delivery_message'),
                  ),
                ),
              ],
            ],
          );
        },
      );
}

class _ReportShareAction extends StatelessWidget {
  const _ReportShareAction({
    required this.runId,
    required this.ownerId,
    required this.report,
    required this.state,
    required this.busy,
  });

  final String runId;
  final String ownerId;
  final PdfReport report;
  final ReportDeliveryState state;
  final bool busy;

  void _share(BuildContext context) {
    if (!isCurrentReport(
      context,
      runId: runId,
      ownerId: ownerId,
      report: report,
    )) {
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    context.read<ReportDeliveryBloc>().add(
      ReportShareRequested(
        report,
        origin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matching = identical(state.report, report);
    final sharing = matching && state is ReportSharingInProgress;
    final message = !matching
        ? null
        : switch (state) {
            ReportShareFailure() =>
              (state as ReportShareFailure).failure.message,
            ReportShareFinished(:final outcome) => switch (outcome) {
              ReportShareOutcome.targetSelected =>
                'Sharing target selected. Completion is not confirmed.',
              ReportShareOutcome.cancelled =>
                'Share cancelled. The PDF is still ready.',
              ReportShareOutcome.unconfirmed =>
                'Sharing returned no confirmed result. Check the sharing app.',
              ReportShareOutcome.unsupported =>
                'PDF sharing is unavailable on this platform or browser. Use Save PDF.',
              ReportShareOutcome.busy =>
                'Another share is still open. Finish it before trying again.',
            },
            _ => null,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Builder(
          builder: (buttonContext) => AppButton(
            key: const Key('report_share_button'),
            onPressed: busy || report.bytes.isEmpty
                ? null
                : () => _share(buttonContext),
            icon: Icons.share_outlined,
            variant: AppButtonVariant.outlined,
            isLoading: sharing,
            loadingLabel: 'Opening sharing…',
            label: sharing ? 'Opening sharing…' : 'Share PDF',
          ),
        ),
        if (message != null || report.bytes.isEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: AppNotice(
              status: state is ReportShareFailure
                  ? AppStatus.error
                  : AppStatus.info,
              message:
                  message ??
                  'PDF data is unavailable. Return to Calculation Detail.',
              key: const Key('report_share_message'),
            ),
          ),
        ],
      ],
    );
  }
}
