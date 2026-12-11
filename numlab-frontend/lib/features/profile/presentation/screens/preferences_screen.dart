import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/features/profile/domain/entities/profile_preferences.dart';
import 'package:numlab_frontend/features/profile/presentation/bloc/preferences_bloc.dart';
import 'package:numlab_frontend/features/profile/presentation/widgets/profile_menu_row.dart';
import 'package:numlab_frontend/features/solvers/domain/models/solver_method_registry.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});
  @override
  Widget build(BuildContext context) => ProfilePage(
    title: 'Preferences',
    child: BlocBuilder<PreferencesBloc, PreferencesState>(
      builder: (context, state) {
        final bloc = context.read<PreferencesBloc>();
        return ListView(
          padding: AppSpacing.page,
          children: [
            Text('Theme', style: Theme.of(context).textTheme.titleMedium),
            const AppGap(),
            for (final mode in ThemePreference.values) ...[
              Semantics(
                selected: state.preferences.theme == mode,
                inMutuallyExclusiveGroup: true,
                child: ProfileMenuRow(
                  key: Key('theme_${mode.name}'),
                  title: switch (mode) {
                    ThemePreference.light => 'Light',
                    ThemePreference.dark => 'Dark',
                    ThemePreference.system => 'System',
                  },
                  icon: switch (mode) {
                    ThemePreference.light => Icons.light_mode_outlined,
                    ThemePreference.dark => Icons.dark_mode_outlined,
                    ThemePreference.system => Icons.brightness_auto_outlined,
                  },
                  selected: state.preferences.theme == mode,
                  trailing: Icon(
                    state.preferences.theme == mode
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: AppDimensions.icon,
                  ),
                  onTap: state.loading
                      ? null
                      : () => bloc.add(PreferenceThemeSelected(mode)),
                ),
              ),
              const AppGap(extent: AppSpacing.sm),
            ],
            const AppGap(extent: AppSpacing.lg),
            Text(
              'Default Method (Optional)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const AppGap(),
            DropdownButtonFormField<String>(
              key: ValueKey(state.preferences.defaultMethodId),
              initialValue: state.preferences.defaultMethodId ?? '',
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Default Method'),
              items: [
                const DropdownMenuItem(value: '', child: Text('None')),
                for (final method in SolverMethodRegistry.all)
                  DropdownMenuItem(
                    value: method.id,
                    child: Text(
                      method.name,
                    ),
                  ),
              ],
              onChanged: state.loading
                  ? null
                  : (id) => bloc.add(
                      PreferenceMethodSelected(id == '' ? null : id),
                    ),
            ),
            if (state.loading) ...[
              const AppGap(),
              const AppLoadingIndicator(label: 'Saving preferences'),
            ],
            if (state.error != null) ...[
              const AppGap(),
              AppNotice(
                status: AppStatus.error,
                message: state.error!,
                action: AppButton(
                  label: 'Retry',
                  variant: AppButtonVariant.outlined,
                  onPressed: () => bloc.add(const PreferencesRestored()),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}
