import 'package:daytim/state/prefs.dart';
import 'package:flutter/material.dart';
import '../services/notification_service.dart';

class CallScreen extends StatefulWidget {
  final int id;
  final String title, body;
  const CallScreen({super.key, required this.id, required this.title, required this.body});
  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _dismiss({bool snooze = false}) async {
    await NotificationService.dismiss(widget.id);
    if (snooze) await NotificationService.snooze(widget.title, widget.body);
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
              const Text('DayTim reminder', style: TextStyle(color: Colors.white54, fontSize: 16)),
              const SizedBox(height: 28),
              ScaleTransition(
                scale: Tween(begin: 0.92, end: 1.08).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: const BoxDecoration(color: Color(0xFFE8501F), shape: BoxShape.circle),
                  child: const Icon(Icons.alarm, color: Colors.white, size: 60),
                ),
              ),
              const SizedBox(height: 32),
              Text(widget.title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(widget.body, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 18)),
              const Spacer(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _btn(Icons.close, 'Dismiss', Colors.redAccent, () => _dismiss()),
                _btn(Icons.snooze, 'Snooze ${Prefs.i.snoozeMinutes} min', Colors.green, () => _dismiss(snooze: true)),
              ]),
              const SizedBox(height: 24),
            ]),
          ),
        ),
      ),
    );
  }
}