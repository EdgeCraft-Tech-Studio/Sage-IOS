# SAGE - checks to run on the Windows PC BEFORE git push.
#
# Run from the project folder (the one that contains pubspec.yaml):
#   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
#   .\tools\check_before_push.ps1
# Faster run without the Flutter tests:
#   .\tools\check_before_push.ps1 -SkipTests
#
# What it can check on Windows: Dart analysis and tests, required files, safety switches, and that the
# Xcode project knows about every Swift file. What it CANNOT do: compile or run Swift. Only the Mac can.
# Works in Windows PowerShell 5.1 and PowerShell 7.

param([switch]$SkipTests)

$ErrorActionPreference = 'Continue'
$script:fails = 0
$script:warns = 0
$script:mac = 0

function Pass([string]$m) { Write-Host "[PASS] $m" -ForegroundColor Green }
function Fail([string]$m) { Write-Host "[FAIL] $m" -ForegroundColor Red; $script:fails++ }
function Warn([string]$m) { Write-Host "[WARN] $m" -ForegroundColor Yellow; $script:warns++ }
function MacTodo([string]$m) { Write-Host "[MAC]  $m" -ForegroundColor Magenta; $script:mac++ }
function Info([string]$m) { Write-Host "       $m" -ForegroundColor Gray }
function Section([string]$m) { Write-Host ''; Write-Host "=== $m ===" -ForegroundColor Cyan }

# True when the file exists and contains the regex pattern.
function FileHas([string]$path, [string]$pattern) {
    if (-not (Test-Path -LiteralPath $path)) { return $false }
    $text = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $path).Path)
    return [regex]::IsMatch($text, $pattern, [System.Text.RegularExpressions.RegexOptions]::Multiline)
}

# ---------------------------------------------------------------------------------------------------
Section '0. Project folder'
if (-not (Test-Path -LiteralPath 'pubspec.yaml')) {
    Write-Host '[FAIL] pubspec.yaml not found. Run this script from the project folder (cd to it first).' -ForegroundColor Red
    exit 1
}
if (FileHas 'pubspec.yaml' '^name:\s*sage\s*$') { Pass 'pubspec.yaml found, package name is sage' } else { Fail 'pubspec.yaml is not the sage package' }
$versionLine = Select-String -LiteralPath 'pubspec.yaml' -Pattern '^version:\s*(\S+)' | Select-Object -First 1
if ($versionLine) {
    Info "pubspec version: $($versionLine.Matches[0].Groups[1].Value)  (the number after + must be higher than the last TestFlight upload)"
}

# ---------------------------------------------------------------------------------------------------
Section '1. Required files'
$required = @(
    'lib/core/native/native_contract.dart',
    'lib/core/native/screentime_channel.dart',
    'lib/core/native/models/native_results.dart',
    'lib/core/native/models/rules.dart',
    'lib/features/debug/native_debug_screen.dart',
    'lib/app.dart',
    'lib/utils/constants/sage_constants.dart',
    'test/native/screentime_channel_test.dart',
    'test/native/rules_test.dart',
    'ios/Runner/Info.plist',
    'ios/Runner/Bridge/BridgeContract.swift',
    'ios/Runner/Bridge/ScreenTimeBridge.swift',
    'ios/Runner/Bridge/StorageBridge.swift',
    'ios/Runner/Shared/AppGroup.swift',
    'ios/Runner/Shared/EventLog.swift',
    'ios/Runner/Shared/LadderStore.swift',
    'ios/Runner/Shared/RoughUsage.swift',
    'ios/Runner/Shared/StrictInput.swift',
    'ios/SharedTests/StrictInputTests.swift',
    'ios/Runner/Shared/AppLabels.swift',
    'ios/SharedTests/AppLabelsTests.swift',
    'ios/Runner/Selection/SageSelection.swift',
    'ios/Runner/Selection/AppSetupFlow.swift',
    'ios/Runner/Selection/AppSetupPresenter.swift',
    'ios/Runner/Bridge/SelectionBridge.swift',
    'ios/Runner/Selection/PickedAppsViewFactory.swift',
    'lib/core/native/models/app_selection.dart',
    'lib/features/apps/app_setup.dart',
    'test/native/app_selection_test.dart',
    'lib/data/repositories/app_labels_repository.dart',
    'lib/features/apps/app_selection_controller.dart',
    'test/apps/app_selection_controller_test.dart',
    'supabase/step3_app_labels.sql',
    'ios/Runner.xcodeproj/project.pbxproj'
)
$missing = @($required | Where-Object { -not (Test-Path -LiteralPath $_) })
if ($missing.Count -eq 0) { Pass "all $($required.Count) required files are present" } else { foreach ($f in $missing) { Fail "missing file: $f" } }

