import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'synth.dart';
import 'wav.dart';

/// Real-time polyphonic output: voices are mixed in Dart and streamed to a
/// native low-latency PCM output (flutter_pcm_sound).
class LiveEngine {
  LiveEngine._();
  static final LiveEngine I = LiveEngine._();

  bool ready = false;
  bool fallback = false; // true on platforms without the PCM streaming plugin (e.g. Windows)
  String? error;
  double volume = .8;
  bool sustain = false;
  final List<Voice> _voices = [];
  final List<DrumVoice> _drums = [];
  final Set<int> _held = {};
  final Set<int> _sustained = {};
  final Map<int, AudioPlayer> _fbPlayers = {};
  final Map<String, Uint8List> _fbCache = {};
  final List<AudioPlayer> _fbDrums = [];
  int _fbIdx = 0;

  Future<void> init() async {
    if (ready) return;
    try {
      await FlutterPcmSound.setup(sampleRate: kSampleRate, channelCount: 1);
      await FlutterPcmSound.setFeedThreshold(1536);
      FlutterPcmSound.setFeedCallback(_onFeed);
      FlutterPcmSound.start();
      ready = true;
    } catch (e) {
      // No native PCM stream here: fall back to playing pre-rendered notes (a bit more latency).
      fallback = true;
      ready = true;
      error = null;
    }
  }

  Uint8List _renderNote(Patch p, int midi) {
    final v = Voice(p, midi, 0.9);
    final n = (2.6 * kSampleRate).round();
    final off = (2.2 * kSampleRate).round();
    final out = Float32List(n);
    for (var i = 0; i < n && !v.done; i++) {
      if (i == off) v.release();
      out[i] = v.next();
    }
    return encodeWav(out);
  }

  Uint8List _renderDrum(String sound, double rate) {
    final d = DrumVoice(drumSound(sound), rate, 1.0);
    final out = <double>[];
    while (!d.done) {
      out.add(d.next());
    }
    return encodeWav(Float32List.fromList(out));
  }

  void _fbNoteOn(Patch p, int midi, double vel) {
    final bytes = _fbCache.putIfAbsent('${identityHashCode(p)}_$midi', () => _renderNote(p, midi));
    final ap = _fbPlayers.putIfAbsent(midi, () => AudioPlayer());
    ap.setVolume((volume * vel * 1.2).clamp(0.0, 1.0).toDouble());
    ap.play(BytesSource(bytes));
  }

  void _fbDrum(String sound, double rate, double vel) {
    final bytes = _fbCache.putIfAbsent('d_${sound}_$rate', () => _renderDrum(sound, rate));
    if (_fbDrums.length
