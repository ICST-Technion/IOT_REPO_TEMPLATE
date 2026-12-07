# בדיקה: Wake-on-LAN ל-NAS (Lenovo M93p)

> **2/12/2026: ה-NAS הוחלף במחשב זהה. ה-MAC החדש: `D8:CB:8A:06:5E:EE`.** הבדיקה למטה נעשתה על המחשב הקודם.

**תוצאה (1/12/2026): עובד.** ה-NAS נדלק מכיבוי מלא (`sudo poweroff`, ‏S5) תוך כמה שניות, אחרי magic packet ששלחנו מהלפטופ.

## הסביבה
- **ה-NAS:** ‏Lenovo ThinkCentre M93p עם Ubuntu. כרטיס הרשת `eno1` (Intel I217-LM), וה-MAC שלו `44:8A:5B:A8:78:CD`. מחובר בכבל רשת.
- **הרשת:** hotspot של טלפון, ונתב Archer שמרחיב אותו. כתובות `10.113.93.x`, ו-broadcast `10.113.93.255`.
- **השולח:** לפטופ Windows שמחובר לאותה רשת ב-Wi-Fi.

## ההגדרות
1. **BIOS** (נכנסים עם F1 בהדלקה):
   - Power → Automatic Power On → **Wake on LAN = Primary**
   - Power → **Enhanced Power Saving Mode = Disabled**
2. **Linux:**
   ```bash
   sudo ethtool -s eno1 wol g
   sudo nmcli connection modify netplan-eno1 802-3-ethernet.wake-on-lan magic
   sudo ethtool eno1 | grep Wake-on   # צריך להופיע: Wake-on: g
   ```
   שם החיבור הוא `netplan-eno1`, ולא `Wired connection 1`. בודקים אותו עם `nmcli connection show`.

## בדיקה בלי לכבות את ה-NAS
מריצים על ה-NAS:
```bash
sudo tcpdump -i eno1 udp port 9
```
החבילה מגיעה כ-`UDP, length 102` (6 בתים של 0xFF, ואחריהם ה-MAC 16 פעמים).

## השולח (PowerShell, בלפטופ)
```powershell
$mac = "D8-CB-8A-06-5E-EE"   # NAS replaced 2/12/2026 (old: 44-8A-5B-A8-78-CD)
$macBytes = $mac -split '-' | ForEach-Object { [byte]('0x' + $_) }
$packet = [byte[]](,0xFF * 6) + ($macBytes * 16)
$udp = New-Object System.Net.Sockets.UdpClient
$udp.EnableBroadcast = $true
$udp.Send($packet, $packet.Length, "10.113.93.255", 9) | Out-Null
$udp.Close()
```
אם הרשת משתנה, צריך לעדכן גם את כתובת ה-broadcast.

## מה נשאר
- לשלוח את החבילה מה-DevKit, עם ספריית `WakeOnLan`.
- לבדוק על הראוטר הסופי, ולא דרך ה-hotspot.
