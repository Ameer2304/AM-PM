<#
.SYNOPSIS
  Local release build and verification for AM/PM (Windows PowerShell 5.1+).

.DESCRIPTION
  Reads the version from pubspec.yaml, runs flutter analyze and flutter test,
  builds signed split-per-ABI release APKs, verifies version and signing
  certificate, copies the arm64 APK to dist/ and prints a summary.
  Signing comes from android/key.properties through Gradle; this script never
  reads or prints passwords, key contents or the keystore path.
  It changes no tracked file. See docs/RELEASE.md.

.PARAMETER KeepOld
  Keep older APKs in dist/ (default: delete them after a fully successful run).

.PARAMETER Emulator
  Also copy the x86_64 APK to dist/AM-PM-<version>-x86_64.apk.
#>
[CmdletBinding()]
param(
  [switch]$KeepOld,
  [switch]$Emulator
)

$ErrorActionPreference = 'Stop'

# Release signing certificate (SHA-256, lower-case hex). Change only if the keystore is ever replaced.
$ExpectedCertSha256 = '0e8ae4ccdbbe40ad7f6d67eeb8923c0b4d173068a1b91fa8a39ca3f1ef999026'
$PackageName = 'com.example.am_pm'
# flutter build --split-per-abi adds an ABI offset to versionCode (arm64-v8a +2000, x86_64 +4000).
$AbiCodeOffset = @{ 'arm64' = 2000; 'x86_64' = 4000 }
# Exact expected release APK permission set (previous 5 + INTERNET for optional online lookup).
$ExpectedPermissions = @(
  'android.permission.INTERNET',
  'android.permission.POST_NOTIFICATIONS',
  'android.permission.RECEIVE_BOOT_COMPLETED',
  'android.permission.USE_EXACT_ALARM',
  'android.permission.VIBRATE',
  'com.example.am_pm.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'
) | Sort-Object

function Step([string]$Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }

# Runs a native command, returns exit code and output lines. stderr is merged without
# tripping $ErrorActionPreference = 'Stop' (Windows PowerShell 5.1 turns stderr into errors).
function Invoke-Capture([string]$Exe, [string[]]$Arguments) {
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try { $lines = @(& $Exe @Arguments 2>&1 | ForEach-Object { "$_" }) }
  finally { $ErrorActionPreference = $prev }
  return [pscustomobject]@{ Code = $LASTEXITCODE; Lines = $lines }
}

function Find-BuildTool([string]$Sdk) {
  $dirs = @(Get-ChildItem -Path (Join-Path $Sdk 'build-tools') -Directory -ErrorAction SilentlyContinue)
  $sorted = $dirs | Sort-Object -Descending -Property @{ Expression = {
    try { [version]($_.Name -replace '-.*$', '') } catch { [version]'0.0' }
  } }
  foreach ($dir in $sorted) {
    $signer = Join-Path $dir.FullName 'apksigner.bat'
    $aapt2 = Join-Path $dir.FullName 'aapt2.exe'
    if ((Test-Path $signer) -and (Test-Path $aapt2)) {
      return [pscustomobject]@{ ApkSigner = $signer; Aapt2 = $aapt2; Version = $dir.Name }
    }
  }
  throw "apksigner/aapt2 not found. Install Android SDK build-tools and set ANDROID_HOME (or ANDROID_SDK_ROOT)."
}

# Verifies versionName/versionCode and the signing certificate of one APK.
function Test-Apk([string]$Apk, $Tools, [string]$VersionName, [string]$VersionCode, [int]$CodeOffset) {
  $badging = Invoke-Capture $Tools.Aapt2 @('dump', 'badging', $Apk)
  if ($badging.Code -ne 0) { throw "aapt2 dump badging failed for $(Split-Path -Leaf $Apk)." }
  $pkgLine = $badging.Lines | Where-Object { $_ -like 'package:*' } | Select-Object -First 1
  # \s before versionName/versionCode: badging also has platformBuildVersionName='...'.
  if ($pkgLine -notmatch "name='([^']+)'\s+versionCode='([^']+)'\s+versionName='([^']+)'") {
    throw "Could not read package info from $(Split-Path -Leaf $Apk)."
  }
  $expectedCode = [string]([int]$VersionCode + $CodeOffset)
  if ($Matches[1] -ne $PackageName) { throw "Package is '$($Matches[1])', expected '$PackageName'." }
  if ($Matches[3] -ne $VersionName -or $Matches[2] -ne $expectedCode) {
    throw "APK is versionName $($Matches[3]) / versionCode $($Matches[2]); pubspec.yaml expects $VersionName / $expectedCode ($VersionName+$VersionCode plus ABI offset $CodeOffset)."
  }

  $sig = Invoke-Capture $Tools.ApkSigner @('verify', '--print-certs', $Apk)
  if ($sig.Code -ne 0) { throw "apksigner verify failed for $(Split-Path -Leaf $Apk)." }
  $digestLine = $sig.Lines | Where-Object { $_ -match 'Signer #1 certificate SHA-256 digest:' } | Select-Object -First 1
  if (-not $digestLine) { throw 'No signer certificate digest reported by apksigner.' }
  $digest = ($digestLine -split ':')[-1].Trim().ToLower()
  if ($digest -ne $ExpectedCertSha256) {
    throw "Signing certificate SHA-256 is $digest, expected $ExpectedCertSha256. Wrong keystore? Nothing was copied to dist/."
  }
}

