// Unit test – ESP32 DevKit V1 (CH9102 USB-serial) + 2.42" 128x64 OLED with an SSD1309 controller (I2C).
// Tools: board "ESP32 Dev Module". Library: U8g2 (by oliver), from the Library Manager.
// Wiring: OLED VDD -> 3V3, GND -> GND, SDA -> D21, SCL -> D22.
// Prints the I2C address it finds, then draws a title, two text lines and a progress bar.

#include <Wire.h>
#include <U8g2lib.h>

#define OLED_SDA 21
#define OLED_SCL 22

// 2.42" 128x64 OLED with an SSD1309 controller, hardware I2C
U8G2_SSD1309_128X64_NONAME0_F_HW_I2C u8g2(U8G2_R0, U8X8_PIN_NONE, OLED_SCL, OLED_SDA);

void setup() {
  Serial.begin(115200);
  delay(1500);

  // I2C scan: which address does the display answer on?
  Wire.begin(OLED_SDA, OLED_SCL);
  for (uint8_t addr = 1; addr < 127; addr++) {
    Wire.beginTransmission(addr);
    if (Wire.endTransmission() == 0) Serial.printf("I2C device found at 0x%02X\n", addr);
  }

  u8g2.begin();
  u8g2.clearBuffer();
  u8g2.setFont(u8g2_font_ncenB10_tr);
  u8g2.drawStr(0, 14, "Home NAS + KVM");
  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(0, 32, "State: OFF");
  u8g2.drawStr(0, 46, "IP: 192.168.0.100");
  u8g2.drawFrame(0, 52, 128, 12);
  u8g2.drawBox(2, 54, 60, 8);       // a progress bar
  u8g2.sendBuffer();
  Serial.println("Text sent to the display");
}

void loop() {}
