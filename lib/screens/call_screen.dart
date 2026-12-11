import 'dart:io';
import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../services/voice_service.dart';
import '../state/prefs.dart';

class CallScreen extends StatefulWidget {
  final int id;
  final String title, body, mode, speech;
  final String? file;
  const CallScreen({super.key, required this.id, required this.title, required this.body, required this.speech, this.mode = 'tts', this.file});
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  bool _answered = false, _closing = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _answer() async {
    if (_answered) return;
    setState(() => _answered = true);
    await NotificationService.dismiss(widget.id); // stops the ringing
    try {
      final f = widget.file;
      if (widget.mode == 'rec' && f != null && File(f).existsSync()) {
        await VoiceService.playFile(f);
      } else {
        await VoiceService.speak(widget.speech);
      }
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 700));
    _end();
  }

  Future<void> _end({bool snooze = false}) async {
    if (_closing) return;
    _closing = true;
    await VoiceService.stop();
    await NotificationService.dismiss(widget.id);
    if (snooze) {
      await NotificationService.snooze(widget.title, widget.body, voice: widget.mode, file: widget.file, speech: widget.speech);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _btn(IconData icon, String label, Color color, VoidCallback onTap) => Column(children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 34),
          ),
        ),
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ]);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF14110F),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(children: [
              const Spacer(),
              Text(_answered ? 'On call with DayTim' : 'DayTim reminder', style: const TextStyle(color: Colors.white54, fontSize: 16)),
              const SizedBox(height: 28),
              ScaleTransition(
                scale: Tween(begin: 0.92, end: 1.08).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(color: _answered ? Colors.green : const Color(0xFFE8501F), shape: BoxShape.circle),
                  child: Icon(_answered ? Icons.record_voice_over : Icons.call, color: Colors.white, size: 60),
                ),
              ),
              const SizedBox(height: 32),
              Text(widget.title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(_answered ? 'Speaking...' : widget.body, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 18)),
              const Spacer(),
              if (_answered)
                _btn(Icons.call_end, 'Hang up', Colors.redAccent, () => _end())
              else
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _btn(Icons.call_end, 'Decline', Colors.redAccent, () => _end()),
                  _btn(Icons.snooze, 'Snooze ${Prefs.i.snoozeMinutes} min', Colors.blueGrey, () => _end(snooze: true)),
                  _btn(Icons.call, 'Answer', Colors.green, _answer),
                ]),
              const SizedBox(height: 24),
            ]),
          ),
        ),
      ),
    );
  }
}