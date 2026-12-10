import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _signUp = false, _busy = false;
  String? _msg;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    final auth = Supabase.instance.client.auth;
    try {
      if (_signUp) {
        final r = await auth.signUp(email: _email.text.trim(), password: _pass.text);
        if (r.session == null) _msg = 'Account created. Check your email to confirm, then sign in.';
      } else {
        await auth.signInWithPassword(email: _email.text.trim(), password: _pass.text);
      }
    } on AuthException catch (e) {
      _msg = e.message;
    } catch (e) {
      _msg = e.toString();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(color: DT.accent, borderRadius: BorderRadius.circular(18)),
                alignment: Alignment.center,
                child: const Text('D', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 20),
              Text('DayTim', style: serif(context, size: 38)),
              const SizedBox(height: 6),
              Text('Events, tasks, habits and the moments that matter - all in one place.', style: TextStyle(color: p.muted, fontSize: 15)),
              const SizedBox(height: 28),
              TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
              const SizedBox(height: 12),
              TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(backgroundColor: DT.accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: const StadiumBorder()),
                  child: _busy
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(_signUp ? 'Create account' : 'Sign in', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
              if (_msg != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg!, style: const TextStyle(color: DT.amber))),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() => _signUp = !_signUp),
                child: Text(_signUp ? 'Already have an account? Sign in' : 'New here? Create an account'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
