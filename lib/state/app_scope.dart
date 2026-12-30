import 'package:flutter/widgets.dart';

import 'app_state.dart';

/// Expose l'[AppState] à tout l'arbre et reconstruit les écrans qui l'écoutent.
class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope est absent de l\'arbre.');
    return scope!.notifier!;
  }

  /// Lecture sans abonnement (pour les callbacks).
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope est absent de l\'arbre.');
    return scope!.notifier!;
  }
}
