import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class VoiceService {
  static final AudioRecorder _rec = AudioRecorder();
  static final FlutterTts _tts = FlutterTts();
  static AudioPlayer? _player;
  static bool _ttsReady = false;

  static Future<String?> startRecording() async {
    if (!await _rec.hasPermission()) return null;
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
    return path;
  }

  static Future<String?> stopRecording() => _rec.stop();

  static Future<void> deleteFile(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<void> playFile(String path) async {
    final p = _player ??= AudioPlayer();
    await p.stop();
    final done = Completer<void>();
    final sub = p.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    await p.play(DeviceFileSource(path));
    await done.future.timeout(const Duration(minutes: 2), onTimeout: () {});
    await sub.cancel();
  }

  /// Gets the voice engine ready so speaking starts instantly when the call is answered.
  static Future<void> warmUp() async {
    if (_ttsReady) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _ttsReady = true;
    } catch (_) {}
  }

  /// Speaks the text and waits until it has finished. Returns false if it could not speak.
  static Future<bool> speak(String text) async {
    try {
      await warmUp();
      final r = await _tts.speak(text);
      return r == 1;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _player?.stop();
    } catch (_) {}
  }
}