# ---------------------------------------------------------------------------------------------------
Section '2. Safety switches and secrets'
if (FileHas 'lib/utils/constants/sage_constants.dart' 'kNativeEnabled\s*=\s*false') { Pass 'kNativeEnabled is false' } else { Fail 'kNativeEnabled is not false in lib/utils/constants/sage_constants.dart' }

if (FileHas 'lib/core/native/native_contract.dart' "bool\.fromEnvironment\('SAGE_TEST_BUILD'\)") { Pass 'test-build flag (SAGE_TEST_BUILD) is defined' } else { Fail 'native_contract.dart has no SAGE_TEST_BUILD flag (use the v3 file)' }

if (FileHas 'lib/app.dart' 'showNativeDebug\s*\?\s*_DebugHandleOverlay') { Pass 'app.dart: debug handle uses showNativeDebug' } else { Fail 'app.dart: change  kDebugMode ? _DebugHandleOverlay  to  showNativeDebug ? _DebugHandleOverlay' }
if (FileHas 'lib/app.dart' 'if\s*\(\s*showNativeDebug\s*\)\s*page\(\s*Routes\.nativeDebug') { Pass 'app.dart: debug route uses showNativeDebug' } else { Fail 'app.dart: change  if (kDebugMode) page(Routes.nativeDebug  to  if (showNativeDebug) page(Routes.nativeDebug' }

# Secrets: only the Supabase URL and publishable key may be in the app.
$secretHits = Get-ChildItem -Path 'lib', 'ios/Runner', 'ios/Flutter' -Recurse -File -Include '*.dart', '*.swift', '*.plist', '*.xcconfig', '*.json' -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch 'ephemeral' } |
    Select-String -Pattern 'sk-[A-Za-z0-9_\-]{20,}', 'sb_secret_', 'service_role', 'OPENAI_API_KEY'
if (-not $secretHits) { Pass 'no secret-looking text found in lib/ and ios/' } else {
    Warn 'secret-looking text found. Check each line: a comment is fine, a real key is NOT.'
    foreach ($h in $secretHits) { Info "$($h.Path):$($h.LineNumber)" }
}

# ---------------------------------------------------------------------------------------------------
Section '3. iOS project (Swift cannot be compiled on Windows; these catch the usual build breakers)'
$pbx = 'ios/Runner.xcodeproj/project.pbxproj'

# 3a. Every Swift file must be listed in the Xcode project, or Xcode does not compile it.
# Xcode 16 can add a whole folder ("synchronized folder"); then file names are not listed one by one.
$pbxText = ''
if (Test-Path -LiteralPath $pbx) { $pbxText = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $pbx).Path) }
$syncFolders = @([regex]::Matches($pbxText, '(?s)isa = PBXFileSystemSynchronizedRootGroup;.*?path = "?([^";]+)"?;') | ForEach-Object { $_.Groups[1].Value })
if ($syncFolders.Count -gt 0) { Info "Xcode folders added as a whole: $($syncFolders -join ', ')" }
$swiftFiles = Get-ChildItem -Path 'ios/Runner', 'ios/SharedTests' -Recurse -File -Filter '*.swift' -ErrorAction SilentlyContinue
$notInProject = @()
foreach ($f in $swiftFiles) {
    $listed = $pbxText.Contains($f.Name)
    $inSyncFolder = $syncFolders -contains $f.Directory.Name
    if (-not ($listed -or $inSyncFolder)) { $notInProject += (Resolve-Path -LiteralPath $f.FullName -Relative) }
}
if ($notInProject.Count -eq 0) { Pass "all $($swiftFiles.Count) Swift files are listed in the Xcode project" } else {
    MacTodo "$($notInProject.Count) Swift files are NOT in the Xcode project, so Xcode does not compile them (the app runs without them):"
    foreach ($n in $notInProject) { Info $n }
    Info 'Push first; the Mac adds them (Mac step 3). Until then the app runs without native code.'
}

