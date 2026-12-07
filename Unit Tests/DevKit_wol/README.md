# Unit test – Wake-on-LAN from the ESP32 DevKit V1

Step 1 of the power-on path: the DevKit sends the magic packet when you press a button.
Step 2 (later): the phone sends a command, and the DevKit sends the packet.

The NAS side (BIOS, `ethtool`, NetworkManager) is already set up and was tested from a laptop: see `../NAS_wol/README.md`.

## Hardware
Only the DevKit and a USB cable. Nothing is wired to it. The trigger is the **BOOT** button that is on the board (GPIO0).

## How to run
1. Copy `ESP32/SECRETS.example.h` into this folder as `SECRETS.h`, and fill in `WIFI_SSID` and `WIFI_PASSWORD`. Use the **same network as the NAS** (now: the hotspot), on 2.4GHz.
2. Arduino IDE settings: Board **ESP32 Dev Module**, and the DevKit's COM port. No extra libraries: the packet is built by hand with `WiFiUDP`.
3. Upload, then open the Serial Monitor at **115200**. Expected output:
   `Connected. IP 10.113.93.x, mask 255.255.255.0, broadcast 10.113.93.255 ...`
4. Press **BOOT**, or type `w` and press Enter. Expected output:
   `Magic packet -> D8:CB:8A:06:5E:EE via 10.113.93.255:9  (3/3 sent)`. The blue LED blinks.

## Test A – without shutting down the NAS
On the NAS:
```bash
sudo tcpdump -i eno1 udp port 9
```
Press BOOT. Expected: 3 lines of `<DevKit IP>.xxxxx > 10.113.93.255.9: UDP, length 102`.

## Test B – the real test
`sudo poweroff` on the NAS, and wait until it is fully off (the network port LED stays on). Press BOOT. The NAS should power on within a few seconds.

## Result
**Works (1/12/2026).** Pressing BOOT on the DevKit powers the NAS on from full shutdown (`sudo poweroff`). Network: the hotspot, extended by the Archer router.
