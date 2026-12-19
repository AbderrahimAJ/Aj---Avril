import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import '../data/store.dart';
import '../engine/live.dart';
import '../engine/synth.dart';
import 'common.dart';
import 'editor_page.dart';
import 'piano.dart';

Future<Float32List> renderAsync(String id, List<NoteEvent> ev) =>
    Isolate.run(() => renderEvents(instrumentById(id), ev));

class PlayPage extends StatefulWidget {
  final Instrument instrument;
  const PlayPage(this.instrument, {super.key});
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  late Instrument ins = widget.instrument;
  final eng = LiveEngine.I;
  int startOct = 3;
  int? octaves;
  bool sustain = false, expanded = false, rec = false;
  double vol = Store.I.settings.volume;
  final sw = Stopwatch();
  final events = <NoteEvent>[];
  final open = <int, NoteEvent>{};
  final pending = <NoteEvent>[];
  Timer? ticker, arpTimer;
  int played = 0, arpIdx = 0;
  int? arpLast;
  final arpHeld = <int>[];
  final flash = <int>{};
  final kd = <int>{};
  final focus = FocusNode();

  static const _keyMap = {
    'a': 0, 'w': 1, 's': 2, 'e': 3, 'd': 4, 'f': 5, 't': 6, 'g': 7, 'y': 8, 'h': 9, 'u': 10, 'j': 11, 'k': 12,
    'o': 13, 'l': 14, 'p': 15,
  };

  @override
  void initState() {
    super.initState();
    eng.init().then((_) {
      if (mounted) setState(() {});
    });
    eng.volume = vol;
  }

  @override
  void dispose() {
    ticker?.cancel();
    arpTimer?.cancel();
    eng.stopAll();
    eng.sustain = false;
    focus.dispose();
    if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    final s = Store.I.stats;
    if (played > 0) {
      s.notes += played;
      Store.I.addXp(played ~/ 10);
    }
    super.dispose();
  }

  double _now() => sw.elapsedMilliseconds / 1000.0;

  void _down(int m) {
    played++;
    if (ins.arp) {
      arpHeld
        ..add(m)
        ..sort();
      arpTimer ??= Timer.periodic(const Duration(milliseconds: 140), _arpStep);
      return;
    }
    _on(m);
  }

  void _up(int m) {
    if (ins.arp) {
      arpHeld.remove(m);
      return;
    }
    _off(m);
  }

  void _arpStep(Timer t) {
    if (arpLast != null) {
      _off(arpLast!);
      arpLast = null;
    }
    if (arpHeld.isEmpty) return;
    final n = arpHeld[arpIdx % arpHeld.length];
    arpIdx++;
    _on(n);
    arpLast = n;
  }

  void _on(int m) {
    eng.noteOn(ins.patch!, m, .85);
    if (rec) {
      final e = NoteEvent(_now(), 0.0, m, .85);
      events.add(e);
      open[m] = e;
    }
  }

  void _off(int m) {
    eng.noteOff(m);
    final e = open.remove(m);
    if (e != null) {
      e.dur = _now() - e.t;
      if (eng.sustain) pending.add(e);
    }
  }

  void _setSustain(bool v) {
    setState(() => sustain = v);
    eng.setSustain(v);
    if (!v) {
      for (final e in pending) {
        e.dur = _now() - e.t;
      }
      pending.clear();
    }
  }