function Copy-Verified([string]$Source, [string]$Dest) {
  Copy-Item -LiteralPath $Source -Destination $Dest -Force
  $item = Get-Item -LiteralPath $Dest
  Write-Host ("  {0}  {1:N0} bytes  SHA-256 {2}" -f $item.Name, $item.Length, (Get-FileHash -Algorithm SHA256 -LiteralPath $Dest).Hash.ToLower())
}

try {
  $root = Split-Path -Parent $PSScriptRoot
  Set-Location $root

  Step 'Version'
  $versionMatch = Select-String -Path 'pubspec.yaml' -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$' | Select-Object -First 1
  if (-not $versionMatch) { throw 'Could not read "version: x.y.z+n" from pubspec.yaml.' }
  $versionName = $versionMatch.Matches[0].Groups[1].Value
  $versionCode = $versionMatch.Matches[0].Groups[2].Value
  $fullVersion = "$versionName+$versionCode"
  Write-Host "  pubspec.yaml: $fullVersion"

  $appVersionFile = 'lib/cores/constants/app_version.dart'
  if (-not (Test-Path $appVersionFile)) {
    throw "Missing $appVersionFile defining kAppVersion."
  }
  $kAppMatch = Select-String -Path $appVersionFile -Pattern "const\s+String\s+kAppVersion\s*=\s*'([^']+)'"
  if (-not $kAppMatch) {
    throw "Could not read kAppVersion from $appVersionFile."
  }
  $kAppVersion = $kAppMatch.Matches[0].Groups[1].Value
  if ($kAppVersion -ne $fullVersion) {
    throw "kAppVersion ($kAppVersion) in $appVersionFile does not match pubspec.yaml ($fullVersion)."
  }
  Write-Host "  kAppVersion : $kAppVersion"

  $whatsNewFile = 'lib/features/about/whats_new.dart'
  if (-not (Test-Path $whatsNewFile)) {
    throw "Missing $whatsNewFile defining kWhatsNewByVersion."
  }
  $whatsNewRaw = Get-Content -LiteralPath $whatsNewFile -Raw
  $escapedSemver = [regex]::Escape($versionName)
  $escapedFull = [regex]::Escape($fullVersion)
  $entryPattern = "(?s)['""](?:$escapedSemver|$escapedFull)['""]\s*:\s*\[([^\]]*)\]"
  $entryMatch = [regex]::Match($whatsNewRaw, $entryPattern)
  if (-not $entryMatch.Success -or ($entryMatch.Groups[1].Value -notmatch "['""][^'""]+['""]")) {
    throw "$whatsNewFile has no What's New entry for version $versionName (from pubspec.yaml $fullVersion)."
  }
  Write-Host "  whats_new   : entry found for $versionName"

  $docHeaderFiles = @(
    'docs/ARCHITECTURE.md',
    'docs/DEVELOPMENT.md',
    'docs/TEST_REPORT.md',
    'README.md'
  )
  $staleDocs = @()
  foreach ($doc in $docHeaderFiles) {
    if (-not (Test-Path $doc)) {
      throw "Missing required doc file: $doc"
    }
    $headerText = (Get-Content -LiteralPath $doc -TotalCount 10) -join "`n"
    if ($headerText -notmatch [regex]::Escape($versionName)) {
      $staleDocs += $doc
    }
  }
  if ($staleDocs.Count -gt 0) {
    throw "Doc header(s) do not mention version $versionName (from pubspec.yaml $fullVersion): $($staleDocs -join ', ')."
  }
  Write-Host "  docs headers: $($docHeaderFiles -join ', ') match $versionName"

  Step 'Tooling'
  $sdk = $env:ANDROID_HOME
  if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
  if (-not $sdk -or -not (Test-Path $sdk)) { throw 'Set ANDROID_HOME (or ANDROID_SDK_ROOT) to your Android SDK folder.' }
  $tools = Find-BuildTool $sdk
  Write-Host "  build-tools $($tools.Version)"
  if (-not (Test-Path 'android/key.properties')) {
    throw 'Missing android/key.properties required for release builds. Copy android/key.properties.example to android/key.properties and fill in your keystore settings. See docs/RELEASE.md.'
  }

  $gitBefore = $null
  if (Get-Command git -ErrorAction SilentlyContinue) {
    $gitBefore = (Invoke-Capture 'git' @('status', '--porcelain', '--untracked-files=no')).Lines -join "`n"
  }

  Step 'flutter analyze'
  $analyze = Invoke-Capture 'flutter' @('analyze')
  $issues = @($analyze.Lines | Where-Object { $_ -match '^\s+(info|warning|error)\s+-\s' })
  if ($analyze.Code -ne 0 -or $issues.Count -gt 0) {
    $analyze.Lines | ForEach-Object { Write-Host "  $_" }
    throw "flutter analyze failed with $($issues.Count) issue(s)."
  }
  Write-Host '  OK: 0 analyzer issues'

  Step 'flutter test'
  $test = Invoke-Capture 'flutter' @('test')
  $last = $test.Lines | Where-Object { $_ -match '\+\d+' } | Select-Object -Last 1
  if ($test.Code -ne 0) {
    $test.Lines | Select-Object -Last 40 | ForEach-Object { Write-Host "  $_" }
    throw 'flutter test failed.'
  }
  $count = if ($last -match '\+(\d+)') { $Matches[1] } else { '?' }
  Write-Host "  OK: $count tests passed"

  Step 'flutter build apk --release --split-per-abi'
  & flutter build apk --release --split-per-abi
  if ($LASTEXITCODE -ne 0) { throw 'flutter build failed (see output above; signing problems are described in docs/RELEASE.md).' }

  Step 'Verify APKs'
  $outDir = Join-Path $root 'build/app/outputs/flutter-apk'
  $arm64 = Join-Path $outDir 'app-arm64-v8a-release.apk'
  $x64 = Join-Path $outDir 'app-x86_64-release.apk'
  $apks = @(@{ Path = $arm64; Offset = $AbiCodeOffset['arm64'] })
  if ($Emulator) { $apks += @{ Path = $x64; Offset = $AbiCodeOffset['x86_64'] } }
  foreach ($apk in $apks) {
    $name = Split-Path -Leaf $apk.Path
    if (-not (Test-Path $apk.Path)) { throw "Missing build output: $name" }
    Test-Apk $apk.Path $tools $versionName $versionCode $apk.Offset
    Write-Host "  OK: $name is versionName $versionName, versionCode $([int]$versionCode + $apk.Offset), signed by the expected certificate"
  }

  Step 'Copy to dist/'
  New-Item -ItemType Directory -Force -Path 'dist' | Out-Null
  $distArm64 = Join-Path 'dist' "AM-PM-$versionName-arm64.apk"
  Copy-Verified $arm64 $distArm64
  if ($Emulator) { Copy-Verified $x64 (Join-Path 'dist' "AM-PM-$versionName-x86_64.apk") }

  Step 'Permissions (aapt2 dump permissions)'
  $permCheckApks = @($distArm64)
  if ($Emulator) { $permCheckApks += (Join-Path 'dist' "AM-PM-$versionName-x86_64.apk") }
  foreach ($apkToCheck in $permCheckApks) {
    $apkLeaf = Split-Path -Leaf $apkToCheck
    $perms = Invoke-Capture $tools.Aapt2 @('dump', 'permissions', $apkToCheck)
    if ($perms.Code -ne 0) { throw "aapt2 dump permissions failed for $apkLeaf." }
    $foundPerms = @(
      $perms.Lines |
        ForEach-Object {
          if ($_ -match "^uses-permission[^:]*:\s*name='([^']+)'") { $Matches[1] }
        } |
        Sort-Object -Unique
    )
    if ($apkToCheck -eq $distArm64) {
      $foundPerms | ForEach-Object { Write-Host "  uses-permission: name='$_'" }
    }
    $missing = @($ExpectedPermissions | Where-Object { $foundPerms -notcontains $_ })
    $extra = @($foundPerms | Where-Object { $ExpectedPermissions -notcontains $_ })
    if ($missing.Count -gt 0 -or $extra.Count -gt 0 -or $foundPerms.Count -ne $ExpectedPermissions.Count) {
      throw "Permission mismatch in $apkLeaf (expected $($ExpectedPermissions.Count), found $($foundPerms.Count)). Missing: [$($missing -join ', ')], Extra: [$($extra -join ', ')]."
    }
  }
  Write-Host "  OK: exact $($ExpectedPermissions.Count) expected permissions verified"

  if (-not $KeepOld) {
    $old = @(Get-ChildItem -Path 'dist' -Filter 'AM-PM-*.apk' | Where-Object { $_.Name -notlike "AM-PM-$versionName-*" })
    foreach ($file in $old) { Remove-Item -LiteralPath $file.FullName; Write-Host "  removed old $($file.Name)" }
  }

  if ($null -ne $gitBefore) {
    $gitAfter = (Invoke-Capture 'git' @('status', '--porcelain', '--untracked-files=no')).Lines -join "`n"
    if ($gitAfter -ne $gitBefore) { Write-Warning 'The run changed tracked files. Check git status.' }
  }

  Step 'Done'
  $dist = Get-Item $distArm64
  Write-Host ("  Version : {0}+{1}" -f $versionName, $versionCode)
  Write-Host ("  APK     : dist/{0}" -f $dist.Name)
  Write-Host ("  Size    : {0:N0} bytes" -f $dist.Length)
  Write-Host ("  SHA-256 : {0}" -f (Get-FileHash -Algorithm SHA256 -LiteralPath $distArm64).Hash.ToLower())
}
catch {
  Write-Host "`nRELEASE FAILED: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
