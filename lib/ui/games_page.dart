import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/live.dart';
import '../engine/minigame_music.dart';
import '../engine/pitch.dart';
import '../engine/synth.dart';
import 'common.dart';
import 'piano.dart';
import 'melody_rush_page.dart';

class LearningGamesPage extends StatelessWidget {
  const LearningGamesPage({super.key});
  void _open(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));
  @override
  Widget build(BuildContext context) {
    final games = [
      ('Guided Piano', 'Follow a melody note by note.', Icons.piano, const GuidedPianoGame()),
      ('Rhythm Master', 'Improve timing, accuracy and combos.', Icons.graphic_eq, const RhythmMasterGame()),
      ('Melody Memory', 'Listen, remember, then play it back.', Icons.hearing, const MelodyMemoryGame()),
      ('Beat Notes', 'NEXT Music cyber rhythm game. Chase high scores and unlock Ultimate.', Icons.graphic_eq_rounded, const MelodyRushPage()),
    ];
    return Scaffold(appBar: AppBar(title: const Text('Music games')), body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1050),
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Text('PLAY. LEARN. REPEAT.', style: TextStyle(color: glowOf(context), fontWeight: FontWeight.w800, letterSpacing: 2)),
        const SizedBox(height: 8),
        const Text('Turn practice into a game', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, box) => GridView.count(
          crossAxisCount: box.maxWidth > 700 ? 3 : 1, shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 14, mainAxisSpacing: 14,
          childAspectRatio: box.maxWidth > 700 ? .95 : 3.0,
          children: [for (final g in games) GlassCard(onTap: () => _open(context, g.$4), child: Row(children: [
            Icon(g.$3, size: 34, color: glowOf(context)), const SizedBox(width: 14),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.$1, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(g.$2, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ])), const Icon(Icons.arrow_forward),
          ]))],
        )),
      ]),
    )));
  }
}

abstract class _PianoGameState<T extends StatefulWidget> extends State<T> {
  final FocusNode focus = FocusNode();
  final Set<int> down = {};
  final LiveEngine engine = LiveEngine.I;
  final MiniGameMusic music = MiniGameMusic();
  final Patch piano = instrumentById('grand_piano').patch!;
  static const Map<String, int> keys = {'a':0,'w':1,'s':2,'e':3,'d':4,'f':5,'t':6,'g':7,'y':8,'h':9,'u':10,'j':11,'k':12};
  @override
  void initState() {
    super.initState();
    music.start(T == GuidedPianoGame ? 'practice' : 'memory', bpm: T == GuidedPianoGame ? 84 : 90);
  }
  void playDown(int m) => engine.noteOn(piano, m);
  void playUp(int m) => engine.noteOff(m);
  KeyEventResult key(KeyEvent e, void Function(int) hit) {
    final offset = keys[e.logicalKey.keyLabel.toLowerCase()];
    if (offset == null) return KeyEventResult.ignored;
    final m = 60 + offset;
    if (e is KeyDownEvent) { if (down.add(m)) { playDown(m); hit(m); } }
    if (e is KeyUpEvent) { down.remove(m); playUp(m); }
    return KeyEventResult.handled;
  }
  void releaseAll() { for (final m in down.toList()) { playUp(m); } down.clear(); }
  Widget keyboard({Set<int> guide = const {}, required void Function(int) hit}) => Focus(
    focusNode: focus, autofocus: true,
    onFocusChange: (v) { if (!v) releaseAll(); },
    onKeyEvent: (_, e) => key(e, hit),
    child: GestureDetector(onTap: focus.requestFocus, child: SizedBox(height: 190, child: PianoKeyboard(
      firstMidi: 60, octaves: 1, guide: guide, onDown: (m) { focus.requestFocus(); playDown(m); hit(m); }, onUp: playUp,
    ))),
  );
  @override
  void dispose() { music.dispose(); releaseAll(); focus.dispose(); super.dispose(); }
}

