# Unit test – Freenove ESP32-S3-WROOM CAM: USB keyboard and mouse

**Result: works, including in the BIOS.** Tested 27/11/2026 on a Windows laptop.

## How to run
1. Tools: board **ESP32S3 Dev Module**, **USB Mode = USB-OTG (TinyUSB)**, Upload Mode = UART0 / Hardware CDC.
   With any other USB Mode the build fails with `'USB' was not declared in this scope`.
2. Upload `S3_hid.ino` through the COM port, then move the cable to the board's **native USB** port.
   Either port powers the board. With the cable on the native port the Serial Monitor shows nothing, which is expected.
3. In Windows: open Notepad and press BOOT on the board.
4. In the BIOS: Settings → System → Recovery → Advanced startup → Restart now, then
   Troubleshoot → Advanced options → UEFI Firmware Settings → Restart. Press BOOT: the menu selection moves down.
   Leave with Esc → Exit without saving.

## Results
| Test | Result |
|---|---|
| Keyboard + mouse in Windows | works |
| Keyboard in the BIOS (UEFI), board enumerated as keyboard + mouse together | works |
| USB CDC data channel (HID + CDC together) | not tested. No longer part of the design: the NAS agent talks to the DevKit over the network |

## Still to do
- Absolute mouse position: done, see `../S3_abs_mouse/`.
- Repeat the BIOS test on the NAS itself (Lenovo ThinkCentre M93p).
