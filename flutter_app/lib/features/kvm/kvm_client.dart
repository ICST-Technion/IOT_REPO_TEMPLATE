import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/app_settings.dart';
import '../../core/firebase_service.dart' show NasStatus;
import 'hid.dart';

enum KvmConnection { idle, connecting, connected, failed }

/// State of a modifier key on the app's keyboard: off, for the next key only, or held down until unlocked.
enum ModState { off, once, locked }

/// Mouse buttons (same bits as the firmware).
abstract final class MouseButton {
  static const left = 1, right = 2, middle = 4, back = 8, forward = 16;
}

/// /status of the KVM board.
class KvmStatus {
  KvmStatus(this.json);
  final Map<String, dynamic> json;

  String get res => (json['res'] ?? 'hd') as String;
  int get quality => (json['q'] ?? 50) as int;
  bool get mirror => (json['mirror'] ?? 0) == 1;
  bool get flip => (json['flip'] ?? 0) == 1;
  bool get calibrated => json['calibrated'] == true;
  bool get calibrationStale => json['cal_stale'] == true;
  List<int> get corners => [for (final v in (json['cal'] as List? ?? const [])) (v as num).toInt()];
  double get boardFps => (json['fps'] as num?)?.toDouble() ?? 0;
  int get kbPerFrame => (json['kb_per_frame'] as num?)?.toInt() ?? 0;
  int get rssi => (json['rssi'] as num?)?.toInt() ?? 0;
  int get api => (json['api'] as num?)?.toInt() ?? 1;
  bool get tokenRequired => json['token'] == true;

  /// Width / height of the camera image.
  double get aspect => resolutions[res]?.aspect ?? 16 / 9;

  static const resolutions = {
    'qvga': (label: '320×240', aspect: 4 / 3),
    'vga': (label: '640×480', aspect: 4 / 3),
    'svga': (label: '800×600', aspect: 4 / 3),
    'xga': (label: '1024×768', aspect: 4 / 3),
    'hd': (label: '1280×720', aspect: 16 / 9),
    'sxga': (label: '1280×1024', aspect: 5 / 4),
    'uxga': (label: '1600×1200', aspect: 4 / 3),
  };
}

/// Talks to the KVM board: video frames (HTTP, port 81), input (one WebSocket, in order), settings (HTTP).
///
/// Input protocol (see ESP32/kvm_s3/kvm_s3.ino, "Input over WebSocket"): one command per line –
/// `m X Y` move (image coords), `M X Y` move (screen coords), `R DX DY` relative move (trackpad),
/// `T a|r` which mouse gets buttons/wheel (absolute / relative), `b MASK` hold buttons, `c MASK N` click,
/// `w V H` wheel, `d U` / `u U` key down / up (HID usage), `r` release all, `t TEXT` type, `p` ping.
class KvmClient extends ChangeNotifier {
  KvmClient(this.settings) {
    settings.addListener(_onSettingsChanged);
  }

  final AppSettings settings;

  KvmConnection connection = KvmConnection.idle;
  String? lastError;
  int? pingMs;
  KvmStatus? status;
  bool boardReachable = false;

  /// Latest camera frame (JPEG bytes).
  final frame = ValueNotifier<Uint8List?>(null);
  bool videoOk = false;
  bool videoPaused = false;
  double videoFps = 0;

  /// Short messages for the user ("outside the screen", errors).
  final _events = StreamController<String>.broadcast();
  Stream<String> get events => _events.stream;

  /// Tests replace the WebSocket with this.
  @visibleForTesting
  void Function(String message)? debugSink;

  // ---------- Lifecycle ----------
  int _users = 0;
  bool get active => _users > 0;
  WebSocketChannel? _ws;
  StreamSubscription<dynamic>? _wsSub;
  Timer? _pingTimer, _statusTimer, _reconnectTimer;
  int _videoGen = 0;
  http.Client? _http;
  DateTime? _pingSentAt;

  /// Call from the KVM screen's initState / dispose.
  void start() {
    if (_users++ == 0) _open();
  }

  void stop() {
    if (_users > 0 && --_users == 0) _close();
  }