# 3b. The Swift test target.
if (FileHas $pbx 'SharedTests') { Pass 'a SharedTests entry exists in the Xcode project' } else { MacTodo 'no SharedTests target in the Xcode project yet: the Swift unit tests cannot run until it is created on the Mac' }

# 3b2. The app must start the bridges, or no native code ever runs.
$starters = Get-ChildItem -Path 'ios/Runner' -File -Filter '*Delegate.swift' -ErrorAction SilentlyContinue | Select-String -Pattern 'BridgeRegistry|ScreenTimeBridge\('
if ($starters) { foreach ($st in $starters) { Pass "bridges are started in $(Split-Path $st.Path -Leaf):$($st.LineNumber)" } }
else { Fail 'AppDelegate.swift / SceneDelegate.swift never start the bridges (no BridgeRegistry / ScreenTimeBridge call): native calls cannot work' }

# 3c. Same top-level type declared twice = build error.
$runnerSwift = Get-ChildItem -Path 'ios/Runner' -Recurse -File -Filter '*.swift' -ErrorAction SilentlyContinue
$decl = $runnerSwift | Select-String -Pattern '^(?:public |internal |final |open )*(?:class|struct|enum|protocol|actor|typealias)\s+([A-Za-z_][A-Za-z0-9_]*)' -CaseSensitive
$dupes = $decl | Group-Object { $_.Matches[0].Groups[1].Value } | Where-Object { $_.Count -gt 1 }
if (-not $dupes) { Pass 'no Swift type is declared twice in ios/Runner' } else {
    foreach ($d in $dupes) {
        Fail "Swift type declared more than once: $($d.Name)"
        foreach ($g in $d.Group) { Info "$($g.Path):$($g.LineNumber)" }
    }
}

# 3d. ScreenTimeBridge must forward storage calls and must not keep the old parser.
$stb = 'ios/Runner/Bridge/ScreenTimeBridge.swift'
if (FileHas $stb 'StorageBridge\.shared\.handles') { Pass 'ScreenTimeBridge forwards to StorageBridge' } else { Fail 'ScreenTimeBridge.swift does not forward to StorageBridge (use the v2/v3 full file)' }
if (FileHas $stb 'RulesInput|storageQueue|eventsAnswer') { Fail 'ScreenTimeBridge.swift still contains the old storage code (RulesInput / storageQueue / eventsAnswer)' } else { Pass 'old storage code removed from ScreenTimeBridge' }

# 3e. Names StorageBridge.swift and ScreenTimeBridge.swift rely on (Step 1 files I never saw).
$needs = @(
    @('ios/Runner/Bridge/BridgeValidation.swift', 'func hasNoArguments', 'BridgeValidation.hasNoArguments'),
    @('ios/Runner/Bridge/BridgeError.swift', 'case unsupportedEnvironment', 'BridgeError.unsupportedEnvironment'),
    @('ios/Runner/Bridge/BridgeError.swift', 'case invalidArgument', 'BridgeError.invalidArgument'),
    @('ios/Runner/Bridge/BridgeError.swift', 'case internalError', 'BridgeError.internalError'),
    @('ios/Runner/Bridge/BridgeContract.swift', 'static let getRules', 'BridgeContract.ScreenTimeMethod.getRules'),
    @('lib/core/native/native_contract.dart', "getRules = 'getRules'", 'Dart ScreenTimeMethods.getRules')
)
foreach ($n in $needs) {
    if (FileHas $n[0] $n[1]) { Pass "$($n[2]) exists" } else { Fail "$($n[2]) not found in $($n[0])" }
}
$bridgeDir = Get-ChildItem -Path 'ios/Runner/Bridge' -File -Filter '*.swift' -ErrorAction SilentlyContinue
$resultDecl = $bridgeDir | Select-String -Pattern '(class|struct)\s+BridgeResult\b'
if ($resultDecl) { Pass 'BridgeResult type exists' } else { Fail 'BridgeResult type not found in ios/Runner/Bridge' }
$failureMethod = $bridgeDir | Select-String -Pattern 'func failure\('
if ($failureMethod) { Pass 'BridgeResult.failure(...) exists' } else { Fail 'no func failure( found in ios/Runner/Bridge' }
foreach ($name in @('isSimulator', 'isFamilyControlsAvailable', 'currentStatus', 'requestAuthorization')) {
    if (FileHas 'ios/Runner/ScreenTime/AuthorizationService.swift' $name) { Pass "AuthorizationService.$name exists" } else { Fail "AuthorizationService.$name not found (ScreenTimeBridge.swift uses it)" }
}