class GuidedPianoGame extends StatefulWidget {
  const GuidedPianoGame({super.key});
  @override
  State<GuidedPianoGame> createState() => _GuidedPianoGameState();
}
class _GuidedPianoGameState extends _PianoGameState<GuidedPianoGame> {
  final notes = [60,60,67,67,69,69,67,65,65,64,64,62,62,60];
  int index = 0, score = 0, misses = 0;
  String message = 'Play the highlighted key to begin.';
  void hit(int m) {
    if (index >= notes.length) return;
    if (m == notes[index]) { score += 10; index++; message = index == notes.length ? 'Melody complete! Great work.' : 'Nice! Keep going.'; }
    else { misses++; message = 'Not quite — look for the glowing key.'; }
    setState(() {});
  }
  @override
  Widget build(BuildContext context) {
    final done = index >= notes.length;
    return Scaffold(appBar: AppBar(title: const Text('Guided Piano')), body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1050), child: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [const Expanded(child: Text('Twinkle, Twinkle', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800))), Text('Score ' + score.toString())]),
        const SizedBox(height: 12),
        LinearProgressIndicator(value: index / notes.length, minHeight: 8),
        const SizedBox(height: 14),
        Container(
          height: 112,
          decoration: BoxDecoration(
            color: const Color(0xFF10091C),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accentOf(context).withAlpha(90)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            Positioned(left: 0, right: 0, bottom: 18, child: Container(height: 3, color: glowOf(context))),
            if (!done)
              TweenAnimationBuilder<double>(
                key: ValueKey(index),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1500),
                builder: (context, progress, child) => Positioned(
                  left: 0, right: 0, top: 4 + progress * 70,
                  child: Center(child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
                    decoration: BoxDecoration(color: accentOf(context), borderRadius: BorderRadius.circular(12)),
                    child: Text(noteName(notes[index]), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  )),
                ),
              ),
            const Positioned(left: 12, bottom: 26, child: Text('PLAY ZONE', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.5))),
          ]),
        ),
        const SizedBox(height: 14),
        GlassCard(child: Column(children: [
          Text(done ? 'FINISHED' : 'NEXT NOTE', style: TextStyle(color: glowOf(context), letterSpacing: 2)),
          Text(done ? '★' : noteName(notes[index]), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900)),
          Text(message, textAlign: TextAlign.center),
          Text('Note ' + index.toString() + ' / ' + notes.length.toString() + ' · Misses ' + misses.toString(), style: const TextStyle(color: Colors.white54)),
        ])),
        const SizedBox(height: 16),
        const Text('Use the piano or PC keys A W S E D F T G Y H U J K.', style: TextStyle(color: Colors.white60)),
        const SizedBox(height: 10),
        keyboard(guide: done ? const {} : {notes[index]}, hit: hit),
        OutlinedButton.icon(onPressed: () => setState(() { index=0; score=0; misses=0; message='Play the highlighted key to begin.'; }), icon: const Icon(Icons.refresh), label: const Text('Restart')),
      ]),
    )));
  }
}

