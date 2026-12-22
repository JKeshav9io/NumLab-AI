import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:numlab_frontend/core/router/app_router.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/solvers/domain/models/models.dart';
import 'package:numlab_frontend/features/solvers/presentation/bloc/bloc.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/dynamic_solver_form.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_method_header.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/dynamic_form/solver_method_selector.dart';
import 'package:numlab_frontend/features/solvers/presentation/widgets/workspace/solver_workspace_views.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// Existing route-owned BLoC and method query with retained workspace views.
class SolverWorkspaceScreen extends StatefulWidget {
  const SolverWorkspaceScreen({
    required this.categoryId,
    this.initialMethodId,
    this.preferredMethodId,
    super.key,
  });
  final String categoryId;
  final String? initialMethodId;
  final String? preferredMethodId;

  @override
  State<SolverWorkspaceScreen> createState() => _SolverWorkspaceScreenState();
}

class _SolverWorkspaceScreenState extends State<SolverWorkspaceScreen> {
  SolverCategory? _category;
  List<SolverMethodConfig> _methods = const [];

  void _resolveCategory() {
    _category = SolverCategory.fromId(widget.categoryId);
    _methods = _category == null
        ? const []
        : SolverMethodRegistry.getByCategory(_category!);
  }

  SolverMethodConfig _resolveMethod() => _methods.firstWhere(
    (method) =>
        method.id ==
        ((widget.initialMethodId?.isNotEmpty ?? false)
            ? widget.initialMethodId
            : widget.preferredMethodId),
    orElse: () => _methods.first,
  );

  @override
  void initState() {
    super.initState();
    _resolveCategory();
    if (_methods.isNotEmpty) {
      context.read<SolverFormBloc>().add(
        SolverFormLoadStarted(solverId: _resolveMethod().id),
      );
    }
  }

  @override
  void didUpdateWidget(SolverWorkspaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final categoryChanged = widget.categoryId != oldWidget.categoryId;
    if (categoryChanged) _resolveCategory();
    if (_methods.isEmpty) return;
    if (categoryChanged ||
        (widget.initialMethodId != null &&
            widget.initialMethodId != oldWidget.initialMethodId)) {
      final method = _resolveMethod();
      if (context.read<SolverFormBloc>().state.config?.id != method.id) {
        context.read<SolverFormBloc>().add(
          SolverFormMethodSwitched(solverId: method.id),
        );
      }
    }
  }

  void _select(String id) {
    final category = _category;
    if (category == null) return;
    FocusScope.of(context).unfocus();
    if (GoRouter.maybeOf(context) != null) {
      // The route update below owns the switch event, exactly once.
      context.go(AppRoutes.workspace(category.id, id));
    } else {
      context.read<SolverFormBloc>().add(
        SolverFormMethodSwitched(solverId: id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = _category;
    return Scaffold(
      key: const Key('solver_workspace_screen'),
      appBar: AppBar(
        title: Text(
          category?.displayName ?? 'Workspace',
          key: const Key('category_workspace_title'),
        ),
        leading: AppIconButton(
          key: const Key('workspace_back_button'),
          icon: Icons.arrow_back,
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: category == null || _methods.isEmpty
            ? SingleChildScrollView(
                child: AppStatePanel(
                  key: const Key('workspace_error_message'),
                  title: 'Unknown solver category',
                  status: AppStatus.error,
                  message: 'Unknown or empty category: "${widget.categoryId}"',
                  action: AppButton(
                    key: const Key('workspace_go_home_button'),
                    label: 'Back to Home',
                    icon: Icons.home,
                    onPressed: () => context.go(AppRoutes.home),
                  ),
                ),
              )
            : SolverWorkspaceViews(
                input: SingleChildScrollView(
                  key: const Key('workspace_scroll_view'),
                  padding: AppSpacing.page,
                  child: Column(
                    key: const Key('solver_form_screen'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BlocSelector<
                        SolverFormBloc,
                        SolverFormState,
                        SolverMethodConfig?
                      >(
                        selector: (state) => state.config,
                        builder: (context, config) {
                          final active =
                              config != null && config.category == category
                              ? config
                              : _resolveMethod();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SolverMethodHeader(config: active),
                              const AppGap(),
                              SolverMethodSelector(
                                methods: _methods,
                                selected: active.id,
                                onSelected: _select,
                              ),
                              const AppGap(extent: AppSpacing.lg),
                            ],
                          );
                        },
                      ),
                      BlocBuilder<SolverFormBloc, SolverFormState>(
                        builder: (context, state) => state.isLoadingConfig
                            ? const AppLoadingIndicator(
                                key: Key('solver_loading_indicator'),
                                label: 'Preparing inputs',
                              )
                            : DynamicSolverForm(
                                config: state.config ?? _resolveMethod(),
                                state: state,
                                showInlineResult: false,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
