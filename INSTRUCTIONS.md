# DocVault - Document Management App
## Overview
A Flutter-based document management app that uses **Google Drive** for cloud storage and **Firebase** for backend authentication and organisation management.

## App Features
### 1. Core Modes
- **Personal Mode**: Organize personal documents into 8 predefined categories
- **Official Mode**: Organize official/institutional documents into 8 predefined categories
- **Organisation Mode**: Create or join shared organisations with custom folder structures based on type (College, Software Company, Hardware Company, Custom)

### 2. Key Features
- Google Sign-In for secure authentication
- File upload/download to Google Drive
- Folder creation
- Built-in notepad for quick notes
- File sharing
- Search functionality
- Zip & download for multiple files
- Dark/Light mode support
- Multiple personal workspaces

### 3. Predefined Folder Structures
#### Official (8 categories)
- `01_Mandatory_Documents`
- `02_Faculty_Details`
- `03_Infrastructure`
- `04_Student_Records`
- `05_Financial_Documents`
- `06_Compliance_Reports`
- `07_Student_Achievements`
- `08_Organised_Events`

#### Personal (8 categories)
- `01_Personal_Documents`
- `02_Family_Documents`
- `03_Hospital_Documents`
- `04_Resumes_Achievements`
- `05_Work_Experience`
- `06_Background_Details`
- `07_Projects`
- `08_Certificates`

## Prerequisites
To build and run the app, you'll need:
1. Flutter SDK (version `>=3.3.0 <4.0.0`)
2. Android Studio or VS Code with Flutter extension
3. A Firebase Project
4. A Google Cloud Project (for Google Drive API and Google Sign-In)

## Step-by-Step Setup Instructions
---
### 1. Clone or Set Up Project
```bash
# If you're setting up from scratch, start here
git clone <your-repo-url>
cd aicte_fresh
flutter pub get
```

---
### 2. Firebase Setup
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Create a new project (or use existing `aicte-docvault`)
3. Add an Android app to your Firebase project:
   - Package name: `com.aicte.docvault`
   - App nickname: `DocVault`
