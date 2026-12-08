import 'dart:collection';
import 'dart:developer';

import 'package:flutter/foundation.dart';

/// Severity level for a local diagnostic log entry (`AMPM-085`).
enum DiagnosticLogLevel {
  info('Info'),
  warning('Warning'),
  error('Error');

  final String label;
  const DiagnosticLogLevel(this.label);
}

/// Single local-only diagnostic log entry recorded in memory during the current
/// app session. Never uploaded or persisted to external services.
class DiagnosticLogEntry {
  final DateTime timestamp;
  final DiagnosticLogLevel level;
  final String tag;
  final String message;

  const DiagnosticLogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
  });

  String formatLine() {
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    final ss = timestamp.second.toString().padLeft(2, '0');
    return '[$hh:$mm:$ss] [${level.label.toUpperCase()}] [$tag] $message';
  }
}

enum ColorLogger {
  black("30"),
  red("31"),
  green("32"),
  yellow("33"),
  blue("34"),
  magenta("35"),
  cyan("36"),
  white("37");

  final String code;
  const ColorLogger(this.code);

  void logger(dynamic text) {
    if (kDebugMode) {
      log('\x1B[${code}m$text\x1B[0m');
    }
  }
}

class AppLogger {
  /// Maximum number of session log entries kept in memory.
  static const int maxEntries = 200;

  static final Queue<DiagnosticLogEntry> _entries = Queue<DiagnosticLogEntry>();

  static void _record(
    DiagnosticLogLevel level,
    String message,
    String? tag,
  ) {
    if (_entries.length >= maxEntries) {
      _entries.removeFirst();
    }
    _entries.addLast(
      DiagnosticLogEntry(
        timestamp: DateTime.now(),
        level: level,
        tag: (tag == null || tag.trim().isEmpty) ? 'App' : tag.trim(),
        message: message,
      ),
    );
  }

  /// Returns an unmodifiable snapshot of session log entries (oldest to newest).
  static List<DiagnosticLogEntry> get entries =>
      List<DiagnosticLogEntry>.unmodifiable(_entries);

  /// Formats all recorded entries as plain text for manual copy/paste.
  static String exportPlainText() =>
      _entries.map((e) => e.formatLine()).join('\n');

  /// Clears all in-memory diagnostic log entries.
  static void clearEntries() {
    _entries.clear();
  }

  static void log(String message, {String? tag}) {
    _record(DiagnosticLogLevel.info, message, tag);
    if (kDebugMode) {
      ColorLogger.green.logger("[ 📌📌📌 ${tag ?? 'No tag'}: $message]");
    }
  }

  static void logError(String message, {String? tag}) {
    _record(DiagnosticLogLevel.error, message, tag);
    if (kDebugMode) {
      ColorLogger.red.logger("[ 🚨🚨🚨 ${tag ?? 'No tag'}: $message]");
    }
  }

  static void logWarning(String message, {String? tag}) {
    _record(DiagnosticLogLevel.warning, message, tag);
    if (kDebugMode) {
      ColorLogger.yellow.logger(
        """
        [⚡⚡⚡ ${tag ?? 'No tag'} :$message]""",
      );
    }
  }
}
