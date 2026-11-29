import 'package:flutter/widgets.dart';

import 'data/project_store.dart';
import 'data/type_store.dart';

class AppServices extends InheritedWidget {
  final ProjectStore projects;
  final TypeStore types;

  const AppServices({
    super.key,
    required this.projects,
    required this.types,
    required super.child,
  });

  static AppServices of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<AppServices>();
    assert(s != null, 'Kein AppServices im Widget-Baum');
    return s!;
  }

  @override
  bool updateShouldNotify(AppServices old) =>
      projects != old.projects || types != old.types;
}