# 3f. Shared files must stay Foundation-only (they will also go into the extensions).
$badImports = Get-ChildItem -Path 'ios/Runner/Shared' -File -Filter '*.swift' -ErrorAction SilentlyContinue |
    Select-String -Pattern '^\s*import\s+(Flutter|UIKit|SwiftUI)\b'
if (-not $badImports) { Pass 'Shared Swift files import no Flutter / UIKit / SwiftUI' } else { foreach ($b in $badImports) { Fail "forbidden import in Shared: $($b.Path):$($b.LineNumber)" } }

# 3g. App Group id: Info.plist uses a build variable that must be defined somewhere.
if (FileHas 'ios/Runner/Info.plist' '<key>SageAppGroup</key>') { Pass 'Info.plist has the SageAppGroup key' } else { Fail 'Info.plist has no SageAppGroup key' }
$groupDefined = $false
foreach ($cfg in @('ios/Flutter/SageIdentity.xcconfig', 'ios/Flutter/Debug.xcconfig', 'ios/Flutter/Release.xcconfig', $pbx)) {
    if (FileHas $cfg 'SAGE_APP_GROUP_ID\s*=\s*group\.') { $groupDefined = $true; Pass "SAGE_APP_GROUP_ID is defined in $cfg" }
}
if (-not $groupDefined) {
    Fail 'SAGE_APP_GROUP_ID is not defined in the repo (no ios/Flutter/SageIdentity.xcconfig?). The app would answer unsupportedEnvironment on every save.'
    Info 'Ask the Mac friend whether it exists only on his Mac; if so he must commit it.'
}
if (Test-Path -LiteralPath 'ios/Flutter/SageIdentity.xcconfig') {
    foreach ($cfg in @('ios/Flutter/Debug.xcconfig', 'ios/Flutter/Release.xcconfig')) {
        if (FileHas $cfg 'SageIdentity\.xcconfig') { Pass "$cfg includes SageIdentity.xcconfig" } else { Fail "$cfg does not #include SageIdentity.xcconfig" }
    }
}

# 3h. Entitlements: Family Controls + App Group must be in Runner's entitlements file.
$ent = Get-ChildItem -Path 'ios' -Recurse -File -Filter '*.entitlements' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch 'ephemeral' }
$entOk = $false
foreach ($e in $ent) {
    $hasFc = FileHas $e.FullName 'com\.apple\.developer\.family-controls'
    $hasAg = FileHas $e.FullName 'com\.apple\.security\.application-groups'
    if ($hasFc -and $hasAg) { $entOk = $true; Pass "entitlements file with Family Controls + App Group: $($e.Name)" }
}
if (-not $entOk) {
    Fail 'no .entitlements file with Family Controls AND App Groups is in the repo. Request auth and saving rules will fail on the iPhone.'
    Info 'Ask the Mac friend: Xcode > Runner target > Signing & Capabilities must show Family Controls and App Groups, then commit Runner/Runner.entitlements.'
}
$entSetting = @(Get-ChildItem -Path 'ios/Flutter' -File -Filter '*.xcconfig' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch 'ephemeral' } |
    Select-String -Pattern '^\s*CODE_SIGN_ENTITLEMENTS\s*=\s*(\S+)')
if (FileHas $pbx 'CODE_SIGN_ENTITLEMENTS') { Pass 'the Xcode project sets CODE_SIGN_ENTITLEMENTS' }
elseif ($entSetting.Count -gt 0) {
    $entPath = $entSetting[0].Matches[0].Groups[1].Value
    if (Test-Path -LiteralPath (Join-Path 'ios' $entPath)) { Pass "CODE_SIGN_ENTITLEMENTS = $entPath (from xcconfig) and the file exists" }
    else { Fail "CODE_SIGN_ENTITLEMENTS points to ios/$entPath, which does not exist" }
} else { Fail 'nothing sets CODE_SIGN_ENTITLEMENTS (run tools\apply_windows_fixes.ps1)' }

