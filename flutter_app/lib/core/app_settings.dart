import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings kept on this phone (not in Firebase): addresses of the boards and the NAS, KVM preferences.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs) {
    _load();
  }

  static Future<AppSettings> load() async => AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  // KVM board (Freenove ESP32-S3 CAM)
  String kvmHost = 'nas-kvm.local';
  int kvmPort = 80;
  int kvmVideoPort = 81;
  String kvmToken = '';

  // KVM preferences
  bool trackpadMode = false; // false = tap where you want to click; true = drag like a laptop trackpad
  double trackpadSpeed = 1.5;
  bool captureHardwareKeyboard = true;

  // NAS (Lenovo M93p)
  String nasIp = '192.168.1.100';
  String nasMac = '';
  String broadcastAddress = '255.255.255.255';
  String shareName = 'family';

  void _load() {
    final p = _prefs;
    kvmHost = p.getString('kvmHost') ?? kvmHost;
    kvmPort = p.getInt('kvmPort') ?? kvmPort;
    kvmVideoPort = p.getInt('kvmVideoPort') ?? kvmVideoPort;
    kvmToken = p.getString('kvmToken') ?? kvmToken;
    trackpadMode = p.getBool('trackpadMode') ?? trackpadMode;
    trackpadSpeed = p.getDouble('trackpadSpeed') ?? trackpadSpeed;
    captureHardwareKeyboard = p.getBool('captureHardwareKeyboard') ?? captureHardwareKeyboard;
    nasIp = p.getString('nasIp') ?? nasIp;
    nasMac = p.getString('nasMac') ?? nasMac;
    broadcastAddress = p.getString('broadcastAddress') ?? broadcastAddress;
    shareName = p.getString('shareName') ?? shareName;
  }

  /// Change one or more settings, then save and notify listeners.
  Future<void> update(void Function(AppSettings s) change) async {
    change(this);
    notifyListeners();
    final p = _prefs;
    await Future.wait([
      p.setString('kvmHost', kvmHost.trim()),
      p.setInt('kvmPort', kvmPort),
      p.setInt('kvmVideoPort', kvmVideoPort),
      p.setString('kvmToken', kvmToken),
      p.setBool('trackpadMode', trackpadMode),
      p.setDouble('trackpadSpeed', trackpadSpeed),
      p.setBool('captureHardwareKeyboard', captureHardwareKeyboard),
      p.setString('nasIp', nasIp.trim()),
      p.setString('nasMac', nasMac.trim()),
      p.setString('broadcastAddress', broadcastAddress.trim()),
      p.setString('shareName', shareName.trim()),
    ]);
  }
}
