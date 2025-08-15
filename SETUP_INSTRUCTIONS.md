# VoIP App - Manual Xcode Project Setup

The generated Xcode project file had formatting issues. Please follow these step-by-step instructions to create the project manually.

## Step 1: Create New Xcode Project

1. Open Xcode
2. Select "Create a new Xcode project"
3. Choose "iOS" → "App"
4. Fill in project details:
   - **Product Name**: VoIPApp
   - **Bundle Identifier**: com.yourcompany.voipapp (change to your domain)
   - **Language**: Swift
   - **Interface**: Storyboard
   - **Use Core Data**: No
   - **Include Tests**: Optional

5. Save the project in this folder (`/home/umatrix/swift/calltech/`)

## Step 2: Configure Project Settings

1. In Xcode project navigator, select the project root
2. Under "Deployment Info":
   - Set **Deployment Target** to iOS 15.0
3. Under "Signing & Capabilities":
   - Add your Apple Developer Team
   - Add Capability: "Background Modes" → Enable "Voice over IP"
   - Add Capability: "Push Notifications"

## Step 3: Add Entitlements File

1. Right-click on project → "New File" → "Property List"
2. Name it: `VoIPApp.entitlements`
3. Replace the contents with the entitlements file already created in `VoIPApp/VoIPApp.entitlements`

## Step 4: Replace Default Files

Replace the default files with the pre-created ones:

### App Structure Files:
- Replace `AppDelegate.swift` with `VoIPApp/AppDelegate.swift`
- Replace `SceneDelegate.swift` with `VoIPApp/SceneDelegate.swift`
- Replace `Info.plist` with `VoIPApp/Info.plist`
- Replace `Main.storyboard` with `VoIPApp/Base.lproj/Main.storyboard`
- Replace `LaunchScreen.storyboard` with `VoIPApp/Base.lproj/LaunchScreen.storyboard`

### Create Folder Structure:
1. Create folder: `ViewControllers`
2. Create folder: `Managers`

### Add Swift Files:
Drag these files into the respective folders in Xcode:

**ViewControllers folder:**
- `VoIPApp/ViewControllers/CallViewController.swift`

**Managers folder:**
- `VoIPApp/Managers/VoIPManager.swift`
- `VoIPApp/Managers/CallKitManager.swift`
- `VoIPApp/Managers/PJSIPWrapper.swift`
- `VoIPApp/Managers/FreePBXConfig.swift`

## Step 5: Install CocoaPods Dependencies

1. Close Xcode
2. Open Terminal and navigate to the project folder
3. Run:
   ```bash
   pod install
   ```
4. Open `VoIPApp.xcworkspace` (not .xcodeproj)

## Step 6: Update PJSIP Integration

After CocoaPods installs the PJSIP library, update the `PJSIPWrapper.swift` file:

1. Remove all the mock types and functions (lines 43-152)
2. Add proper PJSIP import:
   ```swift
   import pjsua2
   ```
3. Use the real PJSIP types and functions

## Step 7: Configure Storyboard Connections

1. Open `Main.storyboard`
2. Select the Call View Controller
3. Set the Class to: `CallViewController`
4. Connect all IBOutlets and IBActions (they should auto-connect if names match)

## Step 8: Test Project

1. Build the project (⌘+B)
2. Fix any compilation errors
3. Test on a physical iOS device (VoIP features don't work in Simulator)

## Troubleshooting

### Common Issues:

1. **"No such module 'pjsua2'"**
   - Make sure you opened `.xcworkspace` not `.xcodeproj`
   - Clean build folder (⌘+Shift+K)
   - Re-run `pod install`

2. **Code signing errors**
   - Make sure you have a valid Apple Developer account
   - Update the bundle identifier to match your provisioning profile

3. **VoIP push notifications not working**
   - Ensure you have VoIP services enabled in your provisioning profile
   - Configure push notification certificates in Apple Developer Portal

4. **Storyboard connections broken**
   - Manually reconnect IBOutlets and IBActions in Interface Builder

## Alternative: Start from Scratch

If you prefer to start completely fresh:

1. Create a new iOS project in Xcode
2. Follow the folder structure shown in the file listing
3. Copy the Swift code from each `.swift` file into new files you create
4. Copy the storyboard XML into new storyboard files
5. Follow steps 2-8 above

This approach will give you a clean, working project structure that Xcode can properly manage.

## Next Steps

Once the project is set up:

1. Configure your FreePBX server details in the app
2. Test registration with your SIP server
3. Test making and receiving calls
4. Configure push notifications for production use

The VoIP app is now ready for testing and development!