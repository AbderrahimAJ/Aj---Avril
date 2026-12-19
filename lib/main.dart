import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/store.dart';
import 'engine/live.dart';
import 'ui/chords_page.dart';
import 'ui/common.dart';
import 'ui/editor_page.dart';
import 'ui/instruments_page.dart';
import 'ui/learn_page.dart';
import 'ui/my_music_page.dart';
import 'ui/play_page.dart';
import 'ui/secret_page.dart';
import 'ui/settings_page.dart';
import 'ui/studio_page.dart';
import 'engine/synth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.I.init();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const MusicWorldApp());
  LiveEngine.I.init();
}

class MusicWorldApp extends StatelessWidget {
  const MusicWorldApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Store.I.accentTick,
      builder: (_, __, ___) => MaterialApp(
        title: 'Music World',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kAccents[Store.I.settings.accent.clamp(0, kAccents.length - 1).toInt()]),
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int idx = 0;
  void go(int i) => setState(() => idx = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onGo: go),
      const InstrumentsPage(),
      const StudioPage(),
      const MyMusicPage(),
      const MorePage(),
    ];
    return Scaffold(
      body: IndexedStack(index: idx, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.piano_outlined), selectedIcon: Icon(Icons.piano), label: 'Instruments'),
          NavigationDestination(icon: Icon(Icons.mic_none), selectedIcon: Icon(Icons.mic), label: 'Studio'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'My Music'),
          NavigationDestination(icon: Icon(Icons.apps), label: 'More'),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  final void Function(int) onGo;
  const HomePage({super.key, required this.onGo});

  void _push(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final glow = glowOf(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Store.I,
          builder: (context, _) {
            final s = Store.I.stats;
            final recent = Store.I.recs.take(3).toList();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text('MUSIC WORLD',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 4, color: glow, shadows: [Shadow(color: accentOf(context), blurRadius: 24)])),
              const SizedBox(height: 4),
              Text('Level ${s.level} · ${s.xp} XP · 🔥 ${s.streak}', style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 16),
              GlassCard(
                onTap: () => _push(context, PlayPage(instrumentById('grand_piano'))),
                child: const Row(children: [
                  Text('🎹', style: TextStyle(fontSize: 46)),
                  SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Play the piano', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    Text('Multi-touch keys, sustain, landscape mode, recording', style: TextStyle(color: Colors.white60)),
                  ])),
                ]),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  _tile(context, '🎤', 'Record voice', () => onGo(2)),
                  _tile(context, '🎚️', 'New project', () {
                    final p = Store.I.newProject('Project ${Store.I.projects.length + 1}');
                    _push(context, EditorPage(p));
                  }),
                  _tile(context, '🎼', 'Chords & backing', () => _push(context, const ChordsPage())),
                  _tile(context, '🎓', 'Learn', () => _push(context, const LearnPage())),
                  _tile(context, '🥁', 'Drums', () => _push(context, PlayPage(instrumentById('drums')))),
                  _tile(context, '💜', 'Our Little Secret ♡', () => _push(context, const SecretGate())),
                ],
              ),
              if (recent.isNotEmpty) ...[
                const Heading('Latest in My Music'),
                for (final r in recent) Padding(padding: const EdgeInsets.only(bottom: 8), child: RecTile(r)),
              ],
            ]);
          },
        ),
      ),
    );
  }

  Widget _tile(BuildContext c, String emoji, String label, VoidCallback onTap) => GlassCard(
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(emoji, style: const TextStyle(fontSize: 30)),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}

class MorePage extends StatelessWidget {
  const MorePage({super.key});
  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget item(IconData i, String t, String sub, Widget page) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            onTap: () => push(page),
            child: Row(children: [
              Icon(i, size: 30),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              ])),
              const Icon(Icons.chevron_right),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        item(Icons.school, 'Learn', 'Lessons, ear training, challenges, achievements', const LearnPage()),
        item(Icons.queue_music, 'Chords & backing band', 'Chord library, progressions, generated backing tracks', const ChordsPage()),
        item(Icons.favorite, 'Our Little Secret ♡', 'Private letters, surprises and love notes', const SecretGate()),
        item(Icons.settings, 'Settings', 'Theme, sound, microphone, storage, privacy', const SettingsPage()),
      ]),
    );
  }
}
