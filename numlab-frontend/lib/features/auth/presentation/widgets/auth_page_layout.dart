import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';
import 'package:numlab_frontend/shared/widgets/widgets.dart';

/// One bounded, scrollable composition for both supported credential flows.
class AuthPageLayout extends StatelessWidget {
  const AuthPageLayout({
    required this.registration,
    required this.child,
    super.key,
  });
  final bool registration;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppAppBar(title: registration ? 'Register' : 'Login'),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final largeText =
              MediaQuery.textScalerOf(context).scale(1) >
              AppDimensions.largeTextThreshold;
          final compact =
              constraints.maxHeight < AppDimensions.sheetWidth || largeText;
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppDimensions.dialogWidth,
                    ),
                    child: AppWaveBackground(
                      child: AppWaveBackground(
                        height: registration ? AppWaveTokens.footerHeight : 0,
                        alignment: Alignment.bottomCenter,
                        mirrored: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!largeText) ...[
                              AppBrand(compact: compact),
                              AppGap(
                                extent: compact ? AppSpacing.md : AppSpacing.xl,
                              ),
                            ],
                            Semantics(
                              header: true,
                              child: Text(
                                registration
                                    ? 'Create your account'
                                    : 'Welcome back',
                                textAlign: TextAlign.center,
                                style: largeText
                                    ? Theme.of(context).textTheme.titleMedium
                                    : compact
                                    ? Theme.of(context).textTheme.titleLarge
                                    : Theme.of(context).textTheme.headlineSmall,
                              ),
                            ),
                            if (!largeText) ...[
                              const AppGap(extent: AppSpacing.sm),
                              Text(
                                registration
                                    ? 'Join NumLab AI and keep your calculations together.'
                                    : 'Log in to access your saved calculations and reports.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                            const AppGap(extent: AppSpacing.lg),
                            KeyedSubtree(
                              key: ValueKey(registration),
                              child: child,
                            ),
                            AppGap(
                              extent: compact ? AppSpacing.sm : AppSpacing.lg,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
