# Adds the native Swift folders (Bridge, ScreenTime, Shared) to the Runner target and sets the Runner
# minimum iOS to 18.4. Safe to run more than once: files already in the target are not added again.
# Used by .github/workflows/ios_check.yml. The changed project.pbxproj is saved as a download, so it can
# be committed and the Mac does not have to add the files by hand.
require 'xcodeproj'

PROJECT = 'ios/Runner.xcodeproj'
FOLDERS = %w[Bridge ScreenTime Shared].freeze

project = Xcodeproj::Project.open(PROJECT)
target = project.targets.find { |t| t.name == 'Runner' } or abort('Runner target not found')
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
    next if target.source_build_phase.files_references.include?(ref)

    target.source_build_phase.add_file_reference(ref, true)
    added += 1
    puts "added #{folder}/#{name}"
  end
end

target.build_configurations.each do |config|
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '18.4'
end

project.save
puts "#{added} Swift file(s) added to the Runner target; Runner minimum iOS set to 18.4"