  void _pad(int i) {
    played++;
    eng.hit(ins, i);
    if (rec) events.add(NoteEvent(_now(), .25, i, .9));
    setState(() => flash.add(i));
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => flash.remove(i));
    });
  }

  Future<void> _setExpanded(bool v) async {
    expanded = v;
    final platform = Theme.of(context).platform;
    final isMobile = platform == TargetPlatform.android || platform == TargetPlatform.iOS;
    if (isMobile) {
      if (v) {
        await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    }
    if (mounted) setState(() {});
  }

  void _toggleRec() {
    if (!rec) {
      events.clear();
      open.clear();
      pending.clear();
      sw
        ..reset()
        ..start();
      ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (mounted) setState(() {});
      });
      setState(() => rec = true);
    } else {
      _stopRec();
    }
  }

  Future<void> _stopRec() async {
    sw.stop();
    ticker?.cancel();
    for (final e in [...open.values, ...pending]) {
      e.dur = _now() - e.t;
    }
    open.clear();
    pending.clear();
    setState(() => rec = false);
    if (events.isEmpty) {
      snack(context, 'Nothing was played.');
      return;
    }
    final name = await askText(context, 'Name your recording', initial: Store.I.uniqueName(ins.name));
    if (name == null || !mounted) return;
    final evs = [...events];
    final id = ins.id;
    final r = await withBusy(context, 'Rendering performance…', () async {
      final audio = await renderAsync(id, evs);
      return Store.I.addSamples(audio, name.isEmpty ? Store.I.uniqueName(ins.name) : name,
          kind: 'instrument', instrumentId: id, notes: evs);
    });
    if (r == null || !mounted) return;
    showGained(context, Store.I.addXp(5));
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Saved to My Music'),
        content: Text('"${r.name}" is saved. Start a project with it in the multitrack editor?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open editor')),
        ],
      ),
    );
    if (go == true && mounted) {
      final p = Store.I.newProject('Project ${Store.I.projects.length + 1}');
      Store.I.addTrack(p, r);
      await Navigator.push(context, MaterialPageRoute(builder: (_) => EditorPage(p)));
    }
  }

  void _releaseKeyboardKeys() {
    for (final m in kd.toList()) {
      _up(m);
    }
    kd.clear();
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (ins.isKit) return KeyEventResult.ignored;
    final off = _keyMap[e.logicalKey.keyLabel.toLowerCase()];
    if (off == null) return KeyEventResult.ignored;
    final m = 12 * (startOct + 1) + off;
    if (e is KeyDownEvent) {
      if (kd.add(m)) _down(m);
    } else if (e is KeyUpEvent) {
      kd.remove(m);
      _up(m);
    }
    return KeyEventResult.handled;
  }

  Widget _controls(bool compact) {
    final list = kInstruments.where((i) => i.isKit == ins.isKit && Store.I.unlocked(i)).toList();
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [
        DropdownButton<String>(
          value: list.any((i) => i.id == ins.id) ? ins.id : null,
          underline: const SizedBox(),
          items: [for (final i in list) DropdownMenuItem(value: i.id, child: Text(Theme.of(context).platform == TargetPlatform.windows ? i.name : '${i.emoji} ${i.name}'))],
          onChanged: rec
              ? null
              : (v) {
                  eng.stopAll();
                  arpHeld.clear();
                  setState(() => ins = instrumentById(v!));
                },
        ),
        if (!ins.isKit) ...[
          IconButton(
              tooltip: 'Lower octave',
              onPressed: startOct > 0 ? () => setState(() => startOct--) : null,
              icon: const Icon(Icons.chevron_left)),
          Text('C$startOct'),
          IconButton(
              tooltip: 'Higher octave',
              onPressed: startOct < 6 ? () => setState(() => startOct++) : null,
              icon: const Icon(Icons.chevron_right)),
          IconButton(
              tooltip: 'Fewer octaves',
              onPressed: () => setState(() => octaves = ((octaves ?? 2) - 1).clamp(1, 5).toInt()),
              icon: const Icon(Icons.zoom_in)),
          IconButton(
              tooltip: 'More octaves',
              onPressed: () => setState(() => octaves = ((octaves ?? 2) + 1).clamp(1, 5).toInt()),
              icon: const Icon(Icons.zoom_out)),
          if (!ins.arp)
            FilterChip(label: const Text('Sustain'), selected: sustain, onSelected: _setSustain),
        ],
        SizedBox(
          width: compact ? 110 : 150,
          child: Slider(
            value: vol,
            onChanged: (v) {
              setState(() => vol = v);
              eng.volume = v;
              Store.I.settings.volume = v;
            },
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: rec ? Colors.red : null),
          onPressed: _toggleRec,
          icon: Icon(rec ? Icons.stop : Icons.fiber_manual_record),
          label: Text(rec ? fmtDur(_now()) : 'Rec'),
        ),
        IconButton(
          tooltip: expanded ? 'Exit full screen' : 'Expand piano',
          onPressed: () => _setExpanded(!expanded),
          icon: Icon(expanded ? Icons.fullscreen_exit : Icons.fullscreen),
        ),
      ],
    );
  }

  Widget _kit(bool land) {
    final pads = ins.pads!;
    return GridView.count(
      padding: const EdgeInsets.all(12),
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: land ? 6 : (pads.length > 8 ? 3 : 2),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: land ? 1.5 : 1.2,
      children: [
        for (var i = 0; i < pads.length; i++)
          Listener(
            onPointerDown: (_) => _pad(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 80),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: flash.contains(i) ? glowOf(context) : accentOf(context).withAlpha(60),
                border: Border.all(color: accentOf(context)),
                boxShadow: flash.contains(i) ? [BoxShadow(color: accentOf(context), blurRadius: 18)] : null,
              ),
              alignment: Alignment.center,
              child: Text(pads[i].label,
                  style: TextStyle(fontWeight: FontWeight.w700, color: flash.contains(i) ? Colors.black : Colors.white)),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return OrientationBuilder(builder: (context, o) {
      final land = o == Orientation.landscape;
      final n = octaves ?? (land || expanded ? 3 : 2);
      return Scaffold(
        appBar: (land || expanded)
            ? null
            : AppBar(title: Text(Theme.of(context).platform == TargetPlatform.windows ? ins.name : '${ins.emoji} ${ins.name}'), actions: [
                IconButton(
                    tooltip: 'Latency tip',
                    onPressed: () => snack(context, 'Use wired or low-latency headphones for the best response.'),
                    icon: const Icon(Icons.headphones)),
              ]),
        body: SafeArea(
          child: Focus(
            focusNode: focus,
            autofocus: true,
            onFocusChange: (hasFocus) {
              if (!hasFocus) _releaseKeyboardKeys();
            },
            onKeyEvent: _key,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) {
                if (!focus.hasFocus) focus.requestFocus();
              },
              child: Column(children: [
              if (eng.error != null)
                Container(
                  color: Colors.red.withAlpha(60),
                  padding: const EdgeInsets.all(8),
                  child: Text('Audio output unavailable: ${eng.error}'),
                ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: land ? 0 : 4),
                child: land
                    ? Row(children: [
                        IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back)),
                        Expanded(child: _controls(true)),
                      ])
                    : _controls(false),
              ),
              if (!ins.isKit && Theme.of(context).platform == TargetPlatform.windows)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'PC KEYS   A W S E D F T G Y H U J K O L P    ·    Click the piano or press a key to play',
                      style: TextStyle(color: Colors.white54, fontSize: 11, letterSpacing: .35),
                    ),
                  ),
                ),
              Expanded(
                child: ins.isKit
                    ? _kit(land)
                    : Padding(
                        padding: EdgeInsets.fromLTRB(land ? 0 : 6, 6, land ? 0 : 6, land ? 0 : 20),
                        child: PianoKeyboard(
                          key: ValueKey('$startOct-$n'),
                          firstMidi: 12 * (startOct + 1),
                          octaves: n,
                          onDown: _down,
                          onUp: _up,
                        ),
                      ),
              ),
            ]),
            ),
          ),
        ),
      );
    });
  }
}
