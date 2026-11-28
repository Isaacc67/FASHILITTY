import 'package:material_ui/material_ui.dart';

import '../../settings/app_settings_controller.dart';

class SettingsScope extends InheritedNotifier<AppSettingsController> {
  const SettingsScope({
    required AppSettingsController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static AppSettingsController watch(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'SettingsScope was not found above this context.');
    return scope!.notifier!;
  }

  static AppSettingsController read(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<SettingsScope>();
    final scope = element?.widget as SettingsScope?;
    assert(scope != null, 'SettingsScope was not found above this context.');
    return scope!.notifier!;
  }
}
