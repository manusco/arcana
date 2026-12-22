import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'player_data_migration.dart';

Uri get _base => Uri.parse(web.document.baseURI);
bool get isRecoveryPage =>
    Uri.base.path == _base.resolve('recovery/').path ||
    Uri.base.path == _base.resolve('recovery/index.html').path;
bool get isStudioTarget => _base.path == '/play/arcana/';

void openRecoveryPage() =>
    web.window.location.assign(_base.resolve('recovery/').toString());
void returnToGame() => web.window.location.assign(_base.toString());
void openOtherRecoveryPage() => web.window.location.assign(
  isStudioTarget
      ? 'https://arcana.23moments.com/recovery/'
      : 'https://23moments.com/play/arcana/recovery/',
);

void downloadPlayerData(String json) {
  final blob = web.Blob(
    [json.toJS].toJS,
    web.BlobPropertyBag(type: 'application/json'),
  );
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = 'arcana-player-data.json';
  web.document.body!.appendChild(link);
  try {
    link.click();
  } finally {
    link.remove();
    Timer(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
  }
}

Future<String?> choosePlayerDataFile() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.json,application/json';
  input.style.display = 'none';
  final selected = Completer<web.File?>();
  input.addEventListener(
    'change',
    ((web.Event _) {
      if (!selected.isCompleted) selected.complete(input.files?.item(0));
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!selected.isCompleted) selected.complete(null);
    }).toJS,
  );
  web.document.body!.appendChild(input);
  try {
    input.click();
    final file = await selected.future;
    if (file == null) return null;
    if (file.size > maxPlayerDataBytes) {
      throw const FormatException('Player data file is too large');
    }
    return (await file.text().toDart).toDart;
  } finally {
    input.remove();
  }
}
