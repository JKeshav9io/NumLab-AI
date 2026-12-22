import 'dart:async';

import 'package:flutter/material.dart';
import 'package:numlab_frontend/core/theme/theme.dart';

@immutable
class AppMenuAction {
  const AppMenuAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Key? key;
}

/// A themed Flutter popup with explicit ownership and keyboard/focus dismissal.
/// The optional navigator context supports shell chrome outside the route tree.
class AppActionMenu extends StatefulWidget {
  const AppActionMenu({
    required this.tooltip,
    required this.actions,
    this.header,
    this.icon = Icons.more_vert,
    this.child,
    this.dismissOn,
    this.dismissOnChange,
    this.sessionSnapshot,
    this.navigatorContextBuilder,
    this.triggerBuilder,
    super.key,
  });
  final String tooltip;
  final List<AppMenuAction> actions;
  final Widget? header;
  final IconData icon;
  final Widget? child;
  final Stream<Object?>? dismissOn;
  final Listenable? dismissOnChange;
  final Object? Function()? sessionSnapshot;
  final BuildContext? Function()? navigatorContextBuilder;
  final Widget Function(BuildContext, VoidCallback, FocusNode)? triggerBuilder;
  @override
  State<AppActionMenu> createState() => _AppActionMenuState();
}

class _AppActionMenuState extends State<AppActionMenu> {
  StreamSubscription<Object?>? _subscription;
  ModalRoute<dynamic>? _route;
  NavigatorState? _navigator;
  final _focus = FocusNode();
  int _generation = 0;
  bool _open = false;
  Object? _menuSession;
  @override
  void initState() {
    super.initState();
    _listen();
    widget.dismissOnChange?.addListener(_changed);
  }

  void _changed() {
    _generation++;
    _dismiss();
  }

  void _listen() {
    _subscription = widget.dismissOn?.listen((_) {
      _generation++;
      _dismiss();
    });
  }

  @override
  void didUpdateWidget(AppActionMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.dismissOnChange, widget.dismissOnChange)) {
      oldWidget.dismissOnChange?.removeListener(_changed);
      widget.dismissOnChange?.addListener(_changed);
      _changed();
    }
    // A controller can return equal stream wrappers on successive reads.
    if (oldWidget.dismissOn != widget.dismissOn) {
      unawaited(_subscription?.cancel());
      _generation++;
      _dismiss();
      _listen();
    }
  }

  void _dismiss() {
    final route = _route;
    final navigator = _navigator;
    _route = null;
    if (route != null &&
        navigator != null &&
        navigator.mounted &&
        route.isActive) {
      // Remove only this owned popup, never a newly pushed route or dialog.
      navigator.removeRoute(route);
    }
  }

  Widget _track(Widget child, int generation) => Builder(
    builder: (context) {
      final route = ModalRoute.of(context);
      final navigator = Navigator.of(context);
      _route = route;
      _navigator = navigator;
      if (!mounted ||
          generation != _generation ||
          (widget.sessionSnapshot != null &&
              !identical(_menuSession, widget.sessionSnapshot!()))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (navigator.mounted && route != null && route.isActive) {
            navigator.removeRoute(route);
          }
        });
        return const SizedBox.shrink();
      }
      return child;
    },
  );
  Future<void> _show() async {
    if (_open || !mounted) return;
    final anchor = context.findRenderObject()! as RenderBox;
    final menuContext = widget.navigatorContextBuilder?.call() ?? context;
    final navigator = Navigator.of(menuContext);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      overlay.globalToLocal(anchor.localToGlobal(Offset.zero)) & anchor.size,
      Offset.zero & overlay.size,
    );
    final generation = _generation;
    final session = widget.sessionSnapshot?.call();
    _menuSession = session;
    final actions = List<AppMenuAction>.of(widget.actions);
    _open = true;
    try {
      final selected = await showMenu<int>(
        context: menuContext,
        position: position,
        requestFocus: true,
        semanticLabel: widget.tooltip,
        shape:
            Theme.of(context).popupMenuTheme.shape ??
            const RoundedRectangleBorder(borderRadius: AppRadii.control),
        elevation:
            Theme.of(context).popupMenuTheme.elevation ?? AppElevation.overlay,
        items: [
          if (widget.header != null)
            _MenuRegion(
              group: this,
              child: PopupMenuItem<int>(
                enabled: false,
                child: _track(widget.header!, generation),
              ),
            ),
          for (var i = 0; i < actions.length; i++)
            _MenuRegion(
              group: this,
              child: PopupMenuItem<int>(
                key: actions[i].key,
                value: i,
                enabled: actions[i].onPressed != null,

                child: _track(
                  Row(
                    children: [
                      Icon(actions[i].icon),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          actions[i].label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  generation,
                ),
              ),
            ),
        ],
      );
      if (!mounted ||
          generation != _generation ||
          (widget.sessionSnapshot != null &&
              !identical(session, widget.sessionSnapshot!()))) {
        return;
      }
      _focus.requestFocus();
      if (selected != null) actions[selected].onPressed?.call();
    } finally {
      _open = false;
      _route = null;
      _navigator = null;
    }
  }

  @override
  void dispose() {
    _generation++;
    widget.dismissOnChange?.removeListener(_changed);
    unawaited(_subscription?.cancel());
    final route = _route;
    final navigator = _navigator;
    if (route != null && navigator != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TapRegion(
    groupId: this,
    onTapOutside: (_) {
      if (_open) _dismiss();
    },
    child:
        widget.triggerBuilder?.call(context, _show, _focus) ??
        IconButton(
          focusNode: _focus,
          tooltip: widget.tooltip,
          onPressed: _show,
          constraints: const BoxConstraints(
            minWidth: AppDimensions.touchTarget,
            minHeight: AppDimensions.touchTarget,
          ),
          icon: widget.child ?? Icon(widget.icon),
        ),
  );
}

/// Keeps the complete native item (including its padding) inside the tap group.
class _MenuRegion extends PopupMenuEntry<int> {
  const _MenuRegion({required this.group, required this.child});
  final Object group;
  final PopupMenuItem<int> child;
  @override
  double get height => child.height;
  @override
  bool represents(int? value) => child.represents(value);
  @override
  State<_MenuRegion> createState() => _MenuRegionState();
}

class _MenuRegionState extends State<_MenuRegion> {
  @override
  Widget build(BuildContext context) =>
      TapRegion(groupId: widget.group, child: widget.child);
}
