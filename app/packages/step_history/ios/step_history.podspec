#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint step_history.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'step_history'
  s.version          = '0.0.1'
  s.summary          = 'Schrittverlauf aus Core Motion'
  s.description      = <<-DESC
Schrittverlauf aus Core Motion
                       DESC
  s.homepage         = 'https://github.com/GaBandi/fitrpg'
  s.license          = { :type => 'Proprietary', :text => 'Alle Rechte vorbehalten' }
  s.author           = { 'FitRPG' => 'noreply@example.com' }
  s.source           = { :path => '.' }
  s.source_files = 'step_history/Sources/step_history/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'step_history_privacy' => ['step_history/Sources/step_history/PrivacyInfo.xcprivacy']}
end
