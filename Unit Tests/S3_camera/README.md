# Unit test – Freenove ESP32-S3-WROOM CAM: camera

**Result: works. Camera is an OV2640.** Tested 27/11/2026.

## How to run
1. Arduino IDE, board package **esp32 by Espressif Systems**, board **ESP32S3 Dev Module**.
2. Tools: **PSRAM = OPI PSRAM**, **Partition Scheme = Huge APP (3MB No OTA/1MB SPIFFS)**, USB Mode = Hardware CDC and JTAG. Core Debug Level = Info to see FPS in the Serial Monitor.
3. File → Examples → ESP32 → Camera → **CameraWebServer**.
4. In `board_config.h` (or the top of the `.ino`) enable **only** `#define CAMERA_MODEL_ESP32S3_EYE`.
   `CAMERA_MODEL_ESP_EYE` (without S3) is a different board: it makes the sketch crash in a reboot loop (LoadProhibited, EXCVADDR 0x0).
5. Fill in `ssid` / `password` (2.4GHz network only), upload, open Serial Monitor at 115200, press EN/RST, open `http://<ip>` and click Start Stream.
6. FPS is printed per frame: `MJPG: ...B ...ms (x fps), AVG: ... (x fps)`.

## Results (filming a laptop screen)
| Resolution | Quality | FPS | Text readable |
|---|---|---|---|
| HD (1280×720) | ~50 | ~12 | yes |

## Lessons
- **The laptop and the board must be on the same network.** On a large network (10.x address, e.g. campus) devices can't reach each other: Chrome shows ERR_CONNECTION_TIMED_OUT. A home router or phone hotspot works.
- **The stream slows down over time** if several tabs / Start Stream clicks open several streams, or the Serial Monitor fills up. Keep one tab, clear the Serial Monitor, press EN/RST to recover. Our firmware should allow a single viewer and always send the latest frame.
- H-Mirror was turned on to get the right orientation. The app must know this when mapping a tap on the image to a mouse position.
- 5–10 FPS is enough for a KVM; readability matters more than FPS.
