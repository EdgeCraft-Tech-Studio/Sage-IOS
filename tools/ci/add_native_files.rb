# Prepares the Xcode project for SAGE. Safe to run more than once.
#   1. Adds the native Swift folders (Bridge, ScreenTime, Shared) to the Runner target.
#   2. Sets the bundle IDs from ios/Flutter/SageIdentity.xcconfig (SAGE_BUNDLE_BASE):
#      Runner = <base>, RunnerTests = <base>.RunnerTests.
#   3. Sets the minimum iOS to 18.4 for the project and every target.
#   4. Saves a clean copy (before any CocoaPods changes) to ci-out/project.pbxproj, so it can be
#      downloaded from GitHub and committed.
# Used by .github/workflows/ios_check.yml.
require 'xcodeproj'
require 'fileutils'

PROJECT = 'ios/Runner.xcodeproj'
IDENTITY = 'ios/Flutter/SageIdentity.xcconfig'
FOLDERS = %w[Bridge ScreenTime Shared].freeze
MIN_IOS = '18.4'

base_line = File.readlines(IDENTITY).find { |l| l =~ /^\s*SAGE_BUNDLE_BASE\s*=/ } or abort("SAGE_BUNDLE_BASE not found in #{IDENTITY}")
bundle = base_line.split('=', 2)[1].strip
abort("invalid SAGE_BUNDLE_BASE '#{bundle}'") unless bundle =~ /\A[A-Za-z0-9][A-Za-z0-9.-]*[A-Za-z0-9]\z/

project = Xcodeproj::Project.open(PROJECT)
runner = project.targets.find { |t| t.name == 'Runner' } or abort('Runner target not found')
runner_group = project.main_group['Runner'] or abort('Runner group not found')

added = 0
FOLDERS.each do |folder|
  dir = File.join('ios', 'Runner', folder)
  next unless Dir.exist?(dir)

  group = runner_group.children.find { |c| c.is_a?(Xcodeproj::Project::Object::PBXGroup) && c.display_name == folder } ||
          runner_group.new_group(folder, folder)

  Dir.glob(File.join(dir, '*.swift')).sort.each do |path|
    name = File.basename(path)
    ref = group.files.find { |f| f.display_name == name } || group.new_reference(name)
    next if runner.source_build_phase.files_references.include?(ref)

    runner.source_build_phase.add_file_reference(ref, true)
    added += 1
    puts "added #{folder}/#{name}"
  end
end

runner.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = bundle
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = MIN_IOS
end
project.targets.select { |t| t.name == 'RunnerTests' }.each do |tests|
  tests.build_configurations.each do |config|
    config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = "#{bundle}.RunnerTests"
  end
end
project.build_configurations.each do |config|
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = MIN_IOS
end

project.save
FileUtils.mkdir_p('ci-out')
FileUtils.cp(File.join(PROJECT, 'project.pbxproj'), 'ci-out/project.pbxproj')
puts "#{added} Swift file(s) added; Runner bundle ID = #{bundle}; minimum iOS = #{MIN_IOS}"
puts 'clean copy saved to ci-out/project.pbxproj'
