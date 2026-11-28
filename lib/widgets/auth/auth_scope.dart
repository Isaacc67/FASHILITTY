import 'package:material_ui/material_ui.dart';

import '../../services/auth/auth_repository.dart';

class AuthScope extends InheritedNotifier<AuthRepository> {
  const AuthScope({
    required AuthRepository repository,
    required super.child,
    super.key,
  }) : super(notifier: repository);

  static AuthRepository watch(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope was not found above this context.');
    return scope!.notifier!;
  }

  static AuthRepository read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope was not found above this context.');
    return scope!.notifier!;
  }
}
