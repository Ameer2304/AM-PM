# AM/PM Release Build Guide

- **Last updated:** 2026-12-12
- **Current version:** read `<version>` (`versionName+versionCode`) from [`pubspec.yaml`](../pubspec.yaml) (personal Android sideload, no Play Store).

## Keystore Location & Safety

Keep the personal release signing keystore (`am_pm.jks`) **outside the repository** (for example in a dedicated keystores folder outside your workspace).

- Algorithm: RSA 2048-bit
- Validity: 10,000 days
- Key alias: `am_pm`

**Important:**
- **Never commit** `android/key.properties` or any `.jks` keystore file to git (both are listed in `.gitignore`).
- **Keep an encrypted copy** of the `.jks` file and its passwords off this PC (for example in a password manager or encrypted drive).
- **Losing the keystore breaks in-place upgrades:** Android rejects updates signed with a different key, so losing the keystore forces a full uninstall and reinstall, which wipes all local Hive app data unless you exported a JSON backup beforehand.

## Local Signing Configuration (`android/key.properties`)

Copy the tracked template [`android/key.properties.example`](../android/key.properties.example) to `android/key.properties` (gitignored) and replace the placeholder values:

```properties
storeFile=/path/outside/repo/am_pm.jks
storePassword=YOUR_KEYSTORE_PASSWORD
keyAlias=am_pm
keyPassword=YOUR_KEY_PASSWORD
```

| Key | Meaning |
|---|---|
| `storeFile` | Path to the `.jks` keystore file stored outside the repository (forward slashes work on Windows and Unix). |
| `storePassword` | Password protecting the keystore file. |
| `keyAlias` | Alias of the signing key inside the keystore (`am_pm`). |
| `keyPassword` | Password protecting that key alias. |

`android/app/build.gradle` validates `android/key.properties` at the start of any release Gradle task:
- If `android/key.properties` is missing, any of the four keys is blank/missing, or `storeFile` does not exist, release builds fail early with a clear error pointing to this guide.
- Debug builds (`flutter build apk --debug`), `flutter analyze`, and `flutter test` do **not** require `android/key.properties`.

## Local Release Script (`tool/release.ps1`)

Use [`tool/release.ps1`](../tool/release.ps1) (Windows PowerShell 5.1+) to run the full release flow in one command:

```powershell
# Build, verify, and copy arm64 APK to dist\AM-PM-<version>-arm64.apk (deletes older dist APKs)
powershell -ExecutionPolicy Bypass -File tool\release.ps1

# Also copy x86_64 APK to dist\AM-PM-<version>-x86_64.apk for emulator testing
powershell -ExecutionPolicy Bypass -File tool\release.ps1 -Emulator

# Keep older APKs in dist\ instead of deleting them after success
powershell -ExecutionPolicy Bypass -File tool\release.ps1 -KeepOld
```

What `tool/release.ps1` checks and does:
1. Reads `versionName+versionCode` from `pubspec.yaml`, confirms `kAppVersion` in `lib/cores/constants/app_version.dart` matches it, confirms `lib/features/about/whats_new.dart` has a non-empty entry for `versionName`, and confirms the version headers in `docs/ARCHITECTURE.md`, `docs/DEVELOPMENT.md`, `docs/TEST_REPORT.md`, and `README.md` mention `versionName`.
2. Locates the newest `build-tools` folder under `ANDROID_HOME` or `ANDROID_SDK_ROOT` (`apksigner.bat` and `aapt2.exe`) and checks `android/key.properties` exists (never reads or prints passwords, key contents, or keystore paths; Gradle enforces signing).
3. Runs `flutter analyze` (stops on any error, warning, or info — expects `0` issues) and `flutter test`.
4. Runs `flutter build apk --release --split-per-abi`.
5. Verifies `package` (`com.example.am_pm`), `versionName`, and `versionCode` (`+2000` for `arm64-v8a`, `+4000` for `x86_64`) with `aapt2 dump badging`, and verifies the signing certificate SHA-256 matches `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026` with `apksigner`.
6. Verifies `aapt2 dump permissions` matches the exact 6 expected permissions (`INTERNET`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `USE_EXACT_ALARM`, `VIBRATE`, `com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`), copies the verified `arm64` APK (and `x86_64` with `-Emulator`) to `dist/AM-PM-<version>-<abi>.apk`, prints size, file SHA-256, and permissions, and removes older `dist/AM-PM-*.apk` files only after everything succeeds (unless `-KeepOld` is passed).

## Manual Build Signed Split-ABI Release APKs

From the project root:

```powershell
flutter clean
flutter pub get
flutter build apk --release --split-per-abi
```

Output APKs:

```text
build\app\outputs\flutter-apk\app-arm64-v8a-release.apk   # For arm64 phones
build\app\outputs\flutter-apk\app-x86_64-release.apk      # For x86_64 Android emulators (not kept in dist/ unless needed)
```

Copy the arm64 APK to `dist/` (git-ignored; replace `<version>` with the semantic version from `pubspec.yaml`). The `x86_64` build is for emulator testing, is produced by `flutter build apk --release --split-per-abi`, and is not kept in `dist/` unless needed:

```powershell
New-Item -ItemType Directory -Force -Path dist | Out-Null
Copy-Item build\app\outputs\flutter-apk\app-arm64-v8a-release.apk dist\AM-PM-<version>-arm64.apk
```

## Verify Signature

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.1.0\apksigner.bat" verify --print-certs dist\AM-PM-<version>-arm64.apk
```

Confirm the SHA-256 certificate digest matches `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026`.

## Install on an Android Phone or Emulator

Install or upgrade over an existing release build signed with the same key (preserves Hive data):

```powershell
# Arm64 phone
adb install -r dist\AM-PM-<version>-arm64.apk

# x86_64 emulator (straight from build output; or dist\AM-PM-<version>-x86_64.apk when built with -Emulator)
adb install -r build\app\outputs\flutter-apk\app-x86_64-release.apk
```

If switching from a debug build to a release build (different signing key), uninstall the debug app first:

```powershell
adb uninstall com.example.am_pm
adb install dist\AM-PM-<version>-arm64.apk
```
