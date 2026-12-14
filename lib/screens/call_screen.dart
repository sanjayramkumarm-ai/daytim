import 'package:flutter/services.dart';
import 'package:daytim/widgets/motion4.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../services/voice_service.dart';

class CallScreen extends StatefulWidget {
  final int id;
  final String title, body, mode, speech;
  final String? file, taskId, habitId;
  final int? due;
  const CallScreen({
    super.key,
    required this.id,
    required this.title,
    required this.body,
    required this.speech,
    this.mode = 'tts',
    this.file,
    this.taskId,
    this.habitId,
    this.due,
  });
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  bool _answered = false, _closing = false, _done = false;

  @override
  void initState() {
    super.initState();
    VoiceService.warmUp();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _answer() async {
    if (_answered) return;
    setState(() => _answered = true);
    NotificationService.dismiss(widget.id); // stops the ringtone, not awaited so speaking starts at once
    var ok = false;
    try {
      final f = widget.file;
      if (widget.mode == 'rec' && f != null && File(f).existsSync()) {
        await VoiceService.playFile(f);
        ok = true;
      } else {
        ok = await VoiceService.speak(widget.speech);
      }
    } catch (_) {}
    if (!mounted || _closing) return; // hung up in the middle: task is not completed
    if (ok && (widget.taskId != null || widget.habitId != null)) {
      setState(() => _done = true);
      if (widget.taskId != null) {
        await NotificationService.completeTask(widget.taskId!, widget.title);
      } else {
        await NotificationService.completeHabit(widget.habitId!, widget.title);
      }
      await Future.delayed(const Duration(milliseconds: 1400));
    } else {
      await Future.delayed(const Duration(milliseconds: 700));
    }
    _end();
  }

  Future<void> _end() async {
    if (_closing) return;
    _closing = true;
    VoiceService.stop();
    NotificationService.dismiss(widget.id);
    if (mounted) Navigator.of(context).pop();
    if (NotificationService.closeAfterCall) {
      NotificationService.closeAfterCall = false;
      await Future.delayed(const Duration(milliseconds: 150));
      SystemNavigator.pop();
    }
  }

  Future<void> _stopReminders() async {
    if (widget.taskId != null) await NotificationService.stopCalls(widget.taskId!, widget.due);
    await _end();
  }

  Widget _big(IconData icon, String label, Color color, VoidCallback onTap) => Column(children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 96, height: 96, child: Icon(icon, color: Colors.white, size: 44)),
          ),
        ),
        const SizedBox(height: 12),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
      ]);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF14110F),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
            child: Column(children: [
              Text(_done ? 'Completed' : (_answered ? 'On call' : 'Incoming call'), style: const TextStyle(color: Colors.white54, fontSize: 16)),
              const SizedBox(height: 10),
              const Text('DAYTIM', style: TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 28),
              ScaleTransition(
                scale: _answered ? const AlwaysStoppedAnimation(1.0) : Tween(begin: 0.94, end: 1.06).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(color: _done ? Colors.green : const Color(0xFFE8501F), shape: BoxShape.circle),
                  child: Icon(_done ? Icons.check : (_answered ? Icons.record_voice_over : Icons.calendar_month), color: Colors.white, size: 60),
                ),
              ),
              const SizedBox(height: 28),
              Text(widget.habitId != null ? 'Habit' : 'Task', style: const TextStyle(color: Colors.white54, fontSize: 14)),
              const SizedBox(height: 4),
              Text(widget.title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
              if (_answered && !_done) const Padding(padding: EdgeInsets.only(top: 10), child: Text('Speaking...', style: TextStyle(color: Colors.white70, fontSize: 18))),
              if (_answered && !_done) const Padding(padding: EdgeInsets.only(top: 14), child: VoiceWave(active: true, height: 44)),
              const Spacer(),
              if (_answered)
                _big(Icons.call_end, 'Hang up', Colors.redAccent, _end)
              else ...[
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _big(Icons.call_end, 'Decline', Colors.redAccent, _end),
                  _big(Icons.call, 'Respond', Colors.green, _answer),
                ]),
                if (widget.taskId != null) ...[
                  const SizedBox(height: 28),
                  OutlinedButton.icon(
                    onPressed: _stopReminders,
                    icon: const Icon(Icons.notifications_off_outlined),
                    label: const Text('Stop reminders', style: TextStyle(fontSize: 16)),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 56),
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              ],
            ]),
          ),
        ),
      ),
    );
  }
}