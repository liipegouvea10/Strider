# Run on macOS with the xcodeproj Ruby gem.
# Idempotent: preserves Runner and the existing Live Activity target.
require 'xcodeproj'
require 'fileutils'
project = Xcodeproj::Project.open(File.join(__dir__, '../Runner.xcodeproj'))
if project.targets.any? { |target| target.name == 'StriderWatch' }
  puts 'StriderWatch already configured.'
  exit
end
runner = project.targets.find { |t| t.name == 'Runner' } or abort 'Runner not found'
watch = project.new_target(:application, 'StriderWatch', :watchos, '10.0')
group = project.main_group.new_group('StriderWatch', 'StriderWatch')
watch_config = group.new_file('Watch.xcconfig')
Dir.glob(File.join(__dir__, '*.swift')).sort.each { |file| watch.source_build_phase.add_file_reference(group.new_file(File.basename(file))) }
watch.resources_build_phase.add_file_reference(group.new_file('Assets.xcassets'))
%w[StriderJakartaSans-SemiBold.ttf StriderJakartaSans-Bold.ttf].each do |file|
  watch.resources_build_phase.add_file_reference(group.new_file("Fonts/#{file}"))
end
watch.resources_build_phase.add_file_reference(
  project.main_group.new_file('../assets/fonts/sport/PlusJakartaSans-OFL.txt')
)
group.new_file('Info.plist'); group.new_file('StriderWatch.entitlements')
watch.build_configurations.each do |config|
  phone = runner.build_configurations.find { |c| c.name == config.name } || runner.build_configurations.first
  config.build_settings.merge!({
    'SDKROOT'=>'watchos', 'SUPPORTED_PLATFORMS'=>'watchos watchsimulator', 'TARGETED_DEVICE_FAMILY'=>'4',
    'WATCHOS_DEPLOYMENT_TARGET'=>'10.0', 'SWIFT_VERSION'=>'5.0', 'GENERATE_INFOPLIST_FILE'=>'NO',
    'INFOPLIST_FILE'=>'StriderWatch/Info.plist', 'CODE_SIGN_ENTITLEMENTS'=>'StriderWatch/StriderWatch.entitlements',
    'STRIDER_PHONE_BUNDLE_ID'=>phone.build_settings['PRODUCT_BUNDLE_IDENTIFIER'],
    'PRODUCT_BUNDLE_IDENTIFIER'=>phone.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] + '.watchkitapp',
    'MARKETING_VERSION'=>'$(FLUTTER_BUILD_NAME)', 'CURRENT_PROJECT_VERSION'=>'$(FLUTTER_BUILD_NUMBER)',
    'CODE_SIGN_STYLE'=>'Automatic', 'SKIP_INSTALL'=>'YES', 'ASSETCATALOG_COMPILER_APPICON_NAME'=>'AppIcon'
  })
  config.base_configuration_reference = watch_config
  config.build_settings['DEVELOPMENT_TEAM'] = phone.build_settings['DEVELOPMENT_TEAM'] if phone.build_settings['DEVELOPMENT_TEAM']
end
runner.add_dependency(watch)
embed = runner.new_copy_files_build_phase('Embed Watch Content')
embed.dst_subfolder_spec = '16'; embed.dst_path = '$(CONTENTS_FOLDER_PATH)/Watch'
file = embed.add_file_reference(watch.product_reference); file.settings = { 'ATTRIBUTES'=>['RemoveHeadersOnCopy'] }
project.save
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(watch)
scheme.set_launch_target(watch)
scheme.save_as(project.path, 'StriderWatch', true)
puts 'StriderWatch added. Open Runner.xcworkspace; configure the same Team, HealthKit and Background Modes, then build on a paired watch.'
