# Writes PostcardRuns.xcodeproj. You only need this if the project file is ever damaged.
# Run: gem install xcodeproj && ruby Tools/make-project.rb
require 'xcodeproj'
require 'fileutils'
Dir.chdir(File.join(__dir__, '..'))
path = 'PostcardRuns.xcodeproj'
FileUtils.rm_rf(path)
project = Xcodeproj::Project.new(path)
config_file = project.new_group('Config', 'Config').new_file('Base.xcconfig')
project.build_configurations.each { |c| c.base_configuration_reference = config_file }

%w[App-Info.plist Watch-Info.plist Widget-Info.plist App.entitlements App-iCloud.entitlements Watch.entitlements Widget.entitlements].each { |f| project['Config'].new_file(f) }

add_tree = lambda do |group, dir|
  Dir.children(dir).sort.flat_map do |name|
    full = File.join(dir, name)
    next [] if name.start_with?('.') || name == 'OFL.txt'
    File.directory?(full) && !name.end_with?('.xcassets') ? add_tree.(group.new_group(name, name), full) : [group.new_file(name)]
  end
end
files = %w[App Watch Widget Shared Assets UITests].to_h { |d| [d, add_tree.(project.new_group(d, d), d)] }

package = project.new(Xcodeproj::Project::Object::XCLocalSwiftPackageReference)
package.relative_path = 'RunnerKit'
project.root_object.package_references << package

make = lambda do |type, name, platform, version, sources, resources, settings|
  target = project.new_target(type, name, platform, version, nil, :swift)
  sources.each { |f| target.source_build_phase.add_file_reference(f) if f.path.end_with?('.swift') }
  resources.each { |f| target.resources_build_phase.add_file_reference(f) }
  target.frameworks_build_phase.clear # Swift links Apple's frameworks by itself
  product = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
  product.package = package
  product.product_name = 'RunnerKit'
  target.package_product_dependencies << product
  link = project.new(Xcodeproj::Project::Object::PBXBuildFile)
  link.product_ref = product
  target.frameworks_build_phase.files << link
  target.build_configurations.each do |c|
    c.build_settings.merge!({
      'PRODUCT_NAME' => '$(TARGET_NAME)', 'SWIFT_VERSION' => '5.0', 'GENERATE_INFOPLIST_FILE' => 'YES', 'CODE_SIGN_STYLE' => 'Automatic',
      'INFOPLIST_KEY_CFBundleDisplayName' => '$(APP_DISPLAY_NAME)', 'ENABLE_USER_SCRIPT_SANDBOXING' => 'YES',
      'SWIFT_EMIT_LOC_STRINGS' => 'YES', 'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME' => '', 'ENABLE_PREVIEWS' => 'YES'
    }.merge(settings))
    c.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = 'DEBUG' if c.name == 'Debug'
    c.build_settings.delete('DEVELOPMENT_TEAM')
  end
  target
end
shared = ->(*names) { files['Shared'].select { |f| names.include?(f.path) } }
assets = ->(*names) { files['Assets'].select { |f| names.include?(f.path) } }
privacy = ->(d) { files[d].select { |f| f.path.end_with?('.xcprivacy') } }

app = make.(:application, 'PostcardRuns', :ios, '18.0', files['App'] + shared.('SharedStorage.swift', 'WorkoutPlanBuilder.swift', 'Theme.swift'),
            assets.('App.xcassets', 'Shared.xcassets', 'BarlowCondensed-Bold.ttf', 'Yellowtail-Regular.ttf') + privacy.('App'),
            'PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_ID)', 'INFOPLIST_FILE' => 'Config/App-Info.plist', 'CODE_SIGN_ENTITLEMENTS' => '$(APP_ENTITLEMENTS)',
            'TARGETED_DEVICE_FAMILY' => '1', 'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon', 'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'],
            'INFOPLIST_KEY_UISupportedInterfaceOrientations' => 'UIInterfaceOrientationPortrait',
            'INFOPLIST_KEY_UIUserInterfaceStyle' => 'Dark', 'INFOPLIST_KEY_LSApplicationCategoryType' => 'public.app-category.healthcare-fitness',
            'INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription' => 'Saves a postcard to your photos when you ask, so you can share it anywhere. The app can\'t see your other photos.',
            'INFOPLIST_KEY_NSLocationWhenInUseUsageDescription' => 'Your approximate location gets the forecast from Apple, so the app can tell you when it\'s too hot to run. It isn\'t saved.',
            'INFOPLIST_KEY_NSHealthShareUsageDescription' => 'Your past runs set your starting point. Your workouts, steps, sleep, heart rate and fitness score help the app suggest a run, walk or rest each day and show your progress. If you turn it on, your routes are used to draw postcards. These readings stay on your iPhone and Watch and are never sold or used for ads.')
