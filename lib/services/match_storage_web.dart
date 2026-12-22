import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _storeName = 'checkpoints';

Future<web.IDBDatabase> _openDatabase() async {
  final request = web.window.indexedDB.open('arcana-match', 1);
  final opened = Completer<web.IDBDatabase>();
  request.onupgradeneeded = ((web.Event _) {
    (request.result as web.IDBDatabase).createObjectStore(_storeName);
  }).toJS;
  request.onsuccess = ((web.Event _) {
    final database = request.result as web.IDBDatabase;
    if (opened.isCompleted) {
      database.close();
    } else {
      opened.complete(database);
    }
  }).toJS;
  request.onerror = ((web.Event _) {
    if (!opened.isCompleted) {
      opened.completeError(
        StateError(request.error?.message ?? 'Could not open match storage.'),
      );
    }
  }).toJS;
  request.onblocked = ((web.Event _) {
    if (!opened.isCompleted) {
      opened.completeError(StateError('Match storage is blocked.'));
    }
  }).toJS;
  return opened.future;
}

Future<T> _transaction<T>(T Function(web.IDBObjectStore) start) async {
  final database = await _openDatabase();
  try {
    final transaction = database.transaction(
      _storeName.toJS,
      'readwrite',
      web.IDBTransactionOptions(durability: 'strict'),
    );
    final committed = Completer<void>();
    transaction.oncomplete = ((web.Event _) => committed.complete()).toJS;
    transaction.onabort = ((web.Event _) {
      committed.completeError(
        StateError(
          transaction.error?.message ?? 'Match storage was not committed.',
        ),
      );
    }).toJS;
    final timeout = Timer(const Duration(seconds: 5), () {
      try {
        transaction.abort();
      } catch (_) {
        // A transaction that already finished will deliver its own result.
      }
    });
    try {
      final result = start(transaction.objectStore(_storeName));
      await committed.future;
      return result;
    } finally {
      timeout.cancel();
    }
  } finally {
    database.close();
  }
}

String? _legacyMatch(String key) {
  try {
    final value = web.window.localStorage.getItem('flutter.$key');
    return value == null ? null : jsonDecode(value) as String;
  } catch (_) {
    return null;
  }
}

void _removeLegacyMatch(String key) {
  try {
    web.window.localStorage.removeItem('flutter.$key');
  } catch (_) {
    // The committed IndexedDB record still takes precedence.
  }
}

Future<String?> readStoredMatch(String key) async {
  String? value;
  var migrated = false;
  await _transaction((store) {
    final request = store.get(key.toJS);
    request.onsuccess = ((web.Event _) {
      final existing = request.result;
      if (existing != null) {
        if (existing.isA<JSString>()) value = (existing as JSString).toDart;
        return;
      }
      final legacy = _legacyMatch(key);
      if (legacy == null) return;
      store.put(legacy.toJS, key.toJS);
      value = legacy;
      migrated = true;
    }).toJS;
  });
  if (migrated) _removeLegacyMatch(key);
  return value == '' ? null : value;
}

Future<void> writeStoredMatch(String key, String? value) async {
  // Keep a committed empty record so a fallback cannot revive an old match.
  await _transaction((store) => store.put((value ?? '').toJS, key.toJS));
  _removeLegacyMatch(key);
}

void _withMigrationRecord(
  web.IDBObjectStore store,
  String key,
  void Function(String?) use,
  void Function(Object) fail,
) {
  // getKey distinguishes a missing row from a stored invalid null. Neither a
  // corrupt row nor an existing tombstone may fall back to stale legacy data.
  final lookup = store.getKey(key.toJS);
  lookup.onsuccess = ((web.Event _) {
    try {
      if (lookup.result == null) {
        final legacy = web.window.localStorage.getItem('flutter.$key');
        use(legacy == null ? null : jsonDecode(legacy) as String);
        return;
      }
      final read = store.get(key.toJS);
      read.onsuccess = ((web.Event _) {
        try {
          final existing = read.result;
          if (existing == null || !existing.isA<JSString>()) {
            throw const FormatException('Invalid saved match.');
          }
          use((existing as JSString).toDart);
        } catch (error) {
          fail(error);
        }
      }).toJS;
    } catch (error) {
      fail(error);
    }
  }).toJS;
}

Future<String?> readMigrationMatch(String key) async {
  String? value;
  Object? failure;
  await _transaction((store) {
    _withMigrationRecord(
      store,
      key,
      (record) => value = record,
      (error) => failure = error,
    );
  });
  if (failure != null) throw failure!;
  return value;
}

Future<bool> insertMigrationMatch(
  String key,
  String value,
  void Function(String?) validate,
) async {
  var inserted = false;
  Object? failure;
  await _transaction((store) {
    _withMigrationRecord(store, key, (existing) {
      validate(existing);
      if (existing == null) {
        store.add(value.toJS, key.toJS);
        inserted = true;
      }
    }, (error) => failure = error);
  });
  if (failure != null) throw failure!;
  if (inserted && await readMigrationMatch(key) != value) {
    throw StateError('Imported match could not be verified.');
  }
  return inserted;
}
