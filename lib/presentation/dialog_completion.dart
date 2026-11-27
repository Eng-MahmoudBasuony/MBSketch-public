import 'package:flutter/widgets.dart';

/// Wait for both a result and removal of the dialog's widgets. Navigator
/// disposal completes the transition route but can leave its push Future open.
Future<T?> waitForDialogCompletion<T>(
  TransitionRoute<T> route,
  Future<T?> popped,
) async {
  final result = await Future.any<T?>([popped, route.completed]);
  await route.completed;
  return result;
}
