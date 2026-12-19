import 'package:flutter/material.dart';

class AvrilRoomGate extends StatefulWidget {
  const AvrilRoomGate({super.key});
  @override
  State<AvrilRoomGate> createState() => _AvrilRoomGateState();
}

class _AvrilRoomGateState extends State<AvrilRoomGate> {
  final _password = TextEditingController();
  bool _unlocked = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _tryUnlock() {
    if (_password.text.trim().toLowerCase() == 'iloveyou') {
      setState(() { _unlocked = true; _error = null; });
    } else {
      setState(() => _error = 'Not quite, my love. Try the three little words. ♡');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF100817),
    appBar: AppBar(title: Text(_unlocked ? 'A little room for Avril ♡' : 'A secret door ♡'), backgroundColor: const Color(0xFF100817)),
    body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          child: _unlocked ? const _AvrilLetter(key: ValueKey('letter')) : _PasswordDoor(
            key: const ValueKey('door'),
            controller: _password,
            error: _error,
            onUnlock: _tryUnlock,
          ),
        ),
      ),
    )),
  );
}

class _PasswordDoor extends StatelessWidget {
  final TextEditingController controller;
  final String? error;
  final VoidCallback onUnlock;
  const _PasswordDoor({super.key, required this.controller, required this.error, required this.onUnlock});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.lock_heart_rounded, color: Color(0xFFFF8FBD), size: 76),
      const SizedBox(height: 22),
      const Text('A room made just for you', textAlign: TextAlign.center, style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: Color(0xFFFFC7DF))),
      const SizedBox(height: 10),
      const Text('Somewhere in our little universe, there is a door with a password.\nA tiny hint: three words I never get tired of saying.', textAlign: TextAlign.center, style: TextStyle(height: 1.6, color: Colors.white70)),
      const SizedBox(height: 24),
      TextField(
        controller: controller,
        obscureText: true,
        textAlign: TextAlign.center,
        onSubmitted: (_) => onUnlock(),
        decoration: InputDecoration(
          hintText: 'Enter the secret words',
          errorText: error,
          filled: true,
          fillColor: Colors.white.withAlpha(10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: onUnlock,
        icon: const Icon(Icons.key_rounded),
        label: const Text('Open my little room'),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB84F83), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15)),
      ),
    ],
  );
}

class _AvrilLetter extends StatelessWidget {
  const _AvrilLetter({super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(child: Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF32172F), Color(0xFF171126), Color(0xFF24152C)]),
      border: Border.all(color: const Color(0xFFFF9BC8).withAlpha(110)),
      boxShadow: [BoxShadow(color: const Color(0xFFFF5C9D).withAlpha(35), blurRadius: 35, spreadRadius: 2)],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
      const Icon(Icons.favorite_rounded, color: Color(0xFFFF8FBD), size: 54),
      const SizedBox(height: 12),
      const Text('For my lovely potato, Avril', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, fontSize: 29, color: Color(0xFFFFC7DF), fontWeight: FontWeight.w700)),
      const SizedBox(height: 22),
      const Text(
        'My Avril,\n\nIf you ever forget how special you are, come back to this little room. You bring color to ordinary moments, warmth to quiet nights, and a kind of magic into my life that I never want to take for granted. I love your laugh, your thoughts, your little ways of seeing the world, and even the days when you do not feel like your brightest self. You never have to pretend with me.\n\nI wish I could be beside you for every sunrise and every difficult evening. Until that day, let this little corner remind you that someone far away is cheering for you, thinking of you, and choosing you with a full heart.\n\nYou are not a burden on the days you feel low. You are not less wonderful when you are tired. You do not need to earn love by being happy, perfect, or strong all the time. You deserve patience, tenderness, rest, and beautiful things simply because you are you.\n\nKeep going, my love. Take life one small step at a time. Your dreams are still waiting for you, and I believe in the person you are becoming. Rainy days do not mean the garden is failing; sometimes they are what help the flowers grow.\n\nAnd whenever the distance feels too big, remember: this is only a chapter, not the whole story. I cannot wait for the ordinary days we will get to share.\n\nI love you. Always your biggest fan. ♡',
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'serif', fontSize: 17, height: 1.8, color: Color(0xFFFFF0F6)),
      ),
      const SizedBox(height: 22),
      const Divider(color: Color(0x66FF9BC8)),
      const Text('A little reminder for hard days', style: TextStyle(color: Color(0xFFFFA9CE), fontWeight: FontWeight.w800, letterSpacing: 1)),
      const SizedBox(height: 10),
      const Text('You have already made it through days you once thought would be too heavy. Be gentle with yourself. Small progress is still progress, and you are allowed to begin again tomorrow.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, height: 1.7)),
      const SizedBox(height: 18),
      const Text('Made with love, just for you. ♡', style: TextStyle(color: Color(0xFFFFC7DF), fontStyle: FontStyle.italic, fontSize: 16)),
    ]),
  ));
}
