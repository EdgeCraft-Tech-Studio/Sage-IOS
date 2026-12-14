# SAGE - fixes that can be made safely on the Windows PC.
#
# Run from the project folder (the one that contains pubspec.yaml):
#   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
#   .\tools\apply_windows_fixes.ps1 -BumpBuild
#
# What it does (each step is skipped when it is already done, so running it twice is safe):
#   1. lib/app.dart: the two kDebugMode lines -> showNativeDebug, plus the import.
#   2. ios/Flutter/SageIdentity.xcconfig: created from the bundle ID already in the Xcode project.
#   3. ios/Flutter/Debug.xcconfig and Release.xcconfig: include SageIdentity.xcconfig.
#   4. ios/Runner/Runner.entitlements: Family Controls + App Group.
#   5. -BumpBuild: pubspec version 1.0.0+N -> 1.0.0+(N+1).
# It never edits ios/Runner.xcodeproj/project.pbxproj (only Xcode on the Mac should do that).
# Every changed file is copied to a backup folder first; the folder is printed at the end.

param([switch]$BumpBuild)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$root = (Get-Location).Path
$backupDir = Join-Path $env:TEMP ('sage_backup_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$script:changed = 0

function Full([string]$rel) { return [System.IO.Path]::Combine($root, $rel) }
function ReadText([string]$rel) { return [System.IO.File]::ReadAllText((Full $rel), $utf8) }
function Backup([string]$rel) {
    if (Test-Path -LiteralPath (Full $rel)) {
        $dest = Join-Path $backupDir $rel
        New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent) | Out-Null
        Copy-Item -LiteralPath (Full $rel) -Destination $dest -Force
    }
}
function WriteText([string]$rel, [string]$text) {
    Backup $rel
    $dir = Split-Path (Full $rel) -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText((Full $rel), $text, $utf8)
    $script:changed++
}
function Done([string]$m) { Write-Host "[DONE] $m" -ForegroundColor Green }
function Skip([string]$m) { Write-Host "[SKIP] $m" -ForegroundColor Gray }
function Problem([string]$m) { Write-Host "[STOP] $m" -ForegroundColor Red }
function Note([string]$m) { Write-Host "       $m" -ForegroundColor Gray }

if (-not (Test-Path -LiteralPath (Full 'pubspec.yaml'))) {
    Problem 'pubspec.yaml not found. cd to the project folder first.'
    exit 1
}

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== 1. lib/app.dart ===' -ForegroundColor Cyan
$appRel = 'lib/app.dart'
$t = ReadText $appRel
$orig = $t
$nl = "`n"; if ($t.Contains("`r`n")) { $nl = "`r`n" }

$t = [regex]::Replace($t, 'kDebugMode(\s*\?\s*_DebugHandleOverlay)', 'showNativeDebug$1')
$t = [regex]::Replace($t, 'if\s*\(\s*kDebugMode\s*\)(\s*page\(\s*Routes\.nativeDebug)', 'if (showNativeDebug)$1')

$handleOk = $t -match 'showNativeDebug\s*\?\s*_DebugHandleOverlay'
$routeOk = $t -match 'if\s*\(\s*showNativeDebug\s*\)\s*page\(\s*Routes\.nativeDebug'

if ($handleOk -and $routeOk) {
    if ($t -notmatch "package:sage/core/native/native_contract\.dart") {
        $firstImport = [regex]'(?m)^import '
        $t = $firstImport.Replace($t, "import 'package:sage/core/native/native_contract.dart';" + $nl + 'import ', 1)
    }
    # Remove "import 'package:flutter/foundation.dart' show kDebugMode;" when nothing else uses kDebugMode.
    $uses = ([regex]::Matches($t, '\bkDebugMode\b')).Count
    $onlyImport = [regex]"(?m)^import\s+'package:flutter/foundation\.dart'\s+show\s+kDebugMode\s*;\r?\n"
    if ($uses -eq 1 -and $onlyImport.IsMatch($t)) { $t = $onlyImport.Replace($t, '', 1) }

    if ($t -ne $orig) { WriteText $appRel $t; Done 'app.dart now uses showNativeDebug for the debug handle and the debug route' }
    else { Skip 'app.dart was already correct' }
} else {
    Problem 'could not find the two debug lines in lib/app.dart. app.dart was NOT changed. Send me lib/app.dart.'
}

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== 2. Bundle ID from the Xcode project ===' -ForegroundColor Cyan
$pbxText = ReadText 'ios/Runner.xcodeproj/project.pbxproj'
$ids = @([regex]::Matches($pbxText, 'PRODUCT_BUNDLE_IDENTIFIER = "?([^";]+)"?;') |
    ForEach-Object { $_.Groups[1].Value.Trim() } |
    Where-Object { $_ -notmatch 'RunnerTests$' -and $_ -notmatch 'SharedTests$' -and $_ -notmatch '\$\(' })
