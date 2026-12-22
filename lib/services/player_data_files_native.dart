bool get isRecoveryPage => false;
bool get isStudioTarget => false;
void openRecoveryPage() {}
void returnToGame() {}
void openOtherRecoveryPage() {}
void downloadPlayerData(String json) => throw UnsupportedError('Web only');
Future<String?> choosePlayerDataFile() => throw UnsupportedError('Web only');
