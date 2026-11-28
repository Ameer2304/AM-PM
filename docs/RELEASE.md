# AM/PM Release Build Guide

## Keystore Location

The personal release signing keystore is stored outside the repository at:

```text
C:\Users\ameer\keystores\am_pm.jks
```

- Algorithm: RSA 2048-bit
- Validity: 10,000 days
- Key alias: `am_pm`

Keep a secure backup of this `.jks` file and its passwords. Future updates installed over an existing release build must be signed with the same key.

## Local Signing Configuration (`android/key.properties`)

Create `android/key.properties` (git-ignored, never committed) with the following fields:

```properties
storePassword=<your-keystore-password>
keyPassword=<your-key-password>
keyAlias=am_pm
storeFile=C:/Users/ameer/keystores/am_pm.jks
```

## Build the Signed Release APK

From the project root:

```powershell
flutter clean
flutter pub get
flutter build apk --release
```

Output APK:

```text
build\app\outputs\flutter-apk\app-release.apk
```

Copy to `dist/` (git-ignored) if desired:

```powershell
New-Item -ItemType Directory -Force -Path dist | Out-Null
Copy-Item build\app\outputs\flutter-apk\app-release.apk dist\AM-PM-1.0.0.apk
```

## Install on an Android Device or Emulator

```powershell
adb install dist\AM-PM-1.0.0.apk
```

If switching from a debug build to a release build (different signing key), uninstall the debug app first:

```powershell
adb uninstall com.example.am_pm
adb install dist\AM-PM-1.0.0.apk
```
