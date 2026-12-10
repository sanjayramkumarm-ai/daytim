import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../state/prefs.dart';

/// true = unlocked, false = failed or cancelled, null = this phone has no screen lock set.
Future<bool?> authenticateUser(String reason) async {
  try {
    final la = LocalAuthentication();
    if (!await la.isDeviceSupported()) return null;
    return await la.authenticate(localizedReason: reason, options: const AuthenticationOptions(stickyAuth: true));
  } catch (_) {
    return false;
  }
}

class AppLockGate extends StatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});
  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _locked = false, _busy = false, _started = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Prefs.i.addListener(_prefsChanged);
    if (Prefs.i.loaded) {
      _started = true;
      _locked = Prefs.i.appLock;
      if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Prefs.i.removeListener(_prefsChanged);
    super.dispose();
  }

  void _prefsChanged() {
    if (!mounted) return;
    if (!_started && Prefs.i.loaded) {
      _started = true;
      if (Prefs.i.appLock) {
        setState(() => _locked = true);
        _unlock();
      }
    }
    if (!Prefs.i.appLock && _locked) setState(() => _locked = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pausedAt = DateTime.now();
    if (state == AppLifecycleState.resumed && Prefs.i.appLock && _pausedAt != null) {
      final away = DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
      if (away.inSeconds >= 30 && !_locked) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_busy) return;
    _busy = true;
    final ok = await authenticateUser('Unlock DayTim');
    _busy = false;
    if (!mounted) return;
    if (ok == null) Prefs.i.setAppLock(false); // no screen lock on this phone
    if (ok != false) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      if (_locked)
        Positioned.fill(
          child: Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.lock_outline, size: 64, color: Color(0xFFE8501F)),
                const SizedBox(height: 16),
                const Text('DayTim is locked', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _unlock,
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE8501F)),
                  child: const Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text('Unlock')),
                ),
              ]),
            ),
          ),
        ),
    ]);
  }
}