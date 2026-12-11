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

  /// Starts recording. Returns the file path, or null if the microphone is not allowed.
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

  /// Plays a recorded file and waits until it has finished.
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

  /// Speaks the text and waits until it has finished.
  static Future<void> speak(String text) async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.awaitSpeakCompletion(true);
      await _tts.speak(text);
    } catch (_) {}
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