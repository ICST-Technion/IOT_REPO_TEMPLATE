HOME NAS + KVM – GROUP 14

**<u>HARDWARE UNIT TESTS REPORT -</u>**

<table>
<colgroup>
<col style="width: 2%" />
<col style="width: 20%" />
<col style="width: 26%" />
<col style="width: 26%" />
<col style="width: 23%" />
</colgroup>
<thead>
<tr class="header">
<th></th>
<th><strong>Hardware name</strong></th>
<th><strong>Test conditions and results when relevant</strong></th>
<th><strong>Test code filename in git repo – UNIT TESTS sub
folder</strong></th>
<th><strong>References – if any</strong></th>
</tr>
</thead>
<tbody>
<tr class="odd">
<td>1</td>
<td><p>Freenove ESP32-S3-WROOM CAM –</p>
<p>camera (OV2640)</p></td>
<td><p>Filmed a laptop screen over home Wi-Fi. HD 1280×720, JPEG quality
~50: ~12 FPS, and the text on the screen was readable.</p>
<p>Settings: ESP32S3 Dev Module, PSRAM = OPI, Huge APP, camera model
CAMERA_MODEL_ESP32S3_EYE (CAMERA_MODEL_ESP_EYE causes a reboot
loop).</p></td>
<td><p>CameraWebServer (Arduino-ESP32 example)</p>
<p>Notes: S3_camera/README.md</p></td>
<td>Arduino-ESP32 CameraWebServer example (Espressif)</td>
</tr>
<tr class="even">
<td>2</td>
<td><p>Freenove ESP32-S3-WROOM CAM –</p>
<p>USB keyboard + mouse (HID)</p></td>
<td><p>Connected through the board's native USB port to a Windows
laptop. Keyboard and mouse work in Windows and in the BIOS/UEFI menu
(one Down-arrow per BOOT press).</p>
<p>Also works in Linux on the NAS (Lenovo M93p). USB Mode = USB-OTG (TinyUSB). Not tested yet: the BIOS of the NAS. (Absolute mouse position: row 5.)</p></td>
<td>S3_hid/S3_hid.ino</td>
<td>https://docs.espressif.com/projects/arduino-esp32/en/latest/api/usb.html</td>
</tr>
<tr class="odd">
<td>3</td>
<td><p>Freenove ESP32-S3-WROOM CAM –</p>
<p>built-in microSD slot</p></td>
<td><p>32GB card, FAT32, SD_MMC in 1-bit mode.
Writing and reading a file works.</p>
<p>1 MB write: 519 ms (~1.9 MB/s). 1 MB read: 289 ms (~3.5
MB/s).</p></td>
<td>S3_sd/S3_sd.ino</td>
<td>Arduino-ESP32 SD_MMC example (SDMMC_Test); Freenove ESP32-S3-WROOM
board pinout</td>
</tr>
<tr class="even">
<td>4</td>
<td>OLED display 2.42" SSD1309 (I2C) on the DevKit</td>
<td>Works: text and a moving progress bar are drawn on the display. On the ESP32-S3 (one board): not tested yet.</td>
<td>DevKit_oled/DevKit_oled.ino</td>
<td>U8g2 library (SSD1309 128x64): https://github.com/olikraus/u8g2</td>
</tr>
<tr class="odd">
<td>5</td>
<td>Freenove ESP32-S3-WROOM CAM – USB mouse with absolute position
(HID)</td>
<td>Works on a Windows laptop: each BOOT press jumps the pointer to a
corner of the screen, then clicks in the center. Custom HID descriptor next to the keyboard. Also works in Linux
on the NAS (Lenovo M93p). Not tested yet: the BIOS.</td>
<td>S3_abs_mouse/S3_abs_mouse.ino</td>
<td>https://docs.espressif.com/projects/arduino-esp32/en/latest/api/usb.html</td>
</tr>
</tbody>
</table>

**<u>COMMUNICATION AND NETWORK UNIT TESTS REPORT -</u>**

