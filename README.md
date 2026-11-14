# PayChat

iOS chat + payment simulator. SwiftUI + Firebase (Auth, Firestore). iOS 17+.

See `DESIGN.md` for architecture, data model and flows.

## Files

```
PayChat/
  App/        PayChatApp.swift, RootView.swift
  Models/     Models.swift
  Services/   AuthService, ChatService, PaymentService, Stores
  Views/      AuthView, ChatListView, NewChatView, ChatView, MoneySheet, WalletView
  Views/Components/  Theme, MessageBubble, PinPadView
firestore.rules
project.yml         (XcodeGen spec, makes the .xcodeproj)
```

## Setup

You need a Mac with Xcode 15 or newer (lab Mac, a friend's, or a rented cloud Mac like MacinCloud).

### 1. Firebase console

1. Create project at console.firebase.google.com.
2. Add iOS app. Bundle ID: `com.yourname.PayChat` (must match Xcode exactly).
3. Download `GoogleService-Info.plist`.
4. Authentication → Sign-in method → enable **Email/Password**.
5. Firestore Database → Create database → any region → start in production mode.
6. Firestore → Rules → paste `firestore.rules` → Publish.

### 2. Xcode project (fast way, XcodeGen)

No `.xcodeproj` is shipped. `project.yml` generates it.

```bash
brew install xcodegen
cd PayChat            # folder containing project.yml
# put GoogleService-Info.plist inside PayChat/PayChat/
# edit bundle ID in project.yml if yours differs
xcodegen
open PayChat.xcodeproj
```

Then in Xcode: pick a simulator, Run. Packages (FirebaseAuth, FirebaseFirestore), iOS 17, Face ID text and Swift 5 mode are already set.

### 2b. Xcode project (manual way)

1. File → New → Project → iOS App. Name `PayChat`, SwiftUI, Swift. Same bundle ID as Firebase.
2. Delete generated `ContentView.swift` and `PayChatApp.swift`.
3. Drag `PayChat/` folder contents (App, Models, Services, Views) in. Tick "Copy items if needed".
4. Drag `GoogleService-Info.plist` in.
5. File → Add Package Dependencies → `https://github.com/firebase/firebase-ios-sdk` → add **FirebaseAuth** and **FirebaseFirestore**.
6. Target → General → Minimum Deployments → iOS 17.0.
7. Target → Info → add `Privacy - Face ID Usage Description` = `Confirm payments with Face ID`.
8. Xcode 16+: Build Settings → Swift Language Version → Swift 5.
9. Run.

## Demo script

1. Run on two simulators (Xcode → Window → Devices and Simulators, or run once, change target, run again).
2. Sign up as A and B. Both get ৳1,000.
3. A: Chats → pencil → B's email → Chat.
4. Send a text. Shows on B instantly.
5. A: "+" → Send money → ৳200 → PIN. Both wallets update live (A ৳800, B ৳1,200).
6. B: "+" → Request money → ৳50. A sees Pay / Decline. Pay → PIN → card turns "Paid".
7. Try sending more than balance → blocked.
8. Face ID on simulator: Features → Face ID → Enrolled, then Matching Face when prompted.

## Troubleshooting

- `Missing or insufficient permissions`: rules not published, or rules from test mode expired. Paste `firestore.rules` again.
- Stuck on spinner after sign up: user doc failed to write. Check rules, tap Sign out, sign up with a new email.
- `No such module 'FirebaseFirestore'`: package not added to the app target.
