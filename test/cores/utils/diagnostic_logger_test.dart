import 'package:am_pm/cores/utils/logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AMPM-085 AppLogger in-memory diagnostic ring buffer', () {
    setUp(AppLogger.clearEntries);
    tearDown(AppLogger.clearEntries);

    test('records info, warning, and error entries and formats plain text', () {
      AppLogger.log('Started', tag: 'Init');
      AppLogger.logWarning('Slow write', tag: 'Storage');
      AppLogger.logError('Failed', tag: 'Backup');

      final entries = AppLogger.entries;
      expect(entries, hasLength(3));
      expect(entries[0].level, DiagnosticLogLevel.info);
      expect(entries[1].level, DiagnosticLogLevel.warning);
      expect(entries[2].level, DiagnosticLogLevel.error);

      final text = AppLogger.exportPlainText();
      expect(text, contains('[INFO] [Init] Started'));
      expect(text, contains('[WARNING] [Storage] Slow write'));
      expect(text, contains('[ERROR] [Backup] Failed'));
    });

    test('caps retained entries at AppLogger.maxEntries (FIFO)', () {
      for (var i = 0; i < AppLogger.maxEntries + 25; i++) {
        AppLogger.log('Entry $i', tag: 'Test');
      }
      final entries = AppLogger.entries;
      expect(entries.length, AppLogger.maxEntries);
      expect(entries.first.message, 'Entry 25');
      expect(entries.last.message, 'Entry ${AppLogger.maxEntries + 24}');
    });
  });
}
