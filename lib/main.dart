import 'package:daytim/widgets/motion5.dart';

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
  await MotionPrefs.i.load();
  MotionPrefs.i.startWatching();
  runApp(ChangeNotifierProvider(create: (_) => AppState()..init(), child: const DayTimApp()));
}

class DayTimApp extends StatelessWidget {
  const DayTimApp({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.select<AppState, bool>((s) => s.dark);
    return MaterialApp(navigatorKey: navKey, builder: (context, child) => AppLockGate(child: child ?? const SizedBox.shrink()), 
      title: 'DayTim',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(false),
      darkTheme: buildTheme(true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      themeAnimationDuration: MotionPrefs.i.scale(400),
      themeAnimationCurve: Curves.easeInOut,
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