# The group in the entitlements must be the group the app looks for.
$baseLine = Select-String -LiteralPath 'ios/Flutter/SageIdentity.xcconfig' -Pattern '^\s*SAGE_BUNDLE_BASE\s*=\s*(\S+)' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($baseLine -and $entOk) {
    $expectGroup = 'group.' + $baseLine.Matches[0].Groups[1].Value
    $entMatch = $ent | Where-Object { FileHas $_.FullName ([regex]::Escape($expectGroup) + '<') }
    if ($entMatch) { Pass "entitlements App Group matches SageIdentity.xcconfig ($expectGroup)" }
    else { Fail "entitlements file does not list $expectGroup (the group the app will look for)" }
}

# 3i. Minimum iOS 18.4 everywhere.
$targets = Select-String -LiteralPath $pbx -Pattern 'IPHONEOS_DEPLOYMENT_TARGET = ([0-9.]+);' -AllMatches
$low = @()
foreach ($t in $targets) { foreach ($m in $t.Matches) {
    $v = [version]($m.Groups[1].Value + $(if ($m.Groups[1].Value -notmatch '\.') { '.0' } else { '' }))
    if ($v -lt [version]'18.4') { $low += $m.Groups[1].Value }
} }
if (-not $targets) { Warn 'no IPHONEOS_DEPLOYMENT_TARGET found in the Xcode project' }
elseif ($low.Count -eq 0) { Pass 'every IPHONEOS_DEPLOYMENT_TARGET is 18.4 or higher' }
else {
    MacTodo "the Xcode project has IPHONEOS_DEPLOYMENT_TARGET $(($low | Sort-Object -Unique) -join ', ')"
    if (FileHas 'ios/Flutter/SageIdentity.xcconfig' 'IPHONEOS_DEPLOYMENT_TARGET\s*=\s*18\.4') { Info 'SageIdentity.xcconfig asks for 18.4, but a value set on the Runner target in Xcode wins. On the Mac: Runner > General > Minimum Deployments must show 18.4.' }
    else { Info 'On the Mac: Runner > General > Minimum Deployments must show 18.4.' }
}

# ---------------------------------------------------------------------------------------------------
if ($SkipTests) {
    Section '4. Flutter (skipped by -SkipTests)'
} else {
    Section '4. Flutter'
    flutter --version
    flutter pub get
    if ($LASTEXITCODE -eq 0) { Pass 'flutter pub get' } else { Fail 'flutter pub get failed' }

    flutter analyze --no-fatal-infos
    if ($LASTEXITCODE -eq 0) { Pass 'flutter analyze: no errors or warnings' } else { Fail 'flutter analyze found errors or warnings (read the lines above)' }

    flutter test
    if ($LASTEXITCODE -eq 0) { Pass 'flutter test: all Dart tests passed' } else { Fail 'flutter test: some Dart tests failed (read the lines above)' }
}

# ---------------------------------------------------------------------------------------------------
Section '5. Git'
$changes = git status --short 2>$null
if ($LASTEXITCODE -ne 0) { Warn 'git status failed (is this a git repository?)' }
elseif ($changes) { Info 'files that will be committed:'; $changes | ForEach-Object { Info $_ } }
else { Info 'no uncommitted changes' }
$pbxChanged = git status --short -- 'ios/Runner.xcodeproj/project.pbxproj' 2>$null
if ($pbxChanged) {
    $realDiff = git diff --ignore-cr-at-eol --stat -- 'ios/Runner.xcodeproj/project.pbxproj' 2>$null
    if ($realDiff) {
        Warn 'project.pbxproj was changed on this PC. Only Xcode should change it. If you did not mean to, undo with:'
        Info 'git checkout -- ios/Runner.xcodeproj/project.pbxproj'
    } else {
        Warn 'project.pbxproj differs only in line endings. Undo with: git checkout -- ios/Runner.xcodeproj/project.pbxproj'
    }
}

# ---------------------------------------------------------------------------------------------------
Section 'Result'
Write-Host "FAIL: $script:fails   WARN: $script:warns   MAC: $script:mac"
if ($script:fails -eq 0) {
    Write-Host 'OK to push. Swift is still unchecked until the Mac builds it.' -ForegroundColor Green
    if ($script:mac -gt 0) { Write-Host "$($script:mac) [MAC] item(s) can only be done in Xcode after you push." -ForegroundColor Magenta }
    exit 0
} else {
    Write-Host 'Fix every FAIL line before pushing.' -ForegroundColor Red
    exit 1
}
