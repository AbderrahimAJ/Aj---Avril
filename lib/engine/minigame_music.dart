import 'dart:async';
import '../engine/live.dart';
import '../engine/synth.dart';

/// Original procedural mini-game soundtrack. Every note is synthesized from
/// the app's own instruments, so there are no third-party recordings or
/// external music licences to manage.
class MiniGameMusic {
  Timer? _timer;
  int _step = 0;
  int _bpm = 120;
  String _style = 'cyber';
  bool _paused = false;
  final Set<int> _activeNotes = {};
  int _epoch = 0;
  final LiveEngine _engine = LiveEngine.I;

  void start(String style, {int bpm = 120}) {
    stop();
    _style = style;
    _bpm = bpm.clamp(60, 180).toInt();
    _step = 0;
    _paused = false;
    _tick();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (_paused) return;
    final interval = Duration(milliseconds: (30000 / _bpm).round());
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  void setTempo(int bpm) {
    _bpm = bpm.clamp(60, 180).toInt();
    if (!_paused && _timer != null) _schedule();
  }

  void pause() {
    if (_paused) return;
    _paused = true;
    _timer?.cancel();
    _timer = null;
    _releaseAll();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    _schedule();
  }

  void _note(String instrumentId, int midi, double velocity, int lengthMs) {
    final patch = instrumentById(instrumentId).patch;
    if (patch == null) return;
    final epoch = _epoch;
    _activeNotes.add(midi);
    _engine.noteOn(patch, midi, velocity);
    Future<void>.delayed(Duration(milliseconds: lengthMs), () {
      if (epoch != _epoch) return;
      _engine.noteOff(midi);
      _activeNotes.remove(midi);
    });
  }

  void _tick() {
    if (_paused) return;
    final s = _step % 16;
    final bar = (_step ~/ 16) % 4;
    const roots = [0, 5, 7, 3]; // C, F, G, Eb
    final root = roots[bar];
    final beatMs = 60000 / _bpm;
    final eighthMs = (beatMs / 2).round();

    if (_style == 'practice' || _style == 'memory') {
      const soft = [0, 4, 7, 11, 7, 4, 2, 7, 0, 4, 9, 7, 4, 2, 7, 4];
      final note = 84 + soft[(s + (bar * 3)) % soft.length];
      if (s.isEven) {
        _note('celesta', note, _style == 'memory' ? .19 : .16, (eighthMs * 1.65).round());
      }
      if (s == 0 || s == 8) {
        for (final interval in [0, 7, 12]) {
          _note('electric_piano', 36 + root + interval, .12, (beatMs * 1.7).round());
        }
      }
    } else {
      const cyberLine = [0, 7, 12, 7, 3, 10, 15, 10, 0, 7, 14, 12, 7, 3, 10, 7];
      const grooveLine = [0, 3, 7, 10, 7, 3, 5, 10, 0, 3, 7, 12, 10, 7, 3, 5];
      final line = _style == 'groove' ? grooveLine : cyberLine;
      final leadInstrument = _style == 'groove' ? 'electric_piano' : 'synthesizer';
      final bassMidi = 48 + root;
      if (s % 4 == 0) {
        _note('bass', bassMidi, .25, (beatMs * 1.7).round());
        for (final interval in [0, 7, 12]) {
          _note(leadInstrument, 36 + root + interval, .13, (beatMs * 1.5).round());
        }
      }
      if (s.isEven) {
        _note(leadInstrument, 84 + root + line[s], .20, (eighthMs * 1.55).round());
      }
      if (s % 2 == 0) {
        if (s % 8 == 0 || s % 8 == 4) {
          _engine.hitSound('kick909', .22);
        } else {
          _engine.hitSound('snare909', .12);
        }
        _engine.hitSound('hatC', .07);
      } else if (_style == 'cyber') {
        _engine.hitSound('hatC', .045);
      }
    }
    _step++;
  }

  void _releaseAll() {
    for (final midi in _activeNotes.toList()) {
      _engine.noteOff(midi);
    }
    _activeNotes.clear();
  }

  void stop() {
    _epoch++;
    _timer?.cancel();
    _timer = null;
    _paused = false;
    _releaseAll();
  }

  void dispose() => stop();
}