$unique = @($ids | Sort-Object -Unique)
if ($unique.Count -ne 1) {
    Problem "expected exactly one Runner bundle ID in project.pbxproj, found: $($unique -join ', ')"
    Note 'Nothing below was created. Tell me the bundle ID registered in the Apple Developer portal.'
    exit 1
}
$bundle = $unique[0]
$group = "group.$bundle"
if ($group -notmatch '^group\.[A-Za-z0-9][A-Za-z0-9.-]*[A-Za-z0-9]$' -or $group.Length -gt 128) {
    Problem "the App Group id '$group' is not valid"
    exit 1
}
Done "Runner bundle ID: $bundle"
Note "App Group id will be: $group  (must be registered in the Apple Developer portal, see the Mac steps)"
$team = [regex]::Match($pbxText, 'DEVELOPMENT_TEAM = "?([A-Z0-9]{10})"?;')
if ($team.Success) { Note "Team ID in the project: $($team.Groups[1].Value)" }

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== 3. ios/Flutter/SageIdentity.xcconfig ===' -ForegroundColor Cyan
$idRel = 'ios/Flutter/SageIdentity.xcconfig'
if (Test-Path -LiteralPath (Full $idRel)) {
    Skip "SageIdentity.xcconfig already exists; not changed. Check that SAGE_BUNDLE_BASE in it is $bundle"
} else {
    $lines = @(
        '// SageIdentity.xcconfig - SAGE''s Apple identity. No secrets. Included by Debug.xcconfig and Release.xcconfig.',
        '// SAGE_BUNDLE_BASE must equal the Runner bundle ID registered in the Apple Developer portal.',
        '// SAGE_APP_GROUP_ID must be registered in the portal (Identifiers > App Groups) and enabled on every App ID.',
        '// If you change the group, also change ios/Runner/Runner.entitlements.',
        '',
        "SAGE_BUNDLE_BASE = $bundle",
        'SAGE_APP_GROUP_ID = group.$(SAGE_BUNDLE_BASE)',
        '',
        '// Future extension bundle IDs (Task 4). Not used yet.',
        'SAGE_BUNDLE_ID_MONITOR = $(SAGE_BUNDLE_BASE).monitor',
        'SAGE_BUNDLE_ID_SHIELDCONFIG = $(SAGE_BUNDLE_BASE).shieldconfig',
        'SAGE_BUNDLE_ID_SHIELDACTION = $(SAGE_BUNDLE_BASE).shieldaction',
        'SAGE_BUNDLE_ID_REPORT = $(SAGE_BUNDLE_BASE).report',
        '',
        '// Runner only (these xcconfig files are the Runner target''s base configuration).',
        '// A value set directly on the Runner target in Xcode overrides these lines.',
        'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements',
        'IPHONEOS_DEPLOYMENT_TARGET = 18.4',
        ''
    )
    WriteText $idRel ($lines -join "`n")
    Done "created $idRel"
}

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== 4. Include SageIdentity.xcconfig ===' -ForegroundColor Cyan
foreach ($cfg in @('ios/Flutter/Debug.xcconfig', 'ios/Flutter/Release.xcconfig', 'ios/Flutter/Profile.xcconfig')) {
    if (-not (Test-Path -LiteralPath (Full $cfg))) { continue }
    $c = ReadText $cfg
    if ($c -match 'SageIdentity\.xcconfig') { Skip "$cfg already includes it"; continue }
    if ($c.Length -gt 0 -and -not $c.EndsWith("`n")) { $c += "`n" }
    $c += '#include "SageIdentity.xcconfig"' + "`n"
    WriteText $cfg $c
    Done "$cfg now includes SageIdentity.xcconfig"
}

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== 5. ios/Runner/Runner.entitlements ===' -ForegroundColor Cyan
$entRel = 'ios/Runner/Runner.entitlements'
if (Test-Path -LiteralPath (Full $entRel)) {
    Skip 'Runner.entitlements already exists; not changed'
} else {
    $ent = @(
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">',
        '<plist version="1.0">',
        '<dict>',
        '	<key>com.apple.developer.family-controls</key>',
        '	<true/>',
        '	<key>com.apple.security.application-groups</key>',
        '	<array>',
        "		<string>$group</string>",
        '	</array>',
        '</dict>',
        '</plist>',
        ''
    )
    WriteText $entRel ($ent -join "`n")
    Done "created $entRel (Family Controls + $group)"
}

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== 6. Build number ===' -ForegroundColor Cyan
$pub = ReadText 'pubspec.yaml'
$vm = [regex]::Match($pub, '(?m)^version:[ \t]*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)')
if (-not $vm.Success) {
    Note 'could not read "version: x.y.z+N" from pubspec.yaml; change the build number by hand'
} elseif ($BumpBuild) {
    $next = [int]$vm.Groups[2].Value + 1
    $newLine = "version: $($vm.Groups[1].Value)+$next"
    $pub = $pub.Substring(0, $vm.Index) + $newLine + $pub.Substring($vm.Index + $vm.Length)
    WriteText 'pubspec.yaml' $pub
    Done "pubspec version is now $($vm.Groups[1].Value)+$next"
} else {
    Note "pubspec version is $($vm.Groups[1].Value)+$($vm.Groups[2].Value). Run again with -BumpBuild to raise it before the next TestFlight upload."
}

# ---------------------------------------------------------------------------------------------------
Write-Host ''; Write-Host '=== Result ===' -ForegroundColor Cyan
if ($script:changed -gt 0) { Write-Host "$($script:changed) file(s) changed. Backups of the old versions: $backupDir" }
else { Write-Host 'Nothing needed changing.' }
Write-Host 'Next: run .\tools\check_before_push.ps1'
