# Push Notifications - iOS

AstroPay can send push notifications to your users through your app, for example to tell them about a new movement. Your app receives every push, as it does today, and hands it to the SDK. The SDK answers whether the push belongs to AstroPay.

| Who | Does what |
|-----|-----------|
| Your app | Asks for the notification permission, receives the pushes and the taps, gives the SDK the push token, and opens the SDK when it is closed |
| The SDK | Recognizes AstroPay pushes, tells your app how to present them, and goes to the right screen when the user taps |
| Your app | Handles every push that is not from AstroPay, exactly as before |

The SDK has no Firebase dependency and never requests the notification permission. Your app needs Firebase Cloud Messaging (FCM), because AstroPay sends the pushes through it.

## Requirements

Push notifications are available from version **1.0.18**.

**1. Set up Firebase Cloud Messaging.** Add the `FirebaseMessaging` product and your `GoogleService-Info.plist` to your app, and upload your APNs key to your Firebase project.

**2. Add the capabilities.** In Xcode, open **Signing & Capabilities** for your app target and add:

- **Push Notifications**
- **Background Modes**, with **Remote notifications** selected. Silent pushes need it. It adds this to your `Info.plist`:

```xml
<key>UIBackgroundModes</key>
<array>
    <string>remote-notification</string>
</array>
```

**3. Set the notification delegate before the launch finishes.** Assign `UNUserNotificationCenter.current().delegate` inside `application(_:didFinishLaunchingWithOptions:)`. If you set it later, the tap that launched the app is lost.

**4. Request the notification permission and register for remote notifications.** Silent pushes do not need the permission, so register even if the user denies it.

```swift
import AstroConnectSDK
import FirebaseCore
import FirebaseMessaging
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseApp.configure()
        Messaging.messaging().delegate = self // See "The Push Token"
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        application.registerForRemoteNotifications()
        return true
    }
}
```

In a SwiftUI app, connect it with `@UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate` in your `App`.

**5. Contact the AstroPay integrations team before going live.** AstroPay sends the pushes through your Firebase project, so this must be set up together with the team.

## Receiving a Push

Call `AstroConnect.handlePush` from **both** callbacks below, because neither of them receives every push. It returns `nil` when the push is not from AstroPay, and then your app handles it.

```swift
extension AppDelegate: UNUserNotificationCenterDelegate {

    // Visible pushes, with the app in the foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if let options = AstroConnect.handlePush(notification.request.content.userInfo) {
            completionHandler(options)
            return
        }
        // Not from AstroPay: present your own push as you already do
        completionHandler([.banner, .list, .sound])
    }
}

extension AppDelegate {

    // Silent pushes
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        if AstroConnect.handlePush(userInfo) != nil {
            completionHandler(.newData)
            return
        }
        // Not from AstroPay: handle your own push here
        completionHandler(.noData)
    }
}
```

If the same push reaches both callbacks, the SDK processes it once.

Receiving a push never changes the screen. Only a tap does.

> To check the owner of a push without handling it, use `AstroConnect.isAstroPayPush(userInfo)`.

> **Note:** `handlePush`, `handlePushTap` and `updatePushToken` must be called on the main actor. If your notification delegate is a separate class, mark it with `@MainActor`.

## Handling the Tap

The system reports every tap in the same callback, with the app open, in background or closed. Pass it to `AstroConnect.handlePushTap`. Add this method to the `UNUserNotificationCenterDelegate` extension:

```swift
func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
) {
    switch AstroConnect.handlePushTap(response.notification.request.content.userInfo) {
    case .openSdk(let deeplink):
        PushRouter.shared.openRequest = PushOpenRequest(deeplink: deeplink)
    case .handled:
        break
    case .notAstroPay:
        // Not from AstroPay: handle your own tap here
        break
    @unknown default:
        break
    }
    completionHandler()
}
```

| Result | Meaning | What to do |
|--------|---------|------------|
| `.openSdk(deeplink:)` | The SDK is closed | Open the SDK with this `deeplink` in the configuration. It is `nil` when the push has no destination: open the SDK anyway |
| `.handled` | The SDK is open and received the tap | Nothing |
| `.notAstroPay` | The push is not from AstroPay | Handle it as usual |

When the tap launches the app, it arrives before your first view exists. Keep the request until the UI can open the SDK:

```swift
import AstroConnectSDK
import Combine
import Foundation

struct PushOpenRequest {
    let deeplink: String?
}

@MainActor
final class PushRouter: ObservableObject {
    static let shared = PushRouter()

    @Published var openRequest: PushOpenRequest?
    private(set) var pushToken: String?

    // See "The Push Token"
    func pushTokenDidChange(_ token: String) {
        pushToken = token                   // For the next time the SDK opens
        AstroConnect.updatePushToken(token) // For the SDK that is open or pre-loaded now
    }
}
```

