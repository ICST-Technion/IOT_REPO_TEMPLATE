# Unit test – Freenove ESP32-S3-WROOM CAM: built-in microSD slot

**Result: works.** Tested 27/11/2026 with a 32GB card formatted as FAT32.

## How to run
1. Format the card as **FAT32** (Windows offers FAT32 for cards up to 32GB) and insert it in the slot on the back of the board.
2. Tools: board **ESP32S3 Dev Module**, USB Mode = **Hardware CDC and JTAG**. Cable on the COM port.
3. Upload `S3_sd.ino`, open the Serial Monitor at 115200, press EN/RST.

## Pins (SD_MMC, 1-bit mode) – verified
`SD_MMC.setPins(39, 38, 40)` = CLK 39, CMD 38, D0 40, then `SD_MMC.begin("/sdcard", true)`.

## Results
| Test | Result |
|---|---|
| Card size | 30436 MB |
| Write + read a small file | works |
| Write 1 MB (4 KB blocks) | 519 ms ≈ 1.9 MB/s |
| Read 1 MB (4 KB blocks) | 289 ms ≈ 3.5 MB/s |

## What it means for the cache
- Reading from the card (~3.5 MB/s) is fast enough. Serving cached files to the app will most likely be limited by Wi-Fi/HTTP, not by the card.
- The slot works next to the camera, so the "one board" option (cache on the Freenove instead of a separate SD module on the DevKit) is technically possible. Still waiting for Tom's decision.
- Note: the DevKit V1 has no slot; in the two-board design it needs the SPI micro-SD module, which was not tested here.
