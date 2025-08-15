#!/bin/bash

echo "🚀 Setting up VoIP App Project"

# Check if Xcode command line tools are available
if ! command -v xcodebuild &> /dev/null; then
    echo "❌ Xcode command line tools not found. Please install Xcode first."
    exit 1
fi

# Check if CocoaPods is installed
if ! command -v pod &> /dev/null; then
    echo "📦 Installing CocoaPods..."
    sudo gem install cocoapods
fi

# Create project using Xcode command line tools
echo "📱 Creating iOS project..."
mkdir -p "VoIPApp.xcodeproj"

# Create the project structure
echo "📂 Setting up project structure..."

# Initialize CocoaPods
echo "🛠️ Initializing CocoaPods..."
pod init

# Modify Podfile to include PJSIP
cat > Podfile << EOF
platform :ios, '15.0'

target 'VoIPApp' do
  use_frameworks!
  
  # PJSIP for VoIP functionality - using alternative pod
  pod 'Vialer-pjsip-iOS', '~> 4.0'
  
  # Additional dependencies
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
EOF

echo "📱 Project structure created successfully!"
echo ""
echo "🔧 Next Steps:"
echo "1. Run: pod install"
echo "2. Open: VoIPApp.xcworkspace (not .xcodeproj)"
echo "3. Configure your Apple Developer Team"
echo "4. Update bundle identifier"
echo "5. Configure your FreePBX server settings"
echo ""
echo "⚠️  Important Notes:"
echo "- This project requires a physical iOS device for testing"
echo "- VoIP features don't work in the iOS Simulator"
echo "- You need Apple Developer Program membership for VoIP entitlements"
echo "- Configure your FreePBX server to accept connections from your IP"
echo ""
echo "✅ Setup complete! Happy coding!"