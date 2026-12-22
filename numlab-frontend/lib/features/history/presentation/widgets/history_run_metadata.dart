import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/history/domain/entities/history_run.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';

/// Presentation labels derived only from the saved record and local registry.
abstract final class HistoryRunMetadata {
  static SolverMethodConfig? configuration(HistoryRun run) =>
      SolverMethodRegistry.getById(run.method);

  static String method(HistoryRun run) {
    final supplied =
        run.summaryPayload['method'] ?? run.outputPayload['method'];
    if (supplied is String && supplied.trim().isNotEmpty) return supplied;
    return configuration(run)?.name ?? run.method;
  }

  static String date(DateTime value) {
    final local = value.toLocal();
    String pair(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${pair(local.month)}-${pair(local.day)} '
        '${pair(local.hour)}:${pair(local.minute)}';
  }

  static String status(HistoryRun run) {
    final supplied =
        run.summaryPayload['status'] ?? run.outputPayload['status'];
    if (supplied is String && supplied.trim().isNotEmpty) {
      return supplied.replaceAll('_', ' ').toUpperCase();
    }
    return 'Numerical status not supplied';
  }

  static AppStatus tone(HistoryRun run) =>
      switch ((run.summaryPayload['status'] ?? run.outputPayload['status'])
          ?.toString()
          .toLowerCase()) {
        'converged' => AppStatus.success,
        'diverged' || 'failed' => AppStatus.error,
        'not_converged' ||
        'non_convergent' ||
        'max_iterations_reached' => AppStatus.warning,
        _ => AppStatus.info,
      };
}
