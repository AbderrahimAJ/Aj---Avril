import 'package:flutter/material.dart';
import '../data/store.dart';

const _appSecrets = <(String, double, double, IconData, String)>[
  ('spark_1', .04, .12, Icons.auto_awesome, 'Even the smallest light can make a dark room feel warmer.'),
  ('spark_2', .88, .20, Icons.favorite_border, 'Somewhere in this little universe, there is always a heart cheering for you.'),
  ('spark_3', .08, .38, Icons.music_note_rounded, 'If love had a soundtrack, every little melody would lead me back to you.'),
  ('spark_4', .91, .43, Icons.star_rounded, 'You do not have to shine every day to be a star.'),
  ('spark_5', .43, .57, Icons.local_florist_rounded, 'Grow at your own pace. Flowers never rush their season.'),
  ('spark_6', .03, .73, Icons.emoji_emotions_outlined, 'I hope something makes you smile today. You deserve that little moment.'),
  ('spark_7', .87, .77, Icons.nightlight_round, 'Even on the longest night, morning is finding its way to you.'),
  ('spark_8', .48, .88, Icons.card_giftcard_rounded, 'One last secret: you are loved exactly as you are. ♡'),
];

class SecretHuntOverlay extends StatelessWidget {
  final Widget child;
  const SecretHuntOverlay({super.key, required this.child});

  void _collect(BuildContext context, String id, String message) {
    if (!Store.I.stats.foundAppSecrets.add(id)) return;
    Store.I.save();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21162B),
        icon: const Icon(Icons.favorite_rounded, color: Color(0xFFFF91C4), size: 32),
        title: const Text('A little secret found!'),
        content: Text(message, textAlign: TextAlign.center, style: const TextStyle(height: 1.6)),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Keep it ♡'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Store.I,
    builder: (context, _) {
      final found = Store.I.stats.foundAppSecrets;
      final remaining = _appSecrets.length - found.length.clamp(0, _appSecrets.length);
      return LayoutBuilder(builder: (context, constraints) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: child),
            for (final secret in _appSecrets)
              if (!found.contains(secret.$1))
                Positioned(
                  left: (constraints.maxWidth * secret.$2).clamp(0.0, constraints.maxWidth - 38).toDouble(),
                  top: (constraints.maxHeight * secret.$3).clamp(0.0, constraints.maxHeight - 38).toDouble(),
                  child: Tooltip(
                    message: 'A tiny secret is hiding here',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _collect(context, secret.$1, secret.$5),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF24152F).withAlpha(220),
                            border: Border.all(color: const Color(0xFFFF9BC8).withAlpha(150)),
                            boxShadow: [BoxShadow(color: const Color(0xFFFF70B7).withAlpha(70), blurRadius: 12)],
                          ),
                          child: Icon(secret.$4, size: 17, color: const Color(0xFFFFA9CE)),
                        ),
                      ),
                    ),
                  ),
                ),
            Positioned(
              right: 10,
              bottom: 8,
              child: IgnorePointer(child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF21162B).withAlpha(235),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFFF9BC8).withAlpha(100)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.search_rounded, size: 14, color: Color(0xFFFFA9CE)),
                  const SizedBox(width: 5),
                  Text('Secrets ${found.length.clamp(0, _appSecrets.length)} / ${_appSecrets.length}  ·  $remaining left', style: const TextStyle(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.w700)),
                ]),
              )),
            ),
          ],
        );
      });
    },
  );
}
