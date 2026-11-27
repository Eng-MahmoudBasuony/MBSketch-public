Future<void> updateProjectFile(String path, String expected, String contents) =>
    throw UnsupportedError('Project updates are unavailable on this platform.');

Future<void> rememberProjectFile(String path) async {}
Future<String> readProjectFile(String path) =>
    throw UnsupportedError('Local project files are unavailable.');

bool get canRevealProjectFile => false;
Future<void> revealProjectFile(String path) async =>
    throw UnsupportedError('Local files are unavailable.');
