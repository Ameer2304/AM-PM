# AM/PM Release Build Guide

Current version in `pubspec.yaml`: **`1.1.0+3`** (personal Android sideload, no Play Store).

## Keystore Location

The personal release signing keystore is stored outside the repository at:

```text
C:\Users\ameer\keystores\am_pm.jks
```

- Algorithm: RSA 2048-bit
- Validity: 10,000 days
- Key alias: `am_pm`

Keep a secure backup of this `.jks` file and its passwords. Future updates installed over an existing release build must be signed with the same key. Never commit the keystore or `android/key.properties` to git.

## Local Signing Configuration (`android/key.properties`)

Create `android/key.properties` (git-ignored) with the following fields:

```properties
storePassword=<your-keystore-password>
keyPassword=<your-key-password>
keyAlias=am_pm
storeFile=C:/Users/ameer/keystores/am_pm.jks
```

## Build Signed Split-ABI Release APKs

From the project root:

```powershell
flutter clean
flutter pub get
flutter build apk --release --split-per-abi
```

Output APKs:

```text
build\app\outputs\flutter-apk\app-arm64-v8a-release.apk   # For arm64 phones (e.g. Galaxy S26 Ultra)
build\app\outputs\flutter-apk\app-x86_64-release.apk      # For x86_64 Android emulators
```

Copy to `dist/` (git-ignored):

```powershell
New-Item -ItemType Directory -Force -Path dist | Out-Null
Copy-Item build\app\outputs\flutter-apk\app-arm64-v8a-release.apk dist\AM-PM-1.1.0-arm64.apk
Copy-Item build\app\outputs\flutter-apk\app-x86_64-release.apk dist\AM-PM-1.1.0-x86_64.apk
```

## Verify Signature

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.1.0\apksigner.bat" verify --print-certs dist\AM-PM-1.1.0-arm64.apk
```

Confirm the SHA-256 certificate digest matches `0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026`.

## Install on an Android Phone or Emulator

Install or upgrade over an existing release build signed with the same key (preserves Hive data):

```powershell
# Arm64 phone
adb install -r dist\AM-PM-1.1.0-arm64.apk

# x86_64 emulator
adb install -r dist\AM-PM-1.1.0-x86_64.apk
```

If switching from a debug build to a release build (different signing key), uninstall the debug app first:

```powershell
adb uninstall com.example.am_pm
adb install dist\AM-PM-1.1.0-arm64.apk
```
