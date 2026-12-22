import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

// Coordinate recovery and normal preference writes across Arcana tabs where
// Web Locks is available. The IDB checkpoint also has its own transaction.
Future<T> withPlayerDataLock<T>(Future<T> Function() action) async {
  final navigator = web.window.navigator;
  if (!navigator.hasProperty('locks'.toJS).toDart) return action();
  late T result;
  Object? failure;
  StackTrace? trace;
  Future<JSAny?> run() async {
    try {
      result = await action();
    } catch (error, stack) {
      failure = error;
      trace = stack;
    }
    return null;
  }

  await navigator.locks
      .request('arcana-player-data', ((web.Lock _) => run().toJS).toJS)
      .toDart;
  if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  return result;
}
