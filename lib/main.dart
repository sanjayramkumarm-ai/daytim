import 'package:daytim/widgets/hourglass_splash.dart';
import 'package:daytim/widgets/app_lock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'screens/auth_screen.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: Env.supabaseUrl, anonKey: Env.supabaseAnonKey);
  await NotificationService.init();
  runApp(ChangeNotifierProvider(create: (_) => AppState()..init(), child: const DayTimApp()));
}

class DayTimApp extends StatelessWidget {
  const DayTimApp({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.select<AppState, bool>((s) => s.dark);
    return MaterialApp(navigatorKey: navKey, builder: (context, child) => SplashGate(child: AppLockGate(child: child ?? const SizedBox.shrink())), 
      title: 'DayTim',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(false),
      darkTheme: buildTheme(true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, _) {
          final signedIn = Supabase.instance.client.auth.currentSession != null;
          return signedIn ? const Shell() : const AuthScreen();
        },
      ),
    );
  }
}


/// Shows the hourglass once at app start, then fades away to the app.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _done
              ? const SizedBox.shrink()
              : HourglassSplash(key: const ValueKey('splash'), onDone: () {
                  if (mounted) setState(() => _done = true);
                }),
        ),
      ),
    ]);
  }
}