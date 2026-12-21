# Prepares the Xcode project for SAGE. Safe to run more than once (it never adds anything twice).
#   1. Adds the native Swift folders (Bridge, ScreenTime, Shared, Puck, Demo, Selection) to the Runner target.
#   2. Sets the bundle IDs from ios/Flutter/SageIdentity.xcconfig (SAGE_BUNDLE_BASE):
#      Runner = <base>, RunnerTests = <base>.RunnerTests, extension = <base>.ActivityMonitorExtension.
#   3. Sets the minimum iOS to 18.4 for the project and every target.
#   4. Creates the ActivityMonitorExtension target (DeviceActivityMonitor), compiles its Swift file plus
#      Shared/AppGroup.swift and Shared/DemoSignal.swift into it, and embeds it in the app
#      (the embed step runs BEFORE Flutter's "Thin Binary" step, which avoids Xcode's build-cycle error).
#   5. Saves a clean copy (before any CocoaPods changes) to ci-out/project.pbxproj, so it can be
#      downloaded from GitHub and committed.
# Used by .github/workflows/ios_check.yml.
require 'xcodeproj'
require 'fileutils'

PROJECT = 'ios/Runner.xcodeproj'
IDENTITY = 'ios/Flutter/SageIdentity.xcconfig'
FOLDERS = %w[Bridge ScreenTime Shared Puck Demo Selection].freeze
MIN_IOS = '18.4'

EXT_NAME = 'ActivityMonitorExtension'
EXT_DIR = EXT_NAME # relative to ios/
EXT_SOURCES = %w[ActivityMonitorExtension.swift].freeze
EXT_SHARED = %w[AppGroup.swift DemoSignal.swift].freeze # from Runner/Shared, Foundation only

base_line = File.readlines(IDENTITY).find { |l| l =~ /^\s*SAGE_BUNDLE_BASE\s*=/ } or abort("SAGE_BUNDLE_BASE not found in #{IDENTITY}")
bundle = base_line.split('=', 2)[1].strip
abort("invalid SAGE_BUNDLE_BASE '#{bundle}'") unless bundle =~ /\A[A-Za-z0-9][A-Za-z0-9.-]*[A-Za-z0-9]\z/

project = Xcodeproj::Project.open(PROJECT)
runner = project.targets.find { |t| t.name == 'Runner' } or abort('Runner target not found')
runner_group = project.main_group['Runner'] or abort('Runner group not found')

# Returns the file reference for name inside group, creating it if needed.
def file_ref(group, name)
  group.files.find { |f| f.display_name == name } || group.new_reference(name)
end

# ---------------------------------------------------------------- 1. Runner Swift folders
added = 0
FOLDERS.each do |folder|
  dir = File.join('ios', 'Runner', folder)
  next unless Dir.exist?(dir)

  group = runner_group.children.find { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) && c.display_name == folder } ||
          runner_group.new_group(folder, folder)

  # Files deleted from disk are removed from the project too (for example the old PuckProtocol.swift).
  group.files.dup.each do |ref|
    next if File.exist?(File.join(dir, ref.display_name))

    runner.source_build_phase.remove_file_reference(ref)
    ref.remove_from_project
    puts "removed #{folder}/#{ref.display_name} (no longer on disk)"
  end

  Dir.glob(File.join(dir, '*.swift')).sort.each do |path|
    ref = file_ref(group, File.basename(path))
    next if runner.source_build_phase.files_references.include?(ref)

    runner.source_build_phase.add_file_reference(ref, true)
    added += 1
    puts "added #{folder}/#{File.basename(path)}"
  end
end

# ---------------------------------------------------------------- 2-3. Runner settings
team = nil
runner.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = bundle
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = MIN_IOS
  team ||= config.build_settings['DEVELOPMENT_TEAM']
end
project.targets.select { |t| t.name == 'RunnerTests' }.each do |tests|
  tests.build_configurations.each do |config|
    config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = "#{bundle}.RunnerTests"
  end
end
project.build_configurations.each do |config|
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = MIN_IOS
end