<table>
<colgroup>
<col style="width: 2%" />
<col style="width: 20%" />
<col style="width: 26%" />
<col style="width: 26%" />
<col style="width: 23%" />
</colgroup>
<thead>
<tr class="header">
<th></th>
<th><strong>Interface name</strong></th>
<th><strong>Test conditions and results when relevant</strong></th>
<th><strong>Test code filename in git repo – UNIT TESTS sub
folder</strong></th>
<th><strong>References – if any</strong></th>
</tr>
</thead>
<tbody>
<tr class="odd">
<td>1</td>
<td>Wi-Fi + HTTP: MJPEG video stream from the ESP32-S3 to a browser</td>
<td>Laptop and board on the same Wi-Fi network (2.4GHz): the stream works well with one viewer, ~12 FPS at HD.</td>
<td><p>CameraWebServer (Arduino-ESP32 example)</p>
<p>Notes: S3_camera/README.md</p></td>
<td>Arduino-ESP32 CameraWebServer example (Espressif)</td>
</tr>
<tr class="even">
<td>2</td>
<td>Wake-on-LAN magic packet: DevKit → NAS (Lenovo M93p), from full
shutdown</td>
<td>Works: a magic packet (UDP broadcast, port 9) from a laptop and from the ESP32 DevKit powers the NAS on from full shutdown within a few seconds. From the ESP32-S3 (one board): not tested yet.</td>
<td><p>DevKit_wol/DevKit_wol.ino; PowerShell script (laptop)</p>
<p>Notes: DevKit_wol/README.md, NAS_wol/README.md</p></td>
<td></td>
</tr>
<tr class="odd">
<td>3</td>
<td>NAS status check: TCP port 445 / 22 (ESP32-S3 → NAS)</td>
<td>Not tested yet</td>
<td>ESP32/kvm_s3/nas_power.h; flutter_app/lib/core/net/net_io.dart</td>
<td></td>
</tr>
<tr class="even">
<td>4</td>
<td>Firebase Realtime Database: commands and status (app ↔︎ ESP32-S3)</td>
<td>App side works: sign-up and sign-in, user roles stored in /users, database rules deployed. Controller side (reads /nas/command, writes /nas/status): code written, not tested on the board yet.</td>
<td>flutter_app/lib/core/firebase_service.dart; flutter_app/firebase/database.rules.json; ESP32/kvm_s3/nas_power.h</td>
<td>FlutterFire (firebase_auth, firebase_database): https://firebase.flutter.dev</td>
</tr>
<tr class="odd">
<td>5</td>
<td>Firebase Cloud Messaging: push notifications to the app</td>
<td>Not tested yet</td>
<td></td>
<td></td>
</tr>
<tr class="even">
<td>6</td>
<td>Firebase Storage: cached files / screenshots outside the home</td>
<td>Not tested yet</td>
<td></td>
<td></td>
</tr>
<tr class="odd">
<td>7</td>
<td>HTTP over the home network: NAS agent ↔︎ ESP32-S3 (ready, active
transfer, recent files, shutdown)</td>
<td>Not tested yet</td>
<td></td>
<td></td>
</tr>
<tr class="even">
<td>8</td>
<td>Keyboard/mouse commands: app → ESP32-S3 (home Wi-Fi; Firebase from
outside)</td>
<td>Against a mock board in Chrome: video, tap-click, long-press right click and drag, live typing with Enter/Backspace, Ctrl/Shift combinations, physical keyboard pass-through, 4-corner calibration. Input goes over one WebSocket (/ws).</td>
<td>flutter_app/lib/features/kvm/; flutter_app/tool/mock_board.dart</td>
<td></td>
</tr>
<tr class="odd">
<td>9</td>
<td>Samba file share (NAS ↔︎ computers and phones), including full_audit
log</td>
<td>Works: the Samba share on the NAS (Linux) opens from a Mac over the local network.</td>
<td>flutter_app/lib/features/nas/nas_screen.dart (Samba address and status in the app)</td>
<td></td>
</tr>
<tr class="even">
<td>10</td>
<td>Tailscale: reaching the Samba share from outside the home</td>
<td>Not tested yet</td>
<td></td>
<td></td>
</tr>
</tbody>
</table>
