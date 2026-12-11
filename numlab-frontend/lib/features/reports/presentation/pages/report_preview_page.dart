import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/auth/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/bloc/report_delivery_bloc.dart';
import 'package:numlab_frontend/features/reports/presentation/services/report_preview_renderer.dart';
import 'package:numlab_frontend/features/reports/presentation/widgets/report_delivery_actions.dart';
import 'package:numlab_frontend/injection_container.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// In-memory navigation context, borrowing the detail action's BLoC lifetime.
/// Contains no second PDF model, serialized bytes, or persistence mechanism.
class ReportPreviewSession {
  const ReportPreviewSession({
    required this.runId,
    required this.ownerId,
    required this.bloc,
    this.deliveryBloc,
  });

  final String runId;
  final String ownerId;
  final ReportBloc bloc;
  final ReportDeliveryBloc? deliveryBloc;

  bool get hasPersistedRunId => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  ).hasMatch(runId);
}

class ReportPreviewPage extends StatelessWidget {
  const ReportPreviewPage({required this.runId, this.session, super.key});

  final String runId;
  final ReportPreviewSession? session;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.historyDetail(runId));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('report_preview_screen'),
    appBar: AppAppBar(
      title: 'PDF preview',
      leading: IconButton(
        key: const Key('report_preview_back'),
        tooltip: 'Back to calculation',
        onPressed: () => _back(context),
        icon: const Icon(Icons.arrow_back),
      ),
    ),
    body: SafeArea(child: _body(context)),
  );

  Widget _body(BuildContext context) {
    final source = session;
    final auth = context.read<AuthBloc?>();
    if (source == null ||
        auth == null ||
        !source.hasPersistedRunId ||
        source.runId != runId ||
        source.bloc.isClosed) {
      return _unavailable;
    }
    return BlocBuilder<AuthBloc, AuthState>(
      bloc: auth,
      builder: (context, authState) {
        if (authState is! AuthAuthenticated ||
            authState.user.id != source.ownerId) {
          return _unavailable;
        }
        return BlocBuilder<ReportBloc, ReportState>(
          bloc: source.bloc,
          builder: (context, state) {
            if (source.bloc.isClosed) return _unavailable;
            if (state is! ReportSuccess || state.runId != runId) {
              return _unavailable;
            }
            final report = state.report;
            if (report.bytes.isEmpty) {
              return const ReportPreviewMessage(
                message:
                    'This PDF contains no data. Return to the calculation.',
              );
            }
            final filename = report.filename;
            final delivery = source.deliveryBloc;
            return LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                key: const Key('report_preview_scroll'),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSection(
                      title: 'Numerical solution report',
                      subtitle: 'The generated PDF for your saved calculation.',
                      trailing: const AppBadge(
                        label: 'PDF document',
                        icon: Icons.picture_as_pdf_outlined,
                      ),
                      child: filename != null && filename.isNotEmpty
                          ? SelectableText(
                              filename,
                              key: const Key('report_preview_filename'),
                            )
                          : const Text('No filename was supplied.'),
                    ),
                    const AppGap(),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: SizedBox(
                        height: math.max(
                          AppDimensions.compactWidth,
                          constraints.maxHeight * .55,
                        ),
                        child: ClipRRect(
                          borderRadius: AppRadii.card,
                          child: sl<ReportPreviewRenderer>().build(
                            context,
                            runId: runId,
                            report: report,
                          ),
                        ),
                      ),
                    ),
                    const AppGap(),
                    if (delivery != null && !delivery.isClosed)
                      MultiBlocProvider(
                        providers: [
                          BlocProvider<ReportBloc>.value(value: source.bloc),
                          BlocProvider<ReportDeliveryBloc>.value(
                            value: delivery,
                          ),
                        ],
                        child: ReportDeliveryActions(
                          runId: runId,
                          ownerId: source.ownerId,
                          report: report,
                        ),
                      ),
                    const AppGap(extent: AppSpacing.sm),
                    Text(
                      'Document pages keep their original colors. Pinch or scroll to read.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static const _unavailable = ReportPreviewMessage(
    message:
        'No PDF is available for this calculation. Return to Calculation Detail and generate a report.',
  );
}
