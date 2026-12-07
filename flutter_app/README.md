# Home NAS – Flutter app (group 14)

One app for the whole project. Each part is a tab, and new parts are added as new tabs:

| Tab | What it does | Needs |
|---|---|---|
| **Home** | NAS state + shortcuts to the other tabs | – |
| **KVM** | Full remote control of the NAS computer: live picture, mouse, keyboard (also in the BIOS) | the KVM board (`ESP32/kvm_s3`, firmware API 2) |
| **Power** | Turn the NAS on: through Firebase (from anywhere), through the controller (home network / Tailscale), or from the phone itself | the controller (`ESP32/kvm_s3`) + Firebase |
| **NAS** | Shared-folder address, "is Samba up?", later the files cached on the DevKit | NAS IP |
| Settings (⚙ on Home) | Board / NAS addresses, account, family members (homeowner) | – |

Without Firebase configured the app runs in **local mode** (KVM + local Wake-on-LAN). With Firebase, everyone signs in;
the first account becomes the homeowner, later accounts wait for the homeowner's approval.

## KVM controls

**Two mouse modes** (switch in the bar under the video or in the KVM settings):
- **Tap to click** (default): the board's *absolute* mouse – the pointer goes where you touch the camera picture
  (uses the 4-corner calibration).
- **Trackpad**: the board's *relative* mouse, like a laptop trackpad or a USB mouse – the whole area (also around the
  picture) is the pad, the picture is only for looking. Doesn't depend on the camera angle or the calibration, the
  pointer never jumps, and the computer's pointer acceleration applies. Speed in the KVM settings.

| Gesture / control | Tap-to-click mode (default) | Trackpad mode |
|---|---|---|
| Tap | click there (Left / Right / Mid chosen below the video) | click at the pointer |
| Two quick taps | double click | double click |
| Long press | right click | – |
| Long press + drag | drag (select, move windows) | drag |
| One-finger swipe | move the pointer without clicking (hover) | move the pointer |
| Two fingers | scroll (vertical + horizontal) | scroll |
| Two-finger tap | – | right click |

