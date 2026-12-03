import 'dart:io';

import 'package:am_pm/cores/constants/app_version.dart';
import 'package:am_pm/features/about/whats_new.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kAppVersion and backupAppVersion match pubspec.yaml and whatsNewByVersion has entry',
      () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+\+\d+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'Expected version: x.y.z+n in pubspec.yaml');

    final pubspecVersion = match!.group(1)!;
    expect(kAppVersion, pubspecVersion);
    expect(backupAppVersion, kAppVersion);

    final bullets = whatsNewForVersion(kAppVersion);
    expect(bullets.length, inInclusiveRange(3, 6));
    for (final bullet in bullets) {
      expect(bullet.trim(), isNotEmpty);
    }
  });
}