  /// After the address changed in the settings.
  void reconnect() {
    if (!active) return;
    _close();
    _open();
  }

  String get host {
    var h = settings.kvmHost.trim().replaceFirst(RegExp(r'^[a-z]+://'), '');
    final slash = h.indexOf('/');
    if (slash >= 0) h = h.substring(0, slash);
    return h;
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri(scheme: 'http', host: host, port: settings.kvmPort, path: path, queryParameters: query);
  Uri get _frameUri => Uri(scheme: 'http', host: host, port: settings.kvmVideoPort, path: '/frame');
  Uri get _wsUri => Uri(
    scheme: 'ws',
    host: host,
    port: settings.kvmPort,
    path: '/ws',
    queryParameters: settings.kvmToken.isEmpty ? null : {'k': settings.kvmToken},
  );

  void _open() {
    _http = http.Client();
    _connectWs();
    _pingTimer = Timer.periodic(const Duration(seconds: 2), (_) => _ping());
    _statusTimer = Timer.periodic(const Duration(seconds: 2), (_) => refreshStatus());
    refreshStatus();
    _startVideo();
  }

  void _close() {
    if (connection == KvmConnection.connected) _sendNow('r'); // never leave keys held
    _pingTimer?.cancel();
    _statusTimer?.cancel();
    _reconnectTimer?.cancel();
    _moveTimer?.cancel();
    _pendingMove = null;
    _queue.clear();
    _videoGen++;
    _wsSub?.cancel();
    _ws?.sink.close();
    _ws = null;
    _http?.close();
    _http = null;
    connection = KvmConnection.idle;
    videoOk = false;
    _resetModifiers(send: false);
    heldButtons = 0;
  }

  Future<void> _connectWs() async {
    connection = KvmConnection.connecting;
    notifyListeners();
    final ch = WebSocketChannel.connect(_wsUri);
    _ws = ch;
    try {
      await ch.ready.timeout(const Duration(seconds: 5));
    } catch (e) {
      if (_ws != ch) return;
      _wsFailed('Could not open the input connection to $host ($e)');
      return;
    }
    if (_ws != ch) return;
    connection = KvmConnection.connected;
    lastError = null;
    _syncMouseTarget(force: true); // tell the board which mouse to use (trackpad = relative)
    notifyListeners();
    _wsSub = ch.stream.listen(
      (msg) => _onMessage(msg.toString()),
      onDone: () {
        if (_ws == ch) _wsFailed('Input connection closed');
      },
      onError: (Object e) {
        if (_ws == ch) _wsFailed('Input connection error: $e');
      },
    );
    _ping();
  }

  void _wsFailed(String why) {
    _ws = null;
    _wsSub?.cancel();
    connection = KvmConnection.failed;
    lastError = why;
    pingMs = null;
    notifyListeners();
    _reconnectTimer?.cancel();
    if (active) _reconnectTimer = Timer(const Duration(seconds: 2), _connectWs);
  }

  void _onMessage(String msg) {
    if (msg == 'pong') {
      final t = _pingSentAt;
      if (t != null) pingMs = DateTime.now().difference(t).inMilliseconds;
      notifyListeners();
    } else if (msg == 'outside') {
      _events.add('That point is outside the screen (re-calibrate if this is wrong)');
    } else if (msg.startsWith('err')) {
      _events.add('Board: $msg');
    }
  }

  void _ping() {
    if (connection != KvmConnection.connected) return;
    _pingSentAt = DateTime.now();
    _send('p');
  }

  // ---------- Status / settings over HTTP ----------
  Future<void> refreshStatus() async {
    final c = _http;
    if (c == null) return;
    try {
      final r = await c.get(_uri('/status')).timeout(const Duration(seconds: 2));
      final s = KvmStatus(jsonDecode(r.body) as Map<String, dynamic>);
      final firstTime = status == null;
      status = s;
      boardReachable = true;
      if (firstTime && s.api < 3) {
        _events.add('The board runs old firmware: flash ESP32/kvm_s3 again for full keyboard, mouse and trackpad');
      }
    } catch (_) {
      boardReachable = false;
    }
    notifyListeners();
  }

  Future<bool> _get(String path, Map<String, String> query) async {
    final c = _http ?? http.Client();
    try {
      final r = await c.get(_uri(path, query)).timeout(const Duration(seconds: 4));
      if (r.statusCode != 200) {
        _events.add('Board: ${r.body}');
        return false;
      }
      await refreshStatus();
      return true;
    } catch (e) {
      _events.add('Could not reach the board: $e');
      return false;
    }
  }

  // ---------- NAS power through the controller (local network / Tailscale) ----------
  /// The NAS state as the controller sees it (null = controller not reachable).
  Future<NasStatus?> controllerNasStatus() async {
    try {
      final r = await http.get(_uri('/nas/status')).timeout(const Duration(seconds: 3));
      return NasStatus.fromJson(jsonDecode(r.body));
    } catch (_) {
      return null;
    }
  }

  /// Ask the controller to send Wake-on-LAN: "sent", "already_on", "error" or "unreachable".
  Future<String> wakeViaController() async {
    try {
      final r = await http.post(_uri('/nas/wake')).timeout(const Duration(seconds: 5));
      return ((jsonDecode(r.body) as Map)['result'] ?? 'error').toString();
    } catch (_) {
      return 'unreachable';
    }
  }

  Future<bool> setVideo({String? res, int? quality, bool? mirror, bool? flip}) {
    final s = status;
    return _get('/video', {
      'res': res ?? s?.res ?? 'hd',
      'q': '${quality ?? s?.quality ?? 50}',
      'mirror': (mirror ?? s?.mirror ?? false) ? '1' : '0',
      'flip': (flip ?? s?.flip ?? false) ? '1' : '0',
    });
  }

  /// Corners TL, TR, BR, BL in image coordinates 0..32767.
  Future<bool> calibrate(List<(int, int)> corners) => _get('/calibrate', {
    'c': [for (final (x, y) in corners) '$x,$y'].join(','),
  });

  Future<bool> clearCalibration() => _get('/calibrate', {'clear': '1'});

  // ---------- Video ----------
  void setVideoPaused(bool paused) {
    videoPaused = paused;
    if (paused) {
      _videoGen++;
      videoOk = false;
    } else if (active) {
      _startVideo();
    }
    notifyListeners();
  }

  void _startVideo() {
    if (videoPaused) return;
    final gen = ++_videoGen;
    _videoLoop(gen);
  }

  Future<void> _videoLoop(int gen) async {
    var frames = 0;
    var windowStart = DateTime.now();
    while (gen == _videoGen) {
      final c = _http;
      if (c == null) return;
      try {
        final r = await c.get(_frameUri).timeout(const Duration(seconds: 5));
        if (gen != _videoGen) return;
        if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
        frame.value = r.bodyBytes;
        frames++;
        final elapsed = DateTime.now().difference(windowStart).inMilliseconds;
        if (elapsed >= 2000) {
          videoFps = frames * 1000 / elapsed;
          frames = 0;
          windowStart = DateTime.now();
          notifyListeners();
        }
        if (!videoOk) {
          videoOk = true;
          notifyListeners();
        }
      } catch (_) {
        if (gen != _videoGen) return;
        if (videoOk) {
          videoOk = false;
          notifyListeners();
        }
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  // ---------- Sending input ----------
  final _queue = <String>[];
  bool _flushScheduled = false;
  String? _pendingMove;
  Timer? _moveTimer;
  DateTime _lastMoveSent = DateTime.fromMillisecondsSinceEpoch(0);
  static const _moveInterval = Duration(milliseconds: 25);

  void _send(String line) {
    _flushMove();
    _queue.add(line);
    if (!_flushScheduled) {
      _flushScheduled = true;
      scheduleMicrotask(_flush);
    }
  }

  void _flush() {
    _flushScheduled = false;
    if (_queue.isEmpty) return;
    final msg = _queue.join('\n');
    _queue.clear();
    _sendNow(msg);
  }

  void _sendNow(String msg) {
    final sink = debugSink;
    if (sink != null) {
      sink(msg);
    } else if (connection == KvmConnection.connected) {
      _ws?.sink.add(msg);
    }
  }

  /// Pointer moves are coalesced: at most one every 25 ms – the latest absolute position, or the sum of the
  /// relative moves (sub-pixel remainders are kept for the next one).
  void _queueMove(String? move, {bool immediate = false}) {
    if (move != null) _pendingMove = move;
    final since = DateTime.now().difference(_lastMoveSent);
    if (immediate || since >= _moveInterval) {
      _flushMove();
    } else {
      _moveTimer ??= Timer(_moveInterval - since, _flushMove);
    }
  }

  void _flushMove() {
    _moveTimer?.cancel();
    _moveTimer = null;
    final m = _pendingMove;
    final rx = _relX.truncate(), ry = _relY.truncate();
    if (m == null && rx == 0 && ry == 0) return;
    if (m != null) _queue.add(m);
    if (rx != 0 || ry != 0) {
      _queue.add('R $rx $ry');
      _relX -= rx;
      _relY -= ry;
    }
    _pendingMove = null;
    _lastMoveSent = DateTime.now();
    if (!_flushScheduled) {
      _flushScheduled = true;
      scheduleMicrotask(_flush);
    }
  }

  static int _clamp(int v) => v.clamp(0, 32767);

  /// Move to a point of the camera image (0..32767); the board maps it through the calibration.
  void moveImage(int x, int y, {bool immediate = false}) =>
      _queueMove('m ${_clamp(x)} ${_clamp(y)}', immediate: immediate);

  /// Move to a point of the computer's screen (0..32767), ignoring the calibration.
  void moveScreen(int x, int y, {bool immediate = false}) =>
      _queueMove('M ${_clamp(x)} ${_clamp(y)}', immediate: immediate);

  double _relX = 0, _relY = 0;

  /// Move the pointer like a normal mouse (trackpad mode), by [dx], [dy] mouse counts.
  void moveRelative(double dx, double dy) {
    _relX += dx;
    _relY += dy;
    _queueMove(null);
  }

  // Which of the board's two mice gets buttons and wheel: the absolute one (tap on the picture) or the
  // relative one (trackpad). Follows settings.trackpadMode.
  bool _relTarget = false;

  void _onSettingsChanged() => _syncMouseTarget();

  void _syncMouseTarget({bool force = false}) {
    final want = settings.trackpadMode;
    if (!force && want == _relTarget) return;
    _relTarget = want;
    if (heldButtons != 0) heldButtons = 0; // the board releases the buttons when switching
    if (connection == KvmConnection.connected || debugSink != null) _send('T ${want ? 'r' : 'a'}');
  }

  int heldButtons = 0;

  void setButtons(int mask) {
    heldButtons = mask;
    _send('b $mask');
    notifyListeners();
  }

  void click(int button, {int count = 1}) {
    final mods = _takeOneShotMods();
    for (final m in mods) {
      _send('d $m');
    }
    _send('c $button $count');
    for (final m in mods.reversed) {
      _send('u $m');
    }
    if (mods.isNotEmpty) notifyListeners();
  }

  /// Wheel notches: [vertical] > 0 scrolls up, [horizontal] > 0 scrolls right.
  void wheel(int vertical, [int horizontal = 0]) {
    if (vertical == 0 && horizontal == 0) return;
    _send('w $vertical $horizontal');
  }

  /// Raw key down/up (physical keyboard pass-through). No sticky modifiers.
  void rawKeyDown(int usage) => _send('d $usage');
  void rawKeyUp(int usage) => _send('u $usage');

  /// Release every key and button on the computer (panic button).
  void releaseAll() {
    _send('r');
    heldButtons = 0;
    _resetModifiers(send: false);
    notifyListeners();
  }

  // ---------- Keyboard with sticky modifiers ----------
  static const modifierKeys = [Hid.lCtrl, Hid.lShift, Hid.lAlt, Hid.lGui, Hid.rAlt];
  final Map<int, ModState> mods = {for (final m in modifierKeys) m: ModState.off};
  final Map<int, List<int>> _onceForKey = {};

  bool get anyModifierActive => mods.values.any((s) => s != ModState.off);

  /// Tap on a modifier: off -> next key only -> off. A locked modifier is released.
  void tapModifier(int usage) {
    final s = mods[usage]!;
    if (s == ModState.locked) {
      _send('u $usage');
      mods[usage] = ModState.off;
    } else {
      mods[usage] = s == ModState.off ? ModState.once : ModState.off;
    }
    notifyListeners();
  }

  /// Long press on a modifier: hold it down on the computer until tapped again (e.g. Shift+click).
  void lockModifier(int usage) {
    if (mods[usage] == ModState.locked) {
      tapModifier(usage);
      return;
    }
    mods[usage] = ModState.locked;
    _send('d $usage');
    notifyListeners();
  }

  void _resetModifiers({required bool send}) {
    for (final m in modifierKeys) {
      if (send && mods[m] == ModState.locked) _send('u $m');
      mods[m] = ModState.off;
    }
    _onceForKey.clear();
  }

  List<int> _takeOneShotMods() {
    final once = [
      for (final m in modifierKeys)
        if (mods[m] == ModState.once) m,
    ];
    for (final m in once) {
      mods[m] = ModState.off;
    }
    return once;
  }

  /// Key goes down (with any one-shot modifiers). Stays down until [releaseKey] – the computer
  /// auto-repeats it, like holding a real key.
  void pressKey(int usage) {
    if (Hid.isModifier(usage)) {
      _send('d $usage');
      return;
    }
    final once = _takeOneShotMods();
    _onceForKey[usage] = once;
    for (final m in once) {
      _send('d $m');
    }
    _send('d $usage');
    if (once.isNotEmpty) notifyListeners();
  }

  void releaseKey(int usage) {
    _send('u $usage');
    final once = _onceForKey.remove(usage) ?? const [];
    for (final m in once.reversed) {
      _send('u $m');
    }
  }

  void tapKey(int usage) {
    pressKey(usage);
    releaseKey(usage);
  }

  /// Press keys together (in order) and release them (in reverse), e.g. Ctrl+Alt+Del.
  void combo(List<int> usages) {
    final once = _takeOneShotMods();
    final all = [...once, ...usages.where((u) => !once.contains(u))];
    for (final u in all) {
      _send('d $u');
    }
    for (final u in all.reversed) {
      _send('u $u');
    }
    if (once.isNotEmpty) notifyListeners();
  }

  /// One character as a key press (US layout), with Shift if needed. False if it can't be typed.
  bool tapChar(String ch) {
    final k = Hid.fromChar(ch);
    if (k == null) return false;
    final (usage, shift) = k;
    if (shift) _send('d ${Hid.lShift}');
    tapKey(usage);
    if (shift) _send('u ${Hid.lShift}');
    return true;
  }

  /// Types text on the computer (US layout). Returns how many characters could not be typed
  /// (e.g. Hebrew letters). With a modifier active, each character is a key press (Ctrl+C...).
  int typeText(String text) {
    var skipped = 0;
    if (anyModifierActive) {
      for (final ch in text.split('')) {
        if (!tapChar(ch)) skipped++;
      }
      return skipped;
    }
    final run = StringBuffer();
    void flushRun() {
      if (run.isEmpty) return;
      _send('t $run');
      run.clear();
    }

    for (final ch in text.split('')) {
      final c = ch.codeUnitAt(0);
      if (c >= 0x20 && c < 0x7F) {
        run.write(ch);
        if (run.length >= 200) flushRun();
      } else if (ch == '\n' || ch == '\t') {
        flushRun();
        tapKey(ch == '\n' ? Hid.enter : Hid.tab);
      } else if (ch != '\r') {
        skipped++;
      }
    }
    flushRun();
    return skipped;
  }

  /// Linux Magic SysRq: Alt + SysRq + letter.
  void sysRq(String letter) => combo([Hid.lAlt, Hid.sysRq, Hid.letter(letter)]);

  /// The safe way to reboot a frozen Linux: R E I S U B with pauses.
  Future<void> sysRqReboot() async {
    for (final l in 'reisub'.split('')) {
      sysRq(l);
      await Future<void>.delayed(Duration(milliseconds: l == 'e' || l == 'i' ? 3000 : 1500));
    }
  }

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    _close();
    _events.close();
    frame.dispose();
    super.dispose();
  }
}
