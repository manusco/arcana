// Compile with `dart compile js` and load the output in a same-origin page.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../lib/services/match_storage_web.dart';

const database = 'arcana-match';
const store = 'checkpoints';
const key = 'arcana_match_v1';
const legacyKey = 'flutter.$key';
const original = '{"round":2}';
const replacement = '{"round":3}';

Future<JSAny?> _result(web.IDBRequest request) {
  final result = Completer<JSAny?>();
  request.onsuccess = ((web.Event _) => result.complete(request.result)).toJS;
  request.onerror = ((web.Event _) {
    result.completeError(
      StateError(request.error?.message ?? 'IndexedDB error'),
    );
  }).toJS;
  return result.future;
}

Future<String?> _savedRecord() async {
  final db =
      await _result(web.window.indexedDB.open(database)) as web.IDBDatabase;
  try {
    final request = db.transaction(store.toJS).objectStore(store).get(key.toJS);
    return (await _result(request) as JSString?)?.toDart;
  } finally {
    db.close();
  }
}

void _check(bool passed, String message) {
  if (!passed) throw StateError(message);
}

Future<void> _expectFailure(Future<void> operation) async {
  try {
    await operation;
  } on StateError {
    return;
  }
  throw StateError('Expected inaccessible storage to fail.');
}

Future<void> main() async {
  final result = web.document.body!;
  try {
    await _result(web.window.indexedDB.deleteDatabase(database));
    web.window.localStorage.setItem(legacyKey, jsonEncode(original));
    _check(
      await readStoredMatch(key) == original,
      'Legacy match not restored.',
    );
    _check(await _savedRecord() == original, 'Legacy match not committed.');
    _check(
      web.window.localStorage.getItem(legacyKey) == null,
      'Legacy match kept after commit.',
    );

    web.window.localStorage.setItem(legacyKey, jsonEncode(replacement));
    _check(
      await readStoredMatch(key) == original,
      'Stale legacy save overrode IndexedDB.',
    );
    await writeStoredMatch(key, null);
    web.window.localStorage.setItem(legacyKey, jsonEncode(original));
    _check(await readStoredMatch(key) == null, 'Cleared match returned.');

    await writeStoredMatch(key, replacement);
    _check(
      await _savedRecord() == replacement,
      'Write completed before the checkpoint was available.',
    );
    final upgraded =
        await _result(web.window.indexedDB.open(database, 2))
            as web.IDBDatabase;
    upgraded.close();
    web.window.localStorage.setItem(legacyKey, jsonEncode(original));
    await _expectFailure(writeStoredMatch(key, original));
    await _expectFailure(writeStoredMatch(key, null));
    await _expectFailure(readStoredMatch(key));
    _check(
      await _savedRecord() == replacement,
      'Unavailable storage erased the saved match.',
    );
    _check(
      web.window.localStorage.getItem(legacyKey) != null,
      'Failed write removed legacy data.',
    );
    result.textContent =
        'PASS: migration, committed writes, clear, and unavailable storage';
  } catch (error) {
    result.textContent = 'FAIL: $error';
    rethrow;
  }
}
