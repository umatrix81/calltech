platform :ios, '15.0'

target 'VoIPApp' do
  use_frameworks!
  
  # PJSIP for VoIP functionality - using alternative pod that's more reliable
  pod 'Vialer-pjsip-iOS', '~> 4.0'
  
  # Additional dependencies for enhanced functionality
  pod 'ReachabilitySwift', '~> 5.0'
  
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
      config.build_settings['ENABLE_BITCODE'] = 'NO'
      config.build_settings['EXCLUDED_ARCHS[sdk=iphonesimulator*]'] = 'arm64'
    end
  end
end