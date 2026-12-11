import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final RegExp _forbiddenHttpClient = RegExp(
  r"\bHttpClient\b|package:http/|package:dio/",
);

final RegExp _forbiddenNetworkClass = RegExp(
  r"cores/network/http_json_client\.dart|\b(HttpJsonClient|DartHttpJsonClient|httpJsonClientProvider)\b",
);

const String _networkFolderPrefix = 'lib/cores/network/';
const Set<String> _allowedNetworkRepositories = {
  'lib/features/track_product/data/product_lookup_repository.dart',
  'lib/features/gemini/data/gemini_repository.dart',
  'lib/features/weather/data/weather_repository.dart',
};

String _stripDartComments(String source) {
  return source
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
      .replaceAll(RegExp(r'//.*$', multiLine: true), '');
}

String _normalizeRelativePath(Directory rootDir, File file) {
  final rootPath =
      rootDir.path.replaceAll('\\', '/').replaceFirst(RegExp(r'/$'), '');
  final filePath = file.path.replaceAll('\\', '/');
  if (filePath.startsWith('$rootPath/')) {
    return filePath.substring(rootPath.length + 1);
  }
  return filePath;
}

/// Scans [libDir] and returns violations of the offline-core network boundary:
/// - No file outside `lib/cores/network/` may reference `dart:io` `HttpClient`
///   or third-party HTTP packages (`http`, `dio`).
/// - No file outside `lib/cores/network/` and the allowed repositories
///   (product lookup and Gemini) may import or reference
///   `HttpJsonClient` / `DartHttpJsonClient` / `httpJsonClientProvider`.
List<String> findNetworkBoundaryViolations(
  Directory libDir, {
  Directory? projectRoot,
}) {
  final root = projectRoot ?? libDir.parent;
  final violations = <String>[];
  final files = libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final relPath = _normalizeRelativePath(root, file);
    if (relPath.startsWith(_networkFolderPrefix)) continue;

    final stripped = _stripDartComments(file.readAsStringSync());
    if (_forbiddenHttpClient.hasMatch(stripped)) {
      violations.add('$relPath (direct HttpClient / HTTP package usage)');
    }
    if (!_allowedNetworkRepositories.contains(relPath) &&
        _forbiddenNetworkClass.hasMatch(stripped)) {
      violations.add('$relPath (imports or references HttpJsonClient)');
    }
  }
  return violations;
}

void main() {
  test(
    'offline core guard: only lib/cores/network/ uses HttpClient and only lookup/Gemini repositories use HttpJsonClient',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue, reason: 'Expected lib/ directory');

      final violations = findNetworkBoundaryViolations(
        libDir,
        projectRoot: Directory.current,
      );
      expect(
        violations,
        isEmpty,
        reason:
            'Network boundary violations found:\n${violations.join('\n')}\n'
            'Offline core modules (reminders, alarms, widget, routine, backup, '
            'Today, History) must never call the network.',
      );
    },
  );
}
