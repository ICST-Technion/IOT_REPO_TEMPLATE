# Unit test – ESP32 DevKit V1 + 2.42" OLED (SSD1309, I2C)

**Result: works.** Tested 27/11/2026.

## Hardware
- ESP32 DevKit V1 with a **CH9102** USB-serial chip (needs the CH9102/CH343 driver on Windows if no COM port appears).
- 2.42" 128×64 monochrome OLED, module "2.42OLED-IIC VER:1.1", **4 pins: GND, VDD, SCL, SDA** (I2C version; the 7-pin version is SPI).
  Address jumpers on the back: 0x78 / 0x7A (8-bit) = 0x3C / 0x3D (7-bit). **The I2C scan found it at 0x3C.**

## Wiring
| OLED | DevKit |
|---|---|
| VDD | 3V3 (not VIN/5V) |
| GND | GND |
| SDA | D21 |
| SCL | D22 |

On the DevKit the top pin row, counted from the USB side, is: 3V3, GND, D15, D2, D4, RX2, TX2, D5, D18, D19, **D21** (11th), RX0, TX0, **D22** (14th), D23.

## How to run
Board **ESP32 Dev Module**, library **U8g2**. Upload `DevKit_oled.ino`, open the Serial Monitor at 115200, press EN (R).
The Serial Monitor shows `I2C device found at 0x..`, and the display shows a title, two lines and a progress bar.

## Lessons
- The first try showed nothing and **no I2C address**: a jumper was not pushed all the way into the breadboard. No address in the scan = a wiring problem, not a code problem.
- SDA and SCL were swapped once; that damages nothing, the display just doesn't answer. Swapping VDD and GND can damage it.
- The constructor that works with this module is **`U8G2_SSD1309_128X64_NONAME0_F_HW_I2C`** (confirmed; `NONAME2` was not needed).
