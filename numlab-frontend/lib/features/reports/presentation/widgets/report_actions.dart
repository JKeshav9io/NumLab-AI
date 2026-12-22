import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/error/failures.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/history/domain/entities/history_run.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/report_delivery_bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/pages/report_preview_page.dart';
import 'package:numlab_frontend/features/reports/presentation/widgets/report_delivery_actions.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Only saved, owned history runs offer report generation. Live results have no ID.
class ReportActions extends StatelessWidget {
  const ReportActions({required this.run, super.key});

  final HistoryRun run;

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthBloc?>();
    if (auth == null) return const SizedBox.shrink();
    return BlocBuilder<AuthBloc, AuthState>(
      bloc: auth,
      builder: (context, state) {
        if (state is! AuthAuthenticated ||
            run.userId != state.user.id ||
            !_uuid.hasMatch(run.id) ||
            !sl.isRegistered<ReportBloc>() ||
            !sl.isRegistered<ReportDeliveryBloc>()) {
          return const SizedBox.shrink();
        }
        return MultiBlocProvider(
          key: ValueKey((run.id, state.user.id)),
          providers: [
            BlocProvider(create: (_) => sl<ReportBloc>()),
            BlocProvider(create: (_) => sl<ReportDeliveryBloc>()),
          ],
          child: _ReportActionsView(runId: run.id, ownerId: state.user.id),
        );
      },
    );
  }
}

class _ReportActionsView extends StatefulWidget {
  const _ReportActionsView({required this.runId, required this.ownerId});

  final String runId;
  final String ownerId;

  @override
  State<_ReportActionsView> createState() => _ReportActionsViewState();
}

class _ReportActionsViewState extends State<_ReportActionsView> {
  bool _previewOpen = false;
  String get runId => widget.runId;
  String get ownerId => widget.ownerId;

  static String _generationError(Failure failure) => switch (failure) {
    AuthFailure() => 'Please sign in again to generate this report.',
    ValidationFailure() =>
      'This calculation cannot be exported. Open a saved run from History.',
    RateLimitFailure(:final retryAfterSeconds) =>
      retryAfterSeconds == null
          ? 'Too many report requests. Please wait before trying again.'
          : 'Too many report requests. The server requested a wait of $retryAfterSeconds seconds.',
    NetworkFailure(code: 'REQUEST_TIMEOUT') =>
      'Report generation timed out. Please try again.',
    NetworkFailure() =>
      'Could not connect. Check your connection and try again.',
    ServerFailure(statusCode: 404) =>
      'This saved calculation is no longer available.',
    _ => 'Could not generate the PDF. Please try again.',
  };

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const Key('report_actions'),
      child: BlocBuilder<ReportBloc, ReportState>(
        builder: (context, state) {
          final loading = state is ReportLoading && state.runId == runId;
          final failure = state is ReportFailure && state.runId == runId
              ? state.failure
              : null;
          final report = state is ReportSuccess && state.runId == runId
              ? state.report
              : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'PDF report',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const AppGap(extent: AppSpacing.sm),
              const Text(
                'Preview this saved calculation as a PDF, then save or share it.',
              ),
              const AppGap(),
              if (report == null) ...[
                if (failure != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      status: AppStatus.error,
                      message: _generationError(failure),
                      key: const Key('report_generation_error'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                AppButton(
                  key: const Key('report_generate_button'),
                  onPressed: loading
                      ? null
                      : () => context.read<ReportBloc>().add(
                          ReportRequested(runId: runId),
                        ),
                  icon: Icons.picture_as_pdf,
                  isLoading: loading,
                  loadingLabel: 'Generating PDF…',
                  label: loading
                      ? 'Generating PDF…'
                      : failure == null
                      ? 'Generate PDF'
                      : 'Retry report',
                ),
              ] else ...[
                const Text('PDF ready.', key: Key('report_ready')),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  key: const Key('report_preview_button'),
                  onPressed: () {
                    if (_previewOpen) return;
                    if (!isCurrentReport(
                      context,
                      runId: runId,
                      ownerId: ownerId,
                      report: report,
                    )) {
                      return;
                    }
                    _previewOpen = true;
                    unawaited(
                      context
                          .push<void>(
                            AppRoutes.reportPreview(runId),
                            extra: ReportPreviewSession(
                              runId: runId,
                              ownerId: ownerId,
                              bloc: context.read<ReportBloc>(),
                              deliveryBloc: context.read<ReportDeliveryBloc>(),
                            ),
                          )
                          .whenComplete(() => _previewOpen = false),
                    );
                  },
                  icon: Icons.preview_outlined,
                  variant: AppButtonVariant.outlined,
                  label: 'Preview PDF',
                ),
                const SizedBox(height: AppSpacing.sm),
                ReportDeliveryActions(
                  runId: runId,
                  ownerId: ownerId,
                  report: report,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