watch = make.(:application, 'PostcardRunsWatch', :watchos, '11.0', files['Watch'] + shared.('WorkoutPlanBuilder.swift', 'Theme.swift'),
              assets.('Watch.xcassets', 'Shared.xcassets', 'BarlowCondensed-Bold.ttf') + privacy.('Watch'),
              'PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_ID).watchkitapp', 'INFOPLIST_FILE' => 'Config/Watch-Info.plist', 'CODE_SIGN_ENTITLEMENTS' => 'Config/Watch.entitlements', 'SDKROOT' => 'watchos', 'TARGETED_DEVICE_FAMILY' => '4',
              'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon', 'SKIP_INSTALL' => 'YES', 'INFOPLIST_KEY_WKCompanionAppBundleIdentifier' => '$(APP_ID)',
              'INFOPLIST_KEY_NSHealthShareUsageDescription' => 'During a run you start here, your heart rate picks the color on the screen and tells you when to slow down, and your distance is shown. These readings stay on your Watch and iPhone and are never sold or used for ads.',
              'INFOPLIST_KEY_NSHealthUpdateUsageDescription' => 'Saves the runs you record here to Apple Health, so they count toward your plan, your rings and your progress.',
              'INFOPLIST_KEY_UISupportedInterfaceOrientations' => 'UIInterfaceOrientationPortrait', 'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'])
widget = make.(:app_extension, 'PostcardRunsWidget', :ios, '18.0', files['Widget'] + shared.('SharedStorage.swift', 'Theme.swift'),
               assets.('Widget.xcassets', 'Shared.xcassets', 'BarlowCondensed-Bold.ttf'),
               'PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_ID).widget', 'INFOPLIST_FILE' => 'Config/Widget-Info.plist', 'CODE_SIGN_ENTITLEMENTS' => 'Config/Widget.entitlements',
               'TARGETED_DEVICE_FAMILY' => '1', 'SKIP_INSTALL' => 'YES',
               'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])

embed = lambda do |target, name, spec, dst|
  app.add_dependency(target)
  phase = app.new_copy_files_build_phase(name)
  phase.symbol_dst_subfolder_spec = spec
  phase.dst_path = dst
  phase.add_file_reference(target.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
end
embed.(widget, 'Embed Foundation Extensions', :plug_ins, '')
embed.(watch, 'Embed Watch Content', :products_directory, '$(CONTENTS_FOLDER_PATH)/Watch')

# Taps real buttons in the Simulator. It isn't part of the app.
taps = project.new_target(:ui_test_bundle, 'PostcardRunsUITests', :ios, '18.0', nil, :swift)
files['UITests'].each { |f| taps.source_build_phase.add_file_reference(f) }
taps.frameworks_build_phase.clear
taps.add_dependency(app)
taps.build_configurations.each do |c|
  c.build_settings.merge!('PRODUCT_NAME' => '$(TARGET_NAME)', 'SWIFT_VERSION' => '5.0', 'GENERATE_INFOPLIST_FILE' => 'YES', 'CODE_SIGN_STYLE' => 'Automatic',
                          'PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_ID).uitests', 'TEST_TARGET_NAME' => 'PostcardRuns', 'TARGETED_DEVICE_FAMILY' => '1')
  c.build_settings.delete('DEVELOPMENT_TEAM')
end
project['Frameworks']&.remove_from_project
project.root_object.attributes['LastUpgradeCheck'] = '1640'
project.save

[app, watch].each do |target|
  scheme = Xcodeproj::XCScheme.new
  scheme.configure_with_targets(target, target == app ? taps : nil, launch_target: true)
  scheme.save_as(project.path, target.name, true)
end
puts "Wrote #{path}: #{project.targets.map(&:name).join(', ')}"
