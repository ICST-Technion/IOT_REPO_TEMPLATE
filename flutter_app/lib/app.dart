import 'package:material_ui/material_ui.dart';

import 'core/app_settings.dart';
import 'core/firebase_service.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/kvm/kvm_client.dart';
import 'features/kvm/kvm_screen.dart';
import 'features/nas/nas_screen.dart';
import 'features/power/power_screen.dart';
import 'features/settings/settings_screen.dart';

/// One app for the whole project. Each part (KVM, power, NAS, and later more) is a tab.
class HomeNasApp extends StatelessWidget {
  const HomeNasApp({super.key, required this.settings, required this.firebase, required this.kvm});
  final AppSettings settings;
  final FirebaseService firebase;
  final KvmClient kvm;

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2F6FDE), brightness: b),
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'Home NAS',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: ListenableBuilder(
        listenable: firebase,
        builder: (context, _) {
          if (firebase.configured) {
            if (firebase.user == null) return LoginScreen(firebase: firebase);
            if (!firebase.isApproved) return PendingScreen(firebase: firebase);
          }
          return AppShell(settings: settings, firebase: firebase, kvm: kvm);
        },
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.settings, required this.firebase, required this.kvm});
  final AppSettings settings;
  final FirebaseService firebase;
  final KvmClient kvm;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  final _kvmFullscreen = ValueNotifier(false);

  @override
  void dispose() {
    _kvmFullscreen.dispose();
    super.dispose();
  }

  void _openSettings() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => SettingsScreen(settings: widget.settings, firebase: widget.firebase, kvm: widget.kvm),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final page = switch (_tab) {
      0 => HomeScreen(firebase: widget.firebase, onOpen: (t) => setState(() => _tab = t), onSettings: _openSettings),
      1 => KvmScreen(client: widget.kvm, settings: widget.settings, fullscreen: _kvmFullscreen),
      2 => PowerScreen(firebase: widget.firebase, settings: widget.settings, kvm: widget.kvm),
      _ => NasScreen(firebase: widget.firebase, settings: widget.settings),
    };
    return ValueListenableBuilder<bool>(
      valueListenable: _kvmFullscreen,
      builder: (context, full, _) => Scaffold(
        body: page,
        bottomNavigationBar: full && _tab == 1
            ? null
            : NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (t) => setState(() => _tab = t),
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
                  NavigationDestination(
                    icon: Icon(Icons.desktop_windows_outlined),
                    selectedIcon: Icon(Icons.desktop_windows),
                    label: 'KVM',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.power_settings_new_outlined),
                    selectedIcon: Icon(Icons.power_settings_new),
                    label: 'Power',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.folder_shared_outlined),
                    selectedIcon: Icon(Icons.folder_shared),
                    label: 'NAS',
                  ),
                ],
              ),
      ),
    );
  }
}
