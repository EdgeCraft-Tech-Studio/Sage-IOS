```
Sage-IOS
├──android
│   ├──app
│   │   ├──src
│   │   │   ├──debug
│   │   │   │   └──AndroidManifest.xml
│   │   │   ├──main
│   │   │   │   ├──java
│   │   │   │   │   └──io
│   │   │   │   │   │   └──flutter
│   │   │   │   │   │   │   └──plugins
│   │   │   │   │   │   │   │   └──GeneratedPluginRegistrant.java
│   │   │   │   ├──kotlin
│   │   │   │   │   └──com
│   │   │   │   │   │   └──example
│   │   │   │   │   │   │   └──sage
│   │   │   │   │   │   │   │   └──MainActivity.kt
│   │   │   │   ├──res
│   │   │   │   │   ├──drawable
│   │   │   │   │   │   └──launch_background.xml
│   │   │   │   │   ├──drawable-v21
│   │   │   │   │   │   └──launch_background.xml
│   │   │   │   │   ├──mipmap-hdpi
│   │   │   │   │   │   └──ic_launcher.png
│   │   │   │   │   ├──mipmap-mdpi
│   │   │   │   │   │   └──ic_launcher.png
│   │   │   │   │   ├──mipmap-xhdpi
│   │   │   │   │   │   └──ic_launcher.png
│   │   │   │   │   ├──mipmap-xxhdpi
│   │   │   │   │   │   └──ic_launcher.png
│   │   │   │   │   ├──mipmap-xxxhdpi
│   │   │   │   │   │   └──ic_launcher.png
│   │   │   │   │   ├──values
│   │   │   │   │   │   └──styles.xml
│   │   │   │   │   └──values-night
│   │   │   │   │   │   └──styles.xml
│   │   │   │   └──AndroidManifest.xml
│   │   │   └──profile
│   │   │   │   └──AndroidManifest.xml
│   │   └──build.gradle.kts
│   ├──gradle
│   │   └──wrapper
│   │   │   ├──gradle-wrapper.jar
│   │   │   └──gradle-wrapper.properties
│   ├──.gradle
│   │   ├──9.3.1
│   │   │   ├──checksums
│   │   │   │   ├──checksums.lock
│   │   │   │   ├──md5-checksums.bin
│   │   │   │   └──sha1-checksums.bin
│   │   │   ├──executionHistory
│   │   │   │   ├──executionHistory.bin
│   │   │   │   └──executionHistory.lock
│   │   │   ├──expanded
│   │   │   ├──fileChanges
│   │   │   │   └──last-build.bin
│   │   │   ├──fileHashes
│   │   │   │   ├──fileHashes.bin
│   │   │   │   ├──fileHashes.lock
│   │   │   │   └──resourceHashesCache.bin
│   │   │   ├──vcsMetadata
│   │   │   └──gc.properties
│   │   ├──buildOutputCleanup
│   │   │   ├──buildOutputCleanup.lock
│   │   │   ├──cache.properties
│   │   │   └──outputFiles.bin
│   │   ├──noVersion
│   │   │   └──buildLogic.lock
│   │   ├──vcs-1
│   │   │   └──gc.properties
│   │   └──file-system.probe
│   ├──.kotlin
│   │   └──sessions
│   ├──build.gradle.kts
│   ├──gradle.properties
│   ├──gradlew
│   ├──gradlew.bat
│   ├──local.properties
│   ├──settings.gradle.kts
│   └──.gitignore
├──ios
│   ├──Flutter
│   │   ├──ephemeral
│   │   │   ├──Packages
│   │   │   │   ├──FlutterGeneratedPluginSwiftPackage
│   │   │   │   │   ├──Sources
│   │   │   │   │   │   └──FlutterGeneratedPluginSwiftPackage
│   │   │   │   │   │   │   └──FlutterGeneratedPluginSwiftPackage.swift
│   │   │   │   │   └──Package.swift
│   │   │   │   └──.packages
│   │   │   ├──flutter_lldb_helper.py
│   │   │   ├──flutter_lldbinit
│   │   │   ├──flutter_native_integration.env
│   │   │   └──.swift_pm.lock
│   │   ├──AppFrameworkInfo.plist
│   │   ├──Debug.xcconfig
│   │   ├──flutter_export_environment.sh
│   │   ├──Generated.xcconfig
│   │   └──Release.xcconfig
│   ├──Runner
│   │   ├──Assets.xcassets
│   │   │   ├──AppIcon.appiconset
│   │   │   │   ├──Contents.json
│   │   │   │   ├──Icon-App-1024x1024@1x.png
│   │   │   │   ├──Icon-App-20x20@1x.png
│   │   │   │   ├──Icon-App-20x20@2x.png
│   │   │   │   ├──Icon-App-20x20@3x.png
│   │   │   │   ├──Icon-App-29x29@1x.png
│   │   │   │   ├──Icon-App-29x29@2x.png
│   │   │   │   ├──Icon-App-29x29@3x.png
│   │   │   │   ├──Icon-App-40x40@1x.png
│   │   │   │   ├──Icon-App-40x40@2x.png
│   │   │   │   ├──Icon-App-40x40@3x.png
│   │   │   │   ├──Icon-App-60x60@2x.png
│   │   │   │   ├──Icon-App-60x60@3x.png
│   │   │   │   ├──Icon-App-76x76@1x.png
│   │   │   │   ├──Icon-App-76x76@2x.png
│   │   │   │   └──Icon-App-83.5x83.5@2x.png
│   │   │   └──LaunchImage.imageset
│   │   │   │   ├──Contents.json
│   │   │   │   ├──LaunchImage.png
│   │   │   │   ├──LaunchImage@2x.png
│   │   │   │   ├──LaunchImage@3x.png
│   │   │   │   └──README.md
│   │   ├──Base.lproj
│   │   │   ├──LaunchScreen.storyboard
│   │   │   └──Main.storyboard
│   │   ├──Bridge
│   │   │   ├──BridgeContract.swift
│   │   │   ├──BridgeError.swift
│   │   │   ├──BridgeLog.swift
│   │   │   ├──BridgeRegistry.swift
│   │   │   ├──BridgeValidation.swift
│   │   │   ├──PuckBridge.swift
│   │   │   ├──ReportViewFactory.swift
│   │   │   ├──ScreenTimeBridge.swift
│   │   │   └──StorageBridge.swift
│   │   ├──ScreenTime
│   │   │   └──AuthorizationService.swift
│   │   ├──Shared
│   │   │   ├──AppGroup.swift
│   │   │   ├──EventLog.swift
│   │   │   ├──LadderStore.swift
│   │   │   ├──NamedStores.swift
│   │   │   ├──PuckProtocol.swift
│   │   │   ├──RoughUsage.swift
│   │   │   ├──Rules.swift
│   │   │   ├──RulesStore.swift
│   │   │   ├──SelectionStore.swift
│   │   │   ├──ShieldCopy.swift
│   │   │   ├──ShieldReason.swift
│   │   │   └──StrictInput.swift
│   │   ├──AppDelegate.swift
│   │   ├──GeneratedPluginRegistrant.h
│   │   ├──GeneratedPluginRegistrant.m
│   │   ├──Info.plist
│   │   ├──Runner-Bridging-Header.h
│   │   └──SceneDelegate.swift
│   ├──Runner.xcodeproj
│   │   ├──project.xcworkspace
│   │   │   ├──xcshareddata
│   │   │   │   ├──IDEWorkspaceChecks.plist
│   │   │   │   └──WorkspaceSettings.xcsettings
│   │   │   └──contents.xcworkspacedata
│   │   ├──xcshareddata
│   │   │   └──xcschemes
│   │   │   │   └──Runner.xcscheme
│   │   └──project.pbxproj
│   ├──Runner.xcworkspace
│   │   ├──xcshareddata
│   │   │   ├──IDEWorkspaceChecks.plist
│   │   │   └──WorkspaceSettings.xcsettings
│   │   └──contents.xcworkspacedata
│   ├──RunnerTests
│   │   └──RunnerTests.swift
│   ├──SharedTests
│   │   ├──AppGroupTests.swift
│   │   ├──EventLogTests.swift
│   │   ├──LadderStoreTests.swift
│   │   ├──NamedStoresTests.swift
│   │   ├──PuckProtocolTests.swift
│   │   ├──RoughUsageTests.swift
│   │   ├──RulesStoreTests.swift
│   │   ├──RulesTests.swift
│   │   ├──SelectionStoreTests.swift
│   │   ├──ShieldCopyTests.swift
│   │   └──StrictInputTests.swift
│   └──.gitignore
├──lib
│   ├──assets
│   │   ├──adaptive-icon.png
│   │   ├──ambience.mp3
│   │   ├──breathe-bg.png
│   │   ├──circle-bg.png
│   │   ├──favicon.png
│   │   ├──forest-header.png
│   │   ├──home-bg.png
│   │   ├──icon.png
│   │   ├──puck-real.png
│   │   ├──splash-icon.png
│   │   ├──trends-pond.png
│   │   └──welcome-bg.png
│   ├──binding
│   │   └──general_bindings.dart
│   ├──common
│   │   └──widgets
│   │   │   ├──sage_painters.dart
│   │   │   ├──sage_visuals.dart
│   │   │   └──sage_widgets.dart
│   ├──core
│   │   ├──native
│   │   │   ├──models
│   │   │   │   ├──native_results.dart
│   │   │   │   └──rules.dart
│   │   │   ├──native_contract.dart
│   │   │   ├──native_errors.dart
│   │   │   ├──native_models.dart
│   │   │   ├──puck_channel.dart
│   │   │   ├──report_view.dart
│   │   │   └──screentime_channel.dart
│   │   └──network
│   │   │   ├──api_client.dart
│   │   │   └──supabase_config.dart
│   ├──data
│   │   ├──mock
│   │   │   └──mock_data.dart
│   │   ├──models
│   │   │   ├──sage_models.dart
│   │   │   └──user_profile.dart
│   │   └──repositories
│   │   │   ├──auth_repository.dart
│   │   │   ├──native_screentime_repository.dart
│   │   │   ├──onboarding_repository.dart
│   │   │   ├──profile_repository.dart
│   │   │   ├──sage_repository.dart
│   │   │   └──usage_repository.dart
│   ├──features
│   │   ├──authentication
│   │   │   ├──controller
│   │   │   │   └──auth_controller.dart
│   │   │   ├──forget
│   │   │   │   └──forgot_password_screen.dart
│   │   │   ├──login
│   │   │   │   └──login_screen.dart
│   │   │   ├──signup
│   │   │   │   └──signup_screen.dart
│   │   │   ├──verify
│   │   │   │   └──verify_code_screen.dart
│   │   │   └──widgets
│   │   │   │   └──auth_widgets.dart
│   │   ├──circle
│   │   │   └──screens
│   │   │   │   └──circle_screen.dart
│   │   ├──debug
│   │   │   └──native_debug_screen.dart
│   │   ├──limits
│   │   │   └──screens
│   │   │   │   └──limit_flow_screen.dart
│   │   ├──main
│   │   │   ├──controller
│   │   │   │   ├──dashboard_controller.dart
│   │   │   │   ├──main_controller.dart
│   │   │   │   └──user_controller.dart
│   │   │   └──screens
│   │   │   │   ├──home_screen.dart
│   │   │   │   ├──overlay_screens.dart
│   │   │   │   └──sage_age_screen.dart
│   │   ├──mentor
│   │   │   ├──controller
│   │   │   │   └──mentor_controller.dart
│   │   │   └──screens
│   │   │   │   └──mentor_screen.dart
│   │   ├──onboarding
│   │   │   ├──controller
│   │   │   │   └──onboarding_controller.dart
│   │   │   ├──screens
│   │   │   │   ├──onboarding_screen.dart
│   │   │   │   ├──onboarding_setup_steps.dart
│   │   │   │   └──splash_screen.dart
│   │   │   └──widgets
│   │   ├──settings
│   │   │   └──screens
│   │   │   │   └──settings_screen.dart
│   │   └──trends
│   │   │   └──screens
│   │   │   │   ├──trends_screen.dart
│   │   │   │   └──trends_widgets.dart
│   ├──utils
│   │   ├──constants
│   │   │   ├──sage_constants.dart
│   │   │   └──sage_theme.dart
│   │   ├──helpers
│   │   │   └──helpers.dart
│   │   └──widgets
│   ├──app.dart
│   ├──main.dart
│   └──navigation_menus.dart
├──linux
│   ├──flutter
│   │   ├──CMakeLists.txt
│   │   ├──generated_plugin_registrant.cc
│   │   ├──generated_plugin_registrant.h
│   │   └──generated_plugins.cmake
│   ├──runner
│   │   ├──CMakeLists.txt
│   │   ├──main.cc
│   │   ├──my_application.cc
│   │   └──my_application.h
│   ├──CMakeLists.txt
│   └──.gitignore
├──macos
│   ├──Flutter
│   │   ├──ephemeral
│   │   │   ├──Packages
│   │   │   │   ├──FlutterGeneratedPluginSwiftPackage
│   │   │   │   │   ├──Sources
│   │   │   │   │   │   └──FlutterGeneratedPluginSwiftPackage
│   │   │   │   │   │   │   └──FlutterGeneratedPluginSwiftPackage.swift
│   │   │   │   │   └──Package.swift
│   │   │   │   └──.packages
│   │   │   ├──flutter_export_environment.sh
│   │   │   ├──flutter_native_integration.env
│   │   │   ├──Flutter-Generated.xcconfig
│   │   │   └──.swift_pm.lock
│   │   ├──Flutter-Debug.xcconfig
│   │   ├──Flutter-Release.xcconfig
│   │   └──GeneratedPluginRegistrant.swift
│   ├──Runner
│   │   ├──Assets.xcassets
│   │   │   └──AppIcon.appiconset
│   │   │   │   ├──app_icon_1024.png
│   │   │   │   ├──app_icon_128.png
│   │   │   │   ├──app_icon_16.png
│   │   │   │   ├──app_icon_256.png
│   │   │   │   ├──app_icon_32.png
│   │   │   │   ├──app_icon_512.png
│   │   │   │   ├──app_icon_64.png
│   │   │   │   └──Contents.json
│   │   ├──Base.lproj
│   │   │   └──MainMenu.xib
│   │   ├──Configs
│   │   │   ├──AppInfo.xcconfig
│   │   │   ├──Debug.xcconfig
│   │   │   ├──Release.xcconfig
│   │   │   └──Warnings.xcconfig
│   │   ├──AppDelegate.swift
│   │   ├──DebugProfile.entitlements
│   │   ├──Info.plist
│   │   ├──MainFlutterWindow.swift
│   │   └──Release.entitlements
│   ├──Runner.xcodeproj
│   │   ├──project.xcworkspace
│   │   │   └──xcshareddata
│   │   │   │   └──IDEWorkspaceChecks.plist
│   │   ├──xcshareddata
│   │   │   └──xcschemes
│   │   │   │   └──Runner.xcscheme
│   │   └──project.pbxproj
│   ├──Runner.xcworkspace
│   │   ├──xcshareddata
│   │   │   └──IDEWorkspaceChecks.plist
│   │   └──contents.xcworkspacedata
│   ├──RunnerTests
│   │   └──RunnerTests.swift
│   └──.gitignore
├──test
│   └──native
│   │   ├──rules_test.dart
│   │   └──screentime_channel_test.dart
├──web
│   ├──icons
│   │   ├──Icon-192.png
│   │   ├──Icon-512.png
│   │   ├──Icon-maskable-192.png
│   │   └──Icon-maskable-512.png
│   ├──favicon.png
│   ├──index.html
│   └──manifest.json
├──windows
│   ├──flutter
│   │   ├──ephemeral
│   │   │   └──.plugin_symlinks
│   │   ├──CMakeLists.txt
│   │   ├──generated_plugin_registrant.cc
│   │   ├──generated_plugin_registrant.h
│   │   └──generated_plugins.cmake
│   ├──runner
│   │   ├──resources
│   │   │   └──app_icon.ico
│   │   ├──CMakeLists.txt
│   │   ├──flutter_window.cpp
│   │   ├──flutter_window.h
│   │   ├──main.cpp
│   │   ├──resource.h
│   │   ├──runner.exe.manifest
│   │   ├──Runner.rc
│   │   ├──utils.cpp
│   │   ├──utils.h
│   │   ├──win32_window.cpp
│   │   └──win32_window.h
│   ├──CMakeLists.txt
│   └──.gitignore
├──analysis_options.yaml
├──pubspec.lock
├──pubspec.yaml
├──README.md
├──.gitignore
└──.metadata
``` 