- **Zoom** button: pinch/pan the picture to read small text; taps still click the right spot.
- **Hold**: keeps the left button pressed (drag with separate taps). **✋**: release every key and button.
- **Keyboard ("Keys")**:
  - Modifier bar Ctrl / Shift / Alt / Win / AltGr: *tap* = for the next key or click only, *long press* = held down
    (lock icon) until tapped again – e.g. Shift+click, Ctrl+click, Alt held while pressing Tab several times.
  - Live typing field: every letter typed on the phone keyboard goes out immediately, Backspace and Enter included.
    Only English/US-layout characters (Hebrew can't be typed – the board sends US key codes).
  - "Paste" button: type a longer text or the clipboard (new lines = Enter).
  - Every key on the panel is a real key: down while the finger is on it, so the computer auto-repeats it.
  - Tabs: Keys (Esc, Tab, arrows, Home/End, PgUp/PgDn, Ins/Del, PrtSc, Menu, Caps...), F1–F12, BIOS (F1 setup /
    F12 boot menu on the M93p, arrows, +/−), Shortcuts (Ctrl+C/V/X/Z/A/S/F/L, Alt+Tab, Alt+F4, Win+L/D/E/R,
    Ctrl+Shift+Esc, Ctrl+Alt+T), System (Ctrl+Alt+Del, Linux consoles Ctrl+Alt+F1…F7, **Magic SysRq** including a
    safe "REISUB" reboot of a frozen Linux).
- A laptop / tablet / Bluetooth keyboard is passed through key by key (toggle in the KVM settings).
- KVM settings (sliders icon): 4-corner calibration, tap-to-click vs trackpad, trackpad speed, pause video,
  resolution, JPEG quality, mirror, flip, board stats.

## How the app talks to the board
- **Video:** `GET http://<board>:81/frame` in a loop – the next frame is requested only after the previous one
  arrived, so the picture never lags behind the clicks.
- **Input:** one WebSocket `ws://<board>/ws`, so keys and clicks arrive in order (separate HTTP requests could
  arrive out of order). Protocol in `ESP32/kvm_s3/kvm_s3.ino` ("Input over WebSocket"). Key codes are USB HID usages.
  If the app disconnects, or goes silent for 5 s while something is held, the board releases every key and button.
- **Settings:** `/status`, `/video`, `/calibrate` over HTTP (same as the board's own web page).
- Optional access token: `#define KVM_TOKEN "..."` in `SECRETS.h`, and the same value in the app's settings.

## Run it

```bash
cd flutter_app
flutter pub get
flutter test                        # unit tests (keys, protocol, Wake-on-LAN packet)
dart run tool/mock_board.dart       # fake KVM board on :8080 / :8081 – prints every command the app sends
flutter run -d chrome               # or an Android phone (needs Android Studio / the Android SDK)
```

With the mock board: Settings → KVM address `localhost`, control port `8080`, video port `8081`.
To skip the Firebase sign-in while developing: `flutter run -d chrome --dart-define=LOCAL_ONLY=true`.
With the real board: its IP (reserve a fixed IP in the router), ports 80 / 81.

**Web version online:** https://nas-kvm.web.app (Firebase Hosting). To publish a new version:
```bash
flutter build web && firebase deploy --only hosting --project nas-kvm
```

The **phone app** (Android / iOS) is the real target. The web version is for development: a browser can't send
Wake-on-LAN or test port 445, and a page served over HTTPS can't reach the board's plain-HTTP address.

## Firebase setup (once, by whoever owns the Firebase project)
**Done 1/12/2026:** project `nas-kvm` (Realtime Database in europe-west1, rules deployed), app connected for
Android and web (iOS needs `flutterfire configure` again on a Mac with full Xcode), first homeowner signed up.

1. Log in to the Firebase CLI with the account that will own the project:
   `firebase login:add` (then `firebase login:use <email>`).
2. In the [Firebase console](https://console.firebase.google.com) with that account: **Add project**
   (Analytics not needed). Then:
   - **Authentication → Sign-in method → Email/Password → Enable**.
   - **Realtime Database → Create database**, location `europe-west1`, start in **locked mode**.
3. Connect the app (writes `lib/firebase_options.dart` and the Android/iOS config files):
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=<project-id> --platforms=android,ios,web
   ```
4. Deploy the database rules from `firebase/database.rules.json`:
   ```bash
   firebase deploy --only database --project <project-id>
   ```
5. Open the app and **create an account – the first one becomes the homeowner**. Family members create their own
   accounts; the homeowner approves them in Settings → Family members.
6. For the DevKit: create a user for it in Authentication (email + password → `SECRETS.h`), and give it the role
   `device` (add `/users/<uid>` = `{name: "DevKit", role: "device"}` in the console, or via Settings → Family
   members once it has a record).

The generated Firebase config (API key, project id) is not a secret – access is controlled by the sign-in and the
database rules – so it is committed like in any Flutter + Firebase project.

### Database layout
```
/owner                 uid of the first homeowner
/users/<uid>           {name, email, role: homeowner|family|pending|blocked|device}
/nas/command           {action: wake, by, byName, at}   ← app; the controller (S3) wakes the NAS and deletes it
/nas/last_command      {action, result: sent|already_on|error, at}   ← controller
/nas/status            {state: off|waking|on|no_response, nas_ip, since_wake_s, last_boot_s, brain_ip, rssi,
                        updated}   ← controller, on every change and every 60 s
```

## Code map
```
lib/main.dart, app.dart                 start-up, sign-in gate, the tab shell
lib/core/app_settings.dart              addresses and preferences stored on the phone
lib/core/firebase_service.dart          sign-in, roles, NAS status / commands / log, users
lib/core/net/                           Wake-on-LAN packet, UDP / TCP (stubbed on the web)
lib/features/kvm/                       KVM: client (protocol), video + gestures, keyboard panel, settings sheet
lib/features/power/, nas/, home/, auth/, settings/
tool/mock_board.dart                    fake KVM board for development
firebase/database.rules.json            Realtime Database security rules
```
To add a new part of the project: a new folder under `lib/features/`, and a tab in `lib/app.dart`.

## Tested so far (1/12/2026)
- Unit tests pass (14).
- In Chrome against the mock board: video, tap-click, long-press right click, long-press drag, live typing with
  Enter/Backspace, one-shot Ctrl + key, holding a key, physical keyboard pass-through (including Ctrl/Shift
  combinations), 4-corner calibration.
- Firmware (`ESP32/kvm_s3`) compiles with the new WebSocket input; **not yet run on the board**.
- Firebase: project `nas-kvm` connected; sign-up of the first homeowner works and the role is stored correctly.
- Not yet: the real board, an Android/iOS phone (two-finger scroll and pinch need a touch screen), the DevKit side
  of Firebase (NAS state, commands).
