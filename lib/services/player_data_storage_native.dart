Never _unsupported() =>
    throw UnsupportedError('Player data migration is web-only.');
Future<String?> readMigrationCheckpoint() async => _unsupported();
Future<bool> insertMigrationCheckpoint(
  String value,
  void Function(String?) validate,
) async => _unsupported();
String? readMigrationPreference(String kind) => _unsupported();
void writeMigrationPreference(String kind, String value) => _unsupported();
