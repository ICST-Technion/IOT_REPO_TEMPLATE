# Controller firmware – Freenove ESP32-S3-WROOM CAM (KVM + NAS power, one board)

**1/12/2026 – one board:** this sketch is now the whole controller: the KVM, plus Wake-on-LAN, the NAS up/down check
and Firebase, ported from the DevKit WoL test (`Unit Tests/DevKit_wol/`) into `nas_power.h`. Compiles (41% of flash); **not yet run on the
board**. Power: a USB charger on the COM/UART port, and the native USB (OTG) port to the NAS (keyboard + mouse).
Open item from Guy's notes: check that the charger's 5V doesn't feed back into the NAS's USB port.

### Proof of concept checklist
- [ ] Serial Monitor (COM port, before moving the cable): `Ready. Open http://<ip>/`, `NAS power: broadcast ...`,
      and `[firebase] signed in` if Firebase is set up.
- [ ] KVM: `http://<ip>/` shows the NAS screen; clicks and keys work (also from the app).
- [ ] Wake-on-LAN from the board's page: **Wake NAS** → the M93p turns on from full shutdown; the page shows
      Waking… → On.
- [ ] Wake-on-LAN from anywhere: the app (https://nas-kvm.web.app) → Power → **Turn the NAS on** → the NAS turns on,
      `/nas/command` disappears, `/nas/last_command/result` = `sent`.
- [ ] NAS reachable: Samba (445) or SSH (22) answers → state **On**; the app's NAS tab shows the share address.

### Setup for NAS power
1. Library Manager: **FirebaseClient** by Mobizt (2.x).
2. `SECRETS.h` (copy of `ESP32/SECRETS.example.h`, git-ignored): Wi-Fi, and for Firebase:
   - `FIREBASE_API_KEY`: the **web** `apiKey` from `flutter_app/lib/firebase_options.dart`.
   - `FIREBASE_DATABASE_URL`: `https://nas-kvm-default-rtdb.europe-west1.firebasedatabase.app`
   - `FIREBASE_USER_EMAIL` / `FIREBASE_USER_PASSWORD`: an account for the board. Create it in the app (sign up,
     e.g. `w27g14naskvm+s3@gmail.com`), then as the homeowner: Settings → Family members → role **device**.
   - Leave the Firebase values empty to run without Firebase (local network only).
3. In `nas_power.h`: `NAS_MDNS_NAME` = the NAS hostname (`hostname` on the NAS), or `NAS_STATIC_IP`. Without it the
   board still wakes the NAS, but can't tell whether it came up.

# KVM part

Status (27/11/2026): **stages 1–2 work on the board** (clicks, keys, video settings tested; "Type + Enter" and the BIOS
not yet). **Stage 3 (calibration) works on the board** (tested on a laptop screen at an angle).

Checked so far without the board: the page's JavaScript parses, and a headless browser against a mock of the
board's endpoints sent the right commands for clicks (left/right/double), typed text, special keys and live keyboard.
The firmware itself could not be compiled here (no ESP32 toolchain in this environment) – expect possible compile fixes.

## Stages
1. **Video + click (this code):** web page with live video; tap the image → absolute mouse click there.
2. **Keyboard (this code):** text box, special keys (Ctrl+Alt+Del, Esc, Enter, arrows, F1/F2/F10/F12/Del), live keyboard mode.
3. **Calibration (this code):** tap the 4 screen corners once; the board computes a perspective transform
   (`homography.h`) and maps every tap from image to screen coordinates. Saved on the board.
4. **Remote access from other networks:** Tailscale, with the computer the KVM controls (the NAS; the laptop
   for testing) as a subnet router, so a phone on cellular reaches the S3's page. Mostly configuration, no firmware change.
5. Robustness: watchdog, Wi-Fi reconnect, several saved Wi-Fi networks, camera only while viewing, long-run test.
6. Fallback: Firebase, low rate, when the NAS is stuck.
7. KVM screen in the Flutter app.
8. Install on the NAS (Lenovo M93p).

**1/12/2026 – trackpad (API 3):** the board is also a normal (relative) USB mouse. Commands `R DX DY` (move like a
mouse) and `T a|r` (buttons / wheel go to the absolute or the relative mouse). The app's trackpad mode uses it.
Compiles; not yet tested on the board.

**1/12/2026 – app input (API 2):** WebSocket `/ws` for the Flutter app (`flutter_app/`): keys held down and released
separately (modifiers, auto-repeat, Ctrl+click), mouse buttons held (drag), mouse wheel (vertical + horizontal),
in-order delivery. The absolute mouse report now has 5 buttons + wheel + horizontal wheel. `/status` reports `api: 2`.
Optional `#define KVM_TOKEN "..."` in `SECRETS.h` protects `/ws`. Compiles; **not yet tested on the board**.

## Setup
1. Copy `ESP32/SECRETS.example.h` into this folder as `SECRETS.h`, fill WIFI_SSID / WIFI_PASSWORD (2.4GHz). It is git-ignored.
2. Tools: ESP32S3 Dev Module, PSRAM = OPI PSRAM, Partition = Huge APP, **USB Mode = USB-OTG (TinyUSB)**, Upload Mode = UART0 / Hardware CDC.
3. Upload via the COM port, open the Serial Monitor (115200), press EN/RST, note the printed address.
4. Move the cable to the native USB port of the board (connected to the computer to control).
5. Open `http://<address>/` from a phone/laptop on the same Wi-Fi (or `http://nas-kvm.local/`).

## Endpoints
| URL | What |
|---|---|
| `/` | KVM page |
| `/input?t=click\|dbl\|move&x=0..32767&y=0..32767&b=1\|2\|4` | mouse command |
| `/type?s=<url-encoded text>` | type text (ASCII, US layout) |
| `/key?k=enter\|esc\|tab\|backspace\|delete\|up\|down\|left\|right\|home\|end\|pgup\|pgdn\|f1..f12\|win\|alttab\|altf4\|ctrlaltdel` | special key or combination |
| `/capture` | one JPEG frame |
| `/video?res=qvga\|vga\|svga\|xga\|hd\|sxga\|uxga&q=4..63&mirror=0\|1&flip=0\|1` | change resolution / JPEG quality / mirror / flip (saved in flash, kept after restart) |
| `/status` | JSON status: FPS, resolution, quality, Wi-Fi signal |
| `/calibrate?c=x0,y0,...,x3,y3` / `?clear=1` | save the screen corners TL,TR,BR,BL in image coordinates (0..32767) / remove |
| `/takeover` | disconnect the current video viewer (the page calls it on load) |
| `/nas/status`, `POST /nas/wake` | NAS power state (JSON) / send Wake-on-LAN – see `nas_power.h` |
| `ws://<address>/ws` | ordered input stream used by the Flutter app: key down/up (USB HID usages), mouse move / hold buttons / click / wheel, text, ping. Releases everything if the app disconnects or goes silent for 5 s with something held. Protocol in `kvm_s3.ino`, "Input over WebSocket" |
| `:81/frame` | one fresh JPEG frame (low-latency mode: the page pulls the next frame after showing this one) |
| `:81/stream` | MJPEG video, one viewer at a time |

## Stage 1 test
- [x] Page loads, live video shows the screen.
- [x] Tap on an icon in the image → the computer clicks it.
- [x] Right-click and double-click modes work.
- [x] Video settings (resolution, quality, mirror/flip) and the FPS readout.

## Stage 2 test
- [ ] "Type + Enter" with text in Notepad types it on the computer.
- [x] Special keys: arrows, Esc, Win, Alt+Tab; Ctrl+Alt+Del.
- [ ] Live keyboard (from a laptop browser): letters and arrows reach the computer.
- [ ] BIOS: restart the computer, press F2/Del/F1 from the page (whichever its BIOS uses), navigate with arrows.

## Stage 3 test
- [x] Put the camera at an angle to the screen, press Calibrate, tap the 4 corners in order: the blue outline matches the screen.
- [x] A tap on a small target (e.g. a window's X) hits it.
- [ ] A tap outside the screen (on the wall) shows "outside the screen" and does nothing.
- [ ] After a restart of the board the calibration is still there.
- [ ] Changing Mirror/Flip, or between 1280x720 and a 4:3 resolution, shows "re-calibrate".

Tested without the board: the math in `Unit Tests/kvm_homography/` (identity, screen with a wall around it, trapezoid
in perspective, mirrored image, degenerate corners), and the page flow against a mock board using the same math:
on a tilted screen, a tap on a target at screen point (0.75, 0.25) was mapped to (0.75, 0.249) after calibration
(and to (0.64, 0.32) before it).

## Notes
- **Video modes** (low-latency mode tested on the board 27/11/2026: the picture follows the clicks without the 1–2 s lag). *Low latency* (default): the page fetches `:81/frame`, shows it, then fetches the next one, so frames
  can never pile up in the network and the picture is never behind the clicks. *Smooth stream*: MJPEG from `:81/stream`;
  smoother, but on a slow network (seen on a phone hotspot) frames queue up and the picture lagged 1–2 s behind clicks.
- **When the video drops** (stream error, board restarted, Wi-Fi lost) the page hides the last frame and shows
  "Video disconnected, reconnecting..." instead of a frozen image, and reconnects by itself. A silent drop is detected
  from `/status` (two failed or not-streaming answers in a row, polled every 2 s).
- **Video settings:** the page has a resolution dropdown, a quality slider (lower = sharper but fewer FPS), Mirror and Flip
  checkboxes (both off by default) and a live FPS readout. The camera buffers are allocated for the largest size (UXGA), so any resolution can be chosen at run time.
- **One video viewer at a time.** A second viewer used to wait forever behind a stale one (seen on the first test:
  the page stayed on "Connecting to the camera..." while `:81/stream` worked directly). Now the page calls `/takeover`
  once on load, then shows a plain MJPEG stream and reconnects only if the stream drops. (An earlier version also
  restarted the stream when the browser didn't report a frame within 8 s – that killed its own working stream: an image
  for a second, then black.) To check the video server alone: `http://<ip>:81/stream`.
- Only English (ASCII) text can be typed: the board sends US-layout key codes. Hebrew letters are skipped.
- Finding the board's address with the cable on the native USB port: `http://nas-kvm.local/` (works on most
  computers/phones), or the router's device list, or briefly reconnect the cable to COM and read the Serial Monitor
  (the address is printed every 30 s).