# ---------------------------------------------------------------- 4. The extension target
ext = project.targets.find { |t| t.name == EXT_NAME }
if ext.nil?
  ext = project.new_target(:app_extension, EXT_NAME, :ios, MIN_IOS, nil, :swift)
  puts "created target #{EXT_NAME}"
end

# Same configuration names as the project (Debug, Release, Profile).
project.build_configurations.each do |pc|
  next if ext.build_configurations.any? { |c| c.name == pc.name }

  ext.add_build_configuration(pc.name, pc.name == 'Debug' ? :debug : :release)
end

ext_group = project.main_group.children.find { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) && c.display_name == EXT_NAME } ||
            project.main_group.new_group(EXT_NAME, EXT_DIR)
xcconfig_ref = file_ref(ext_group, "#{EXT_NAME}.xcconfig")
file_ref(ext_group, 'Info.plist')
file_ref(ext_group, "#{EXT_NAME}.entitlements")

EXT_SOURCES.each do |name|
  ref = file_ref(ext_group, name)
  ext.source_build_phase.add_file_reference(ref, true) unless ext.source_build_phase.files_references.include?(ref)
end
shared_group = runner_group.children.find { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) && c.display_name == 'Shared' } or abort('Shared group not found')
EXT_SHARED.each do |name|
  ref = shared_group.files.find { |f| f.display_name == name } or abort("Shared/#{name} not in the project")
  ext.source_build_phase.add_file_reference(ref, true) unless ext.source_build_phase.files_references.include?(ref)
end

# new_target links Foundation.framework by the cloud Mac's exact SDK path (for example iPhoneOS26.0.sdk),
# which does not exist on a Mac with another Xcode version. Swift links Foundation by itself, so remove it.
ext.frameworks_build_phase.files.dup.each do |build_file|
  ref = build_file.file_ref
  next unless ref && ref.display_name == 'Foundation.framework'

  ext.frameworks_build_phase.remove_build_file(build_file)
  parent = ref.parent
  ref.remove_from_project
  parent.remove_from_project if parent.is_a?(Xcodeproj::Project::Object::PBXGroup) && parent.display_name == 'iOS' && parent.children.empty?
  puts 'removed SDK-path Foundation.framework from the extension'
end

ext.build_configurations.each do |config|
  config.base_configuration_reference = xcconfig_ref
  s = config.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = "#{bundle}.#{EXT_NAME}"
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = "#{EXT_DIR}/Info.plist"
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['CODE_SIGN_ENTITLEMENTS'] = "#{EXT_DIR}/#{EXT_NAME}.entitlements"
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = team if team
  s['IPHONEOS_DEPLOYMENT_TARGET'] = MIN_IOS
  s['SWIFT_VERSION'] = '5.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SKIP_INSTALL'] = 'YES'
  s['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
end

# Embed the extension in the app, and build it first.
runner.add_dependency(ext) unless runner.dependencies.any? { |d| d.target == ext }
embed = runner.copy_files_build_phases.find { |p| p.name == 'Embed Foundation Extensions' }
if embed.nil?
  embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
  embed.symbol_dst_subfolder_spec = :plug_ins
end
unless embed.files_references.include?(ext.product_reference)
  build_file = embed.add_file_reference(ext.product_reference, true)
  build_file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
end
thin = runner.build_phases.index { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }
here = runner.build_phases.index(embed)
runner.build_phases.move(embed, thin) if thin && here > thin

project.save
FileUtils.mkdir_p('ci-out')
FileUtils.cp(File.join(PROJECT, 'project.pbxproj'), 'ci-out/project.pbxproj')
puts "#{added} Swift file(s) added; Runner bundle ID = #{bundle}; minimum iOS = #{MIN_IOS}"
puts "extension #{EXT_NAME} = #{bundle}.#{EXT_NAME}, team #{team || '(none)'}"
puts 'phases: ' + runner.build_phases.map { |p| p.respond_to?(:name) && p.name ? p.name : p.isa }.join(' > ')
puts 'clean copy saved to ci-out/project.pbxproj'
