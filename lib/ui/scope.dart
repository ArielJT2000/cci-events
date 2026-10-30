import 'package:flutter/material.dart';

import '../data/attendee_store.dart';

class AttendeesScope extends InheritedNotifier<AttendeeStore> {
  const AttendeesScope({
    required AttendeeStore store,
    required super.child,
    super.key,
  }) : super(notifier: store);

  static AttendeeStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AttendeesScope>();
    assert(scope != null, 'AttendeesScope no está en el árbol.');
    return scope!.notifier!;
  }
}
