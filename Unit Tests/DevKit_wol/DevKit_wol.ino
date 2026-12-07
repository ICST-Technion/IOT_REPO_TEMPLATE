// Unit test: ESP32 DevKit V1 sends a Wake-on-LAN magic packet to the NAS (Lenovo M93p).
//
// Trigger (step 1, local only):
//   - press the BOOT button on the DevKit, or
//   - type  w  in the Serial Monitor (115200 baud) and press Enter.
// The blue LED (GPIO2) is on while Wi-Fi is connected and blinks when a packet is sent.
//
// Wi-Fi credentials: copy ESP32/SECRETS.example.h to this folder as SECRETS.h and fill in
// WIFI_SSID / WIFI_PASSWORD (SECRETS.h is in .gitignore). The DevKit must be on the same
// network as the NAS, and the network must be 2.4GHz.

#include <WiFi.h>
#include <WiFiUdp.h>
#include "SECRETS.h"

// MAC of the NAS network card (eno1 on the M93p). Same value as NAS_MAC in ESP32/parameters.h.
const uint8_t NAS_MAC[6] = {0xD8, 0xCB, 0x8A, 0x06, 0x5E, 0xEE};

const int      BUTTON_PIN   = 0;    // BOOT button: LOW when pressed (pull-up on the board)
const int      LED_PIN      = 2;    // blue on-board LED
const uint16_t WOL_PORT     = 9;    // "discard" port, the usual WoL port
const int      WOL_REPEATS  = 3;    // UDP can be lost, so the packet is sent a few times

WiFiUDP udp;

// Broadcast address of the current network, e.g. 10.113.93.255 for 10.113.93.x/24.
IPAddress broadcastAddress() {
  IPAddress ip = WiFi.localIP();
  IPAddress mask = WiFi.subnetMask();
  return IPAddress(ip[0] | (uint8_t)~mask[0], ip[1] | (uint8_t)~mask[1],
                   ip[2] | (uint8_t)~mask[2], ip[3] | (uint8_t)~mask[3]);
}

// Magic packet: 6 x 0xFF, then the target MAC 16 times = 102 bytes.
bool sendMagicPacket() {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("Not connected to Wi-Fi, packet not sent.");
    return false;
  }

  uint8_t packet[102];
  memset(packet, 0xFF, 6);
  for (int i = 0; i < 16; i++) memcpy(packet + 6 + i * 6, NAS_MAC, 6);

  IPAddress bc = broadcastAddress();
  int sent = 0;
  for (int r = 0; r < WOL_REPEATS; r++) {
    if (udp.beginPacket(bc, WOL_PORT) &&
        udp.write(packet, sizeof(packet)) == sizeof(packet) &&
        udp.endPacket()) {
      sent++;
    }
    delay(100);
  }

  Serial.printf("Magic packet -> %02X:%02X:%02X:%02X:%02X:%02X via %s:%u  (%d/%d sent)\n",
                NAS_MAC[0], NAS_MAC[1], NAS_MAC[2], NAS_MAC[3], NAS_MAC[4], NAS_MAC[5],
                bc.toString().c_str(), WOL_PORT, sent, WOL_REPEATS);

  for (int i = 0; i < 3; i++) {          // blink = "sent"
    digitalWrite(LED_PIN, LOW);  delay(100);
    digitalWrite(LED_PIN, HIGH); delay(100);
  }
  return sent > 0;
}

void connectWiFi() {
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.printf("Connecting to Wi-Fi \"%s\"", WIFI_SSID);
  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < 20000) {
    delay(500);
    Serial.print(".");
  }
  Serial.println();
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("Wi-Fi failed (2.4GHz network? correct password in SECRETS.h?). Restarting in 5 s.");
    delay(5000);
    ESP.restart();
  }
  Serial.printf("Connected. IP %s, mask %s, broadcast %s, RSSI %d dBm\n",
                WiFi.localIP().toString().c_str(), WiFi.subnetMask().toString().c_str(),
                broadcastAddress().toString().c_str(), WiFi.RSSI());
  digitalWrite(LED_PIN, HIGH);
}

void setup() {
  Serial.begin(115200);
  delay(200);
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);

  Serial.println("\n=== DevKit WoL test ===");
  connectWiFi();
  Serial.println("Press BOOT or type 'w' + Enter to wake the NAS.");
}

void loop() {
  // Wi-Fi dropped: reconnect (the real controller must survive router restarts too).
  if (WiFi.status() != WL_CONNECTED) {
    digitalWrite(LED_PIN, LOW);
    Serial.println("Wi-Fi lost, reconnecting...");
    connectWiFi();
  }

  // BOOT button, falling edge, with a 1 s lockout so one press sends once.
  static bool lastPressed = false;
  static unsigned long lastSend = 0;
  bool pressed = digitalRead(BUTTON_PIN) == LOW;
  if (pressed && !lastPressed && millis() - lastSend > 1000) {
    Serial.println("BOOT pressed.");
    sendMagicPacket();
    lastSend = millis();
  }
  lastPressed = pressed;

  // Serial command
  while (Serial.available()) {
    char c = Serial.read();
    if (c == 'w' || c == 'W') sendMagicPacket();
  }

  delay(20);
}
