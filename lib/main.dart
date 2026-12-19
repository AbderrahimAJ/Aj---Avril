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
        title: 'Melody of Us',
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
    const destinations = [
      NavigationRailDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: Text('Home')),
      NavigationRailDestination(icon: Icon(Icons.piano_outlined), selectedIcon: Icon(Icons.piano), label: Text('Instruments')),
      NavigationRailDestination(icon: Icon(Icons.mic_none), selectedIcon: Icon(Icons.mic), label: Text('Studio')),
      NavigationRailDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: Text('My Music')),
      NavigationRailDestination(icon: Icon(Icons.apps), label: Text('More')),
    ];
    return Scaffold(
      body: LayoutBuilder(builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;
        final content = Expanded(child: IndexedStack(index: idx, children: pages));
        if (desktop) {
          return Row(children: [
            Container(
              width: 232,
              decoration: BoxDecoration(
                color: const Color(0xFF0D0715),
                border: Border(right: BorderSide(color: accentOf(context).withAlpha(45))),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 28, 16, 22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.graphic_eq_rounded, color: glowOf(context), size: 28),
                    const SizedBox(height: 12),
                    const Text('MELODY OF US', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                    const SizedBox(height: 4),
                    const Text('Your music space', style: TextStyle(color: Colors.white54, fontSize: 11)),
                  ]),
                ),
                Divider(height: 1, color: accentOf(context).withAlpha(35)),
                Expanded(child: NavigationRail(
                  extended: true,
                  minExtendedWidth: 220,
                  backgroundColor: Colors.transparent,
                  selectedIndex: idx,
                  onDestinationSelected: go,
                  labelType: NavigationRailLabelType.none,
                  groupAlignment: -0.85,
                  destinations: destinations,
                )),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text('Made with love ♡', style: TextStyle(color: glowOf(context).withAlpha(150), fontSize: 11)),
                ),
              ]),
            ),
            content,
          ]);
        }
        return Column(children: [
          Expanded(child: IndexedStack(index: idx, children: pages)),
          NavigationBar(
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
        ]);
      }),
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
            if (MediaQuery.of(context).size.width >= 900) {
              return _desktopHome(context, s, recent, glow);
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text('MELODY OF US',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 3, color: glow, shadows: [Shadow(color: accentOf(context), blurRadius: 24)])),
              const SizedBox(height: 6),
              Text('A little universe made of music, memories & us.', style: TextStyle(color: Colors.white.withAlpha(175), fontSize: 13, letterSpacing: .3)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, children: [
                _pill(context, Icons.stars_rounded, 'LEVEL ${s.level}'),
                _pill(context, Icons.bolt_rounded, '${s.xp} XP'),
                _pill(context, Icons.local_fire_department_rounded, '${s.streak} day streak'),
              ]),
              const SizedBox(height: 16),
              GlassCard(
                onTap: () => _push(context, PlayPage(instrumentById('grand_piano'))),
                child: Row(children: [
                  Icon(Icons.piano_rounded, size: 48, color: glowOf(context)),
                  SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Make something beautiful', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    Text('Play, record, learn — let a melody become a memory.', style: TextStyle(color: Colors.white60)),
                  ])),
                ]),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: MediaQuery.of(context).size.width >= 1500 ? 4 : MediaQuery.of(context).size.width >= 900 ? 3 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: MediaQuery.of(context).size.width >= 900 ? 2.0 : 1.5,
                children: [
                  _tile(context, Icons.mic_none_rounded, 'Record voice', () => onGo(2)),
                  _tile(context, Icons.multitrack_audio_rounded, 'New project', () {
                    final p = Store.I.newProject('Project ${Store.I.projects.length + 1}');
                    _push(context, EditorPage(p));
                  }),
                  _tile(context, Icons.queue_music_rounded, 'Chords & backing', () => _push(context, const ChordsPage())),
                  _tile(context, Icons.school_outlined, 'Learn', () => _push(context, const LearnPage())),
                  _tile(context, Icons.album_outlined, 'Drums', () => _push(context, PlayPage(instrumentById('drums')))),
                  _tile(context, Icons.nightlight_round, 'Our Little Secret ♡', () => _push(context, const SecretGate())),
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

  Widget _desktopHome(BuildContext context, dynamic stats, List<dynamic> recent, Color glow) {
    final width = MediaQuery.of(context).size.width;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1420),
        child: ListView(
          padding: EdgeInsets.symmetric(horizontal: width > 1200 ? 42 : 28, vertical: 30),
          children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('YOUR PRIVATE MUSIC UNIVERSE', style: TextStyle(color: glow, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.4)),
                const SizedBox(height: 8),
                const Text('Make room for\na little magic.', style: TextStyle(fontSize: 38, height: 1.08, fontWeight: FontWeight.w900, letterSpacing: -.8)),
                const SizedBox(height: 10),
                const Text('Play, create, learn, and keep the melodies that mean something.', style: TextStyle(color: Colors.white60, fontSize: 14)),
              ])),
              const SizedBox(width: 24),
              Container(
                width: 270,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: const Color(0xFF160D24), borderRadius: BorderRadius.circular(22), border: Border.all(color: accentOf(context).withAlpha(65))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Icon(Icons.auto_awesome, color: glow, size: 18), const SizedBox(width: 8), const Text('YOUR JOURNEY', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w800))]),
                  const SizedBox(height: 16),
                  Text('LEVEL ${stats.level}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: glow)),
                  const SizedBox(height: 5),
                  Text('${stats.xp} XP earned  ·  ${stats.streak} day streak', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ]),
              ),
            ]),
            const SizedBox(height: 28),
            GlassCard(
              padding: const EdgeInsets.all(24),
              tint: const Color(0xFF8F477C),
              onTap: () => _push(context, PlayPage(instrumentById('grand_piano'))),
              child: Row(children: [
                Container(width: 66, height: 66, decoration: BoxDecoration(color: Colors.white.withAlpha(18), borderRadius: BorderRadius.circular(18)), child: Icon(Icons.piano_rounded, size: 36, color: glow)),
                const SizedBox(width: 20),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('OPEN THE PIANO', style: TextStyle(fontSize: 11, letterSpacing: 1.7, fontWeight: FontWeight.w800, color: Colors.white70)),
                  SizedBox(height: 5),
                  Text('Make something beautiful', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
                  SizedBox(height: 4),
                  Text('Start playing, record an idea, or simply explore a sound.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ])),
                Icon(Icons.arrow_forward_rounded, size: 28, color: glow),
              ]),
            ),
            const SizedBox(height: 28),
            const Heading('CREATE & EXPLORE'),
            GridView.count(
              crossAxisCount: width >= 1450 ? 4 : 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.75,
              children: [
                _desktopTile(context, Icons.mic_none_rounded, 'Record voice', 'Capture a thought or a melody.', () => onGo(2)),
                _desktopTile(context, Icons.multitrack_audio_rounded, 'New project', 'Build a song layer by layer.', () { final p = Store.I.newProject('Project ${Store.I.projects.length + 1}'); _push(context, EditorPage(p)); }),
                _desktopTile(context, Icons.queue_music_rounded, 'Chords & backing', 'Find progressions and create backing.', () => _push(context, const ChordsPage())),
                _desktopTile(context, Icons.school_outlined, 'Learn music', 'Lessons, challenges and ear training.', () => _push(context, const LearnPage())),
                _desktopTile(context, Icons.album_outlined, 'Drum room', 'Explore percussion and rhythm.', () => _push(context, PlayPage(instrumentById('drums')))),
                _desktopTile(context, Icons.favorite_border_rounded, 'Our little secret', 'A private corner made for two.', () => _push(context, const SecretGate())),
              ],
            ),
            if (recent.isNotEmpty) ...[
              const Heading('RECENT CREATIONS'),
              for (final r in recent) Padding(padding: const EdgeInsets.only(bottom: 9), child: RecTile(r)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _desktopTile(BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) => GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          Icon(icon, size: 29, color: glowOf(context)),
          const SizedBox(width: 14),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 5),
            Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 11), maxLines: 2, overflow: TextOverflow.ellipsis),
          ])),
          const Icon(Icons.chevron_right, color: Colors.white38),
        ]),
      );

  Widget _pill(BuildContext c, IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: accentOf(c).withAlpha(24),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: accentOf(c).withAlpha(65)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: glowOf(c)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _tile(BuildContext c, IconData icon, String label, VoidCallback onTap) => GlassCard(
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 30, color: glowOf(c)),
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