4. **Add SHA Fingerprints to Firebase**:
   - **Debug Key SHA**: Run this command in terminal:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
   - **Upload Key SHA**: Use the one from your `upload-keystore.jks`:
     ```
     SHA1: 5E:50:D5:4C:EF:4B:48:EC:7D:EF:CD:19:39:89:76:33:FE:FB:2D:7E
     ```
   - **Play App Signing Key SHA**: Get this from [Google Play Console](https://play.google.com/console/) → Your App → **Setup** → **App signing** → Copy SHA-1
5. Download `google-services.json` and place it in `android/app/`

---
### 3. Google Cloud & Google Drive Setup
1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Select your Firebase project
3. Enable **Google Drive API**
4. Enable **People API**
5. Go to **Credentials** and make sure you have:
   - An OAuth 2.0 Client ID for Android
   - Web Client ID (for Flutter Google Sign-In)

---
### 4. FlutterFire CLI (optional but recommended)
If you need to regenerate `firebase_options.dart`:
```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure Firebase
flutterfire configure
```

---
### 5. Android Keystore Setup (for release builds)
Make sure you have these files in your project:
- `android/key.properties` - with these contents:
  ```properties
  storePassword=<your-store-password>
  keyPassword=<your-key-password>
  keyAlias=upload
  storeFile=app/upload-keystore.jks
  ```
- `android/app/upload-keystore.jks` - your keystore file

---
### 6. Building & Running the App
#### Debug Mode
```bash
flutter run
```

#### Release APK
```bash
flutter build apk --release
```

#### Release AAB (for Play Store)
```bash
flutter build appbundle --release
```
- The AAB file will be at: `build/app/outputs/bundle/release/app-release.aab`

---
## Google Play Store Deployment Checklist
1. **Versioning**: Update `pubspec.yaml` with a higher version code than previous release
   - Format: `version: <version-name>+<version-code>`
   - Example: `version: 3.6.9+214`
2. **Signing**: Ensure your `android/app/build.gradle.kts` has proper release signing config
3. **SHA Fingerprints**: Make sure all 3 SHA keys are in Firebase:
   - Debug key
   - Upload key
   - Play App Signing key
4. **Download New google-services.json**: After adding all SHA fingerprints, re-download and replace
5. **Re-build AAB**:
   ```bash
   flutter build appbundle --release
   ```
6. **Upload to Play Console**

---
## Possible Updates & Enhancements
Here’s a list of ideas to improve the app in future versions:
### UI/UX Improvements
- Add a splash screen
- Add onboarding flow for first-time users
- Improve folder/file preview functionality
- Add animations to make interactions smoother
- Add drag-and-drop for file management (if possible on mobile)
- Improve error messages for better user understanding
- Add pull-to-refresh on all screens

### Features
- **File preview**: View images, PDFs, and docs directly in the app
- **File version history**: Restore previous versions of files
- **Offline access**: Cache files for offline use
- **File tagging**: Add tags to files for better categorization
- **Batch operations**: Rename, move, delete multiple files at once
- **File encryption**: Add end-to-end encryption for sensitive files
- **Custom folder structures**: Allow users to create their own folder structures for personal/organisation workspaces
- **Reminders**: Set reminders for important document deadlines
- **Recycle bin**: Restore deleted files
- **Collaboration comments**: Add comments to shared organisation files
- **QR code sharing**: Share files/folders via QR codes
- **Backup & restore**: Backup workspace configurations

### Technical Improvements
- Implement proper state management (Provider, Riverpod, or Bloc)
- Add unit and integration tests
- Improve error handling
- Optimize app performance (lazy loading for large file lists)
- Add logging and analytics
- Support for iOS (currently only Android)
- Support for web/desktop
- Add CI/CD pipeline for automated builds

### Security
- Add biometric authentication (fingerprint/face ID)
- Improve token management
- Add session timeout

---
## Project Structure
```
aicte_fresh/
├── android/
│   ├── app/
│   │   ├── src/
│   │   ├── build.gradle.kts
│   │   └── google-services.json
│   ├── key.properties
│   └── upload-keystore.jks
├── assets/
│   └── images/
│       ├── app_icon.png
│       └── profile.png
├── lib/
│   ├── models/
│   │   ├── models.dart
│   │   └── organisation.dart
│   ├── screens/
│   │   ├── login_screen.dart
│   │   ├── home_screen.dart
│   │   ├── folder_screen.dart
│   │   └── ... (other screens)
│   ├── services/
│   │   ├── auth_service.dart
│   │   ├── drive_service.dart
│   │   ├── org_service.dart
│   │   └── workspace_service.dart
│   ├── theme/
│   │   └── app_theme.dart
│   ├── widgets/
│   │   ├── app_drawer.dart
│   │   └── widgets.dart
│   ├── firebase_options.dart
│   └── main.dart
├── pubspec.yaml
└── README.md
```

---
## Key Dependencies
| Package | Purpose |
|---------|---------|
| `google_sign_in` | Google authentication |
| `googleapis` | Google Drive API integration |
| `extension_google_sign_in_as_googleapis_auth` | Auth bridge between sign-in and APIs |
| `firebase_core` | Firebase initialization |
| `cloud_firestore` | Organisation & workspace data storage |
| `file_picker` | Select files from device storage |
| `share_plus` | Share files and links |
| `url_launcher` | Open external URLs |
| `cached_network_image` | Caching user profile images |
| `shimmer` | Loading animation effects |
| `intl` | Date formatting |
| `path_provider` | Access local file system |
| `shared_preferences` | Persist user settings (dark mode etc.) |

---
## Troubleshooting Common Issues
### 1. Login Not Working on Play Store Version
- Make sure you added **Play App Signing SHA-1** to Firebase Console
- Download a new `google-services.json` after adding the SHA and rebuild

### 2. App Doesn't Show in Firebase Console
- Double-check that the package name in `build.gradle.kts` is `com.aicte.docvault`
- Make sure the app is added to Firebase project

### 3. Gradle Build Errors
- Run `flutter clean` and `flutter pub get`
- Check that Android SDK versions are compatible
- Make sure `google-services.json` is in the correct location

### 4. Keytool Not Found
- Add Java JDK bin directory to your system PATH
- Or use the keytool bundled with Android Studio:
  - Windows: `C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe`
  - Mac: `/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool`

---
## Current Version Info
- **Version Name**: 3.7.0
- **Version Code**: 215
- **Package Name**: com.aicte.docvault
- **Firebase Project**: aicte-docvault

---
Made with ❤️ by Anku & Ashish
