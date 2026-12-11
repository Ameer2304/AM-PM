import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const allDomains = [
    'root',
    'file',
    'database',
    'sharedpref',
    'external',
    'device_root',
    'device_file',
    'device_database',
    'device_sharedpref',
  ];

  test('AndroidManifest disables Auto Backup and wires backup rule files', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, isNot(contains('android:allowBackup="true"')));
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('backup_rules.xml and data_extraction_rules.xml exclude all domains',
      () {
    final backupRules = File('android/app/src/main/res/xml/backup_rules.xml')
        .readAsStringSync();
    final extractionRules =
        File('android/app/src/main/res/xml/data_extraction_rules.xml')
            .readAsStringSync();

    for (final domain in allDomains) {
      final tag = '<exclude domain="$domain" path="." />';
      expect(backupRules, contains(tag), reason: 'backup_rules missing $domain');
      expect(
        tag.allMatches(extractionRules).length,
        2,
        reason:
            'data_extraction_rules must exclude $domain in both cloud-backup and device-transfer',
      );
    }
    expect(extractionRules, contains('<cloud-backup>'));
    expect(extractionRules, contains('<device-transfer>'));
  });
}
