# twilio_test

Flutter test harness and automated verification suite for [`twilio_video`](https://pub.dev/packages/twilio_video) (`0.1.1`) and [`twilio_conversations_chat`](https://pub.dev/packages/twilio_conversations_chat) (`0.1.2`), configured primarily for **iOS 15.0+**.

## App & Test Structure

- `lib/screens/video_test_screen.dart`: Interactive tester for all 8 `TwilioVideo` methods, `TwilioConnectOptions` toggles (including `enableVideo: false` for iOS Simulator), data track messaging, and `TwilioVideoView` (`UiKitView`) with `Fill`/`Fit` scaling.
- `lib/screens/conversations_test_screen.dart`: Interactive tester for all 14 `TwilioConversations` methods (`getPlatformVersion`, `initialize`, `updateToken`, `shutdown`, `createConversation`, `getMyConversations`, `getConversation`, `joinConversation`, `leaveConversation`, `addParticipant`, `removeParticipant`, `getParticipants`, `sendMessage`, `getMessages`).
- `lib/screens/event_log_screen.dart`: Real-time `EventChannel` diagnostics stream with filtering (`All`, `Video`, `Chat`, `Errors`).
- `test/`: Unit, iOS method/event channel contract, and widget tests.
- `integration_test/ios_plugin_test.dart`: On-device / Simulator iOS integration tests (with optional `--dart-define` live Twilio JWT verification).

## Twilio Credentials & In-App Token Generation (`env.json`)

You can enter your Twilio API keys directly in the **Keys** tab inside the app to mint Video and Conversations Access Token JWTs on the fly, or pre-load them from `env.json` on your Mac (add `env.json` to `.gitignore` before adding real credentials):

```json
{
  "TWILIO_ACCOUNT_SID": "",
  "TWILIO_API_KEY_SID": "",
  "TWILIO_API_SECRET": "",
  "TWILIO_CONVERSATIONS_SERVICE_SID": "",
  "TWILIO_IDENTITY": "ios-tester",
  "TWILIO_ROOM_NAME": "ios-test-room",
  "TWILIO_VIDEO_TOKEN": "",
  "TWILIO_CHAT_TOKEN": ""
}
```

Pass `--dart-define-from-file=env.json` to pre-fill the app UI (and auto-generate tokens when connecting/initializing or running live integration tests).

## Running Automated Tests

```bash
flutter pub get
flutter analyze
flutter test -r expanded
```

## Running on iOS (macOS + Xcode 15+)

Both `twilio_video` (`0.1.1`) and `twilio_conversations_chat` (`0.1.2`) depend on newer Twilio iOS SDK versions (`TwilioVideo >= 5.11.3`, `TwilioConversationsClient >= 4.0.9`) that are distributed via **Swift Package Manager (SwiftPM)** rather than CocoaPods Trunk.

1. Enable Swift Package Manager in Flutter (skip `pod install`):
   ```bash
   flutter config --enable-swift-package-manager
   flutter clean
   flutter pub get
   ```
2. Launch the manual test app on an iOS Simulator or iPhone:
   ```bash
   flutter run -d <IOS_SIMULATOR_OR_DEVICE_ID> --dart-define-from-file=env.json
   ```
3. Run the iOS integration tests:
   ```bash
   flutter test integration_test/ios_plugin_test.dart -d <IOS_SIMULATOR_OR_DEVICE_ID>

   # With live Twilio JWTs from env.json:
   flutter test integration_test/ios_plugin_test.dart -d <IOS_SIMULATOR_OR_DEVICE_ID> --dart-define-from-file=env.json
   ```
