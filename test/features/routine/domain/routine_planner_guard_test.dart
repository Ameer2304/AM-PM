import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final RegExp _forbiddenEngineCall =
    RegExp(r'\bRoutineEngine\.(generate|buildPmSteps)\b');

const Set<String> _allowedRelativePaths = {
  'lib/features/routine/domain/routine_planner.dart',
  'lib/features/routine/domain/routine_engine.dart',
};

String _stripDartComments(String source) {
  return source
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
      .replaceAll(RegExp(r'//.*$', multiLine: true), '');
}

String _normalizeRelativePath(Directory rootDir, File file) {
  final rootPath = rootDir.path.replaceAll('\\', '/').replaceFirst(RegExp(r'/$'), '');
  final filePath = file.path.replaceAll('\\', '/');
  if (filePath.startsWith('$rootPath/')) {
    return filePath.substring(rootPath.length + 1);
  }
  return filePath;
}

/// Scans Dart files under [libDir] and returns relative paths of any files
/// outside `routine_planner.dart` and `routine_engine.dart` that reference
/// `RoutineEngine.generate` or `RoutineEngine.buildPmSteps`.
List<String> findRoutineEngineViolations(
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
    if (_allowedRelativePaths.contains(relPath)) continue;
    final stripped = _stripDartComments(file.readAsStringSync());
    if (_forbiddenEngineCall.hasMatch(stripped)) {
      violations.add(relPath);
    }
  }
  return violations;
}

String formatViolationMessage(List<String> violations) {
  final list = violations.join(', ');
  return 'Direct RoutineEngine.generate / RoutineEngine.buildPmSteps call '
      'found in: $list. Use RoutinePlanner instead so optional retinol '
      'buffering and shared routine rules stay consistent.';
}

void main() {
  test(
    'lib/ only calls RoutineEngine.generate and RoutineEngine.buildPmSteps via RoutinePlanner',
    () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue, reason: 'Expected lib/ directory');

      final violations = findRoutineEngineViolations(
        libDir,
        projectRoot: Directory.current,
      );
      expect(
        violations,
        isEmpty,
        reason: formatViolationMessage(violations),
      );
    },
  );
}