class RhythmMasterGame extends StatefulWidget {
  const RhythmMasterGame({super.key});
  @override
  State<RhythmMasterGame> createState() => _RhythmMasterGameState();
}
class _RhythmMasterGameState extends State<RhythmMasterGame> {
  int bpm=90, beat=0, hits=0, combo=0, best=0;
  double accuracy=0;
  Timer? timer;
  final FocusNode rhythmFocus = FocusNode();
  final MiniGameMusic music = MiniGameMusic();
  DateTime? lastBeat;
  String message='Start the beat, then tap in time.';
  @override
  void initState() { super.initState(); music.start('groove', bpm: bpm); }
  void start() {
    timer?.cancel();
    setState(() { beat=0; hits=0; combo=0; accuracy=0; message='Get ready…'; });
    timer=Timer.periodic(Duration(milliseconds:(60000/bpm).round()), (_) {
      if (!mounted) return;
      beat++; lastBeat=DateTime.now();
      setState(() { message='Beat ' + beat.toString(); });
      if (beat>=32) { timer?.cancel(); setState(() { message='Round complete · ' + accuracy.toStringAsFixed(0) + '% accuracy'; }); }
    });
  }
  void tap() {
    if (lastBeat==null || beat>=32) return;
    final delta=DateTime.now().difference(lastBeat!).inMilliseconds.abs().toDouble();
    final period=60000/bpm;
    final error=delta>period/2 ? period-delta : delta;
    final quality=(1-error/(period/2)).clamp(0.0,1.0);
    hits++;
    if (quality>.65) { combo++; if (combo>best) best=combo; } else { combo=0; }
    accuracy=(accuracy*(hits-1)+quality*100)/hits;
    setState(() { message=quality>.8 ? 'Perfect!' : quality>.5 ? 'Good timing!' : 'Keep practising!'; });
  }
  @override
  void dispose() { timer?.cancel(); music.dispose(); rhythmFocus.dispose(); super.dispose(); }
  Widget stat(String label,String value)=>Column(children:[Text(value,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(color:Colors.white54))]);
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Rhythm Master')),body:KeyboardListener(focusNode:rhythmFocus,autofocus:true,onKeyEvent:(event){if(event is KeyDownEvent && event.logicalKey==LogicalKeyboardKey.space) tap();},child:Center(child:ConstrainedBox(
    constraints:const BoxConstraints(maxWidth:760),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text('Find the pocket',style:Theme.of(context).textTheme.headlineSmall),
      GlassCard(child:Column(children:[
        Text(beat.toString().padLeft(2,'0'),style:TextStyle(fontSize:64,fontWeight:FontWeight.w900,color:glowOf(context))),
        Text(message,textAlign:TextAlign.center),
        Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[stat('Accuracy',accuracy.toStringAsFixed(0)+'%'),stat('Combo',combo.toString()),stat('Best',best.toString())]),
      ])),
      Row(children:[const Text('Tempo'),const Spacer(),Text(bpm.toString()+' BPM')]),
      Slider(value:bpm.toDouble(),min:60,max:180,divisions:24,onChanged:timer?.isActive==true?null:(v){setState(()=>bpm=v.round());music.setTempo(bpm);}),
      SizedBox(height:96,child:FilledButton(onPressed:tap,child:const Text('TAP THE BEAT',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900)))),
      FilledButton.tonal(onPressed:start,child:const Text('Start / restart 32-beat round')),
      const SizedBox(height: 8),
      const Text('On Windows, press SPACE instead of clicking TAP THE BEAT.', style: TextStyle(color: Colors.white54, fontSize: 12)),
    ]),
  ))));
}

class MelodyMemoryGame extends StatefulWidget {
  const MelodyMemoryGame({super.key});
  @override
  State<MelodyMemoryGame> createState()=>_MelodyMemoryGameState();
}
class _MelodyMemoryGameState extends _PianoGameState<MelodyMemoryGame> {
  final melody=<int>[60,64,67,64];
  int index=0,round=1,score=0;
  bool listening=false,accepting=false;
  String message='Listen to a melody, then play it back.';
  Future<void> listen() async {
    if(listening) return;
    setState((){listening=true;accepting=false;index=0;message='Listen carefully…';});
    for(final m in melody) {
      if(!mounted) return;
      engine.noteOn(piano,m,.8);
      await Future<void>.delayed(const Duration(milliseconds:360));
      engine.noteOff(m);
      await Future<void>.delayed(const Duration(milliseconds:140));
    }
    if(mounted) setState((){listening=false;accepting=true;message='Your turn — play it back.';});
  }
  void hit(int m) {
    if(!accepting || index>=melody.length) return;
    if(m==melody[index]) {
      index++;
      if(index==melody.length) { score+=round*10; round++; melody.add([62,65,69,65,62][(round-2)%5]); accepting=false; message='Correct! Round complete — try the next one.'; }
      else { message='Correct note. Keep going.'; }
    } else { accepting=false; message='Almost! Listen again and try once more.'; }
    setState((){});
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Melody Memory')),body:Center(child:ConstrainedBox(
    constraints:const BoxConstraints(maxWidth:1000),child:ListView(padding:const EdgeInsets.all(20),children:[
      Text('Train your musical memory',style:Theme.of(context).textTheme.headlineSmall),
      GlassCard(child:Column(children:[
        Text('ROUND '+round.toString(),style:TextStyle(color:glowOf(context),fontWeight:FontWeight.w800)),
        Text(message,textAlign:TextAlign.center),
        Text('Score '+score.toString(),style:const TextStyle(fontWeight:FontWeight.w800)),
        if(accepting) LinearProgressIndicator(value:index/melody.length),
      ])),
      FilledButton.icon(onPressed:listening?null:listen,icon:const Icon(Icons.volume_up),label:const Text('Listen to melody')),
      const SizedBox(height:12),
      const Text('Play it on the piano or use A W S E D F T G Y H U J K.',style:TextStyle(color:Colors.white60)),
      const SizedBox(height:10),
      keyboard(guide:accepting && index<melody.length?{melody[index]}:const {},hit:hit),
    ]),
  )));
}