```swift
import AstroConnectSDK
import SwiftUI

struct AstroPaySession: Identifiable {
    let id = UUID()
    let configuration: AstroConfiguration
}

struct ContentView: View {
    @State private var session: AstroPaySession?

    var body: some View {
        Button("Open AstroPay") {
            openAstroPay()
        }
        .fullScreenCover(item: $session) { session in
            AstroConnectView(configuration: session.configuration) { result in
                switch result {
                case .closed, .failure:
                    self.session = nil
                default:
                    break
                }
            }
        }
        .onReceive(PushRouter.shared.$openRequest) { request in
            guard let request = request else { return }
            openAstroPay(deeplink: request.deeplink)
            // Clear the request, so it does not open the SDK again
            DispatchQueue.main.async { PushRouter.shared.openRequest = nil }
        }
    }

    // Creates a new configuration each time, with the latest token
    private func openAstroPay(deeplink: String? = nil) {
        session = AstroPaySession(
            configuration: AstroConfiguration(
                environment: "sandbox",
                appIssuer: "your-app-issuer",
                clientId: "your-client-id",
                partnerUserId: "your-partner-user-id",
                accessToken: "your-access-token",
                deeplink: deeplink,
                pushToken: PushRouter.shared.pushToken
            )
        )
    }
}
```

In a UIKit app, present the SDK as shown in [UIKit](README.md#uikit), with the same `deeplink` and `pushToken` in the configuration. If the tap arrives before your root view controller is on screen, keep the request and present the SDK afterwards.

Keep in mind:

- **Cold start.** When the app is closed, the result is `.openSdk`. If your app must sign the user in or get an access token first, keep the `deeplink` and open the SDK when you are ready. The SDK does not keep it for you.
- **Do not interpret the `deeplink`.** Pass it as you received it. It takes priority over `flow`.
- **One configuration per opening.** Each configuration instance opens its `deeplink` once. Create it when you open the SDK, as above, never inside a `body`.

## The Push Token

AstroPay needs the FCM registration token of your app to send pushes to the user's device. The APNs device token is not accepted. The SDK never asks Firebase for the token: your app provides it in two ways, and both are needed.

| When | How |
|------|-----|
| Every time you open or [pre-load](README.md#pre-loading) the SDK | `pushToken` in the configuration |
| When the token changes | `AstroConnect.updatePushToken(token)`. It reaches an SDK that is open or pre-loaded, and does nothing otherwise |

Keep the latest token in one place, like `PushRouter` above, and always build the configuration with it. The first token and every change arrive in the same Firebase callback:

```swift
extension AppDelegate: MessagingDelegate {

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken = fcmToken else { return }
        PushRouter.shared.pushTokenDidChange(fcmToken)
    }
}
```

If you disabled method swizzling in Firebase, also set `Messaging.messaging().apnsToken` in `application(_:didRegisterForRemoteNotificationsWithDeviceToken:)`. Without it, Firebase cannot deliver pushes to the device.

- Do not reuse an old configuration: it brings its old token back.
- A blank token is ignored.
- A different `deeplink` or `pushToken` does not discard a pre-load. The SDK uses the values of the configuration you pass to `AstroConnectView`. If that configuration has no `pushToken`, the pre-loaded SDK keeps the one it has.
- Logging out of AstroPay inside the SDK does not stop the pushes to that device. Your app does not need to call anything.

## What to Expect

A **visible** push shows a notification. A **silent** push shows nothing, and only refreshes information in the SDK.

| App state | Visible push | Tap | Silent push |
|-----------|--------------|-----|-------------|
| SDK open | The notification appears over the SDK | The open SDK goes to the destination (`.handled`) | The SDK refreshes |
| App open, SDK closed | The notification appears over your app | Your app opens the SDK (`.openSdk`) | No effect |
| App in background | The system shows the notification | Your app comes to the front. `.handled` if the SDK was open, `.openSdk` if not | The SDK refreshes if it was open |
| App closed | The system shows the notification | Your app starts and opens the SDK (`.openSdk`) | No effect |

Silent pushes act only while the SDK is open. They are not kept for later.

> iOS decides when to deliver silent pushes to an app in background, and may delay or drop them.

## Testing Your Integration

AstroPay marks its own pushes, so you never add anything to them in production. To simulate one, add `origin` with the value `AP_PLATFORM` at the top level of the payload, next to `aps`. Save this as `push.apns`:

```json
{
  "aps": {
    "alert": { "title": "AstroPay", "body": "You have a new movement" },
    "sound": "default"
  },
  "origin": "AP_PLATFORM",
  "deeplink": "x://activities"
}
```

Then send it to a booted simulator:

```bash
xcrun simctl push booted <your-bundle-id> push.apns
```

If you send it through Firebase instead, put `origin` and `deeplink` in `data`. Use a real device to test silent pushes.

Check that:

- [ ] With the SDK open, the notification appears, the screen does not change, and the tap opens the activities.
- [ ] With the app open and the SDK closed, the notification appears, and the tap opens the SDK in the activities.
- [ ] With the app in background, the tap brings the app back and opens the activities, both with the SDK open and closed.
- [ ] With the app closed, the tap starts the app and opens the SDK in the activities.
- [ ] After you close the SDK, it does not open again by itself.
- [ ] The same push without `origin` reaches your own push handling, both when it arrives and when it is tapped.
- [ ] The configuration has a non-nil `pushToken` when you open the SDK.
