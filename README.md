# Melody of Us (Android + Windows, Flutter)

Instruments, voice studio, multitrack editor, chords + backing band, learning game and an encrypted private space ("Our Little Secret ♡"). Offline, no accounts, no network.

## IMPORTANT: build status
This source was written in an environment with no Flutter/Android SDK, so it has **never been compiled or run**. Syntax was checked with a Dart parser, but type errors or plugin API mismatches may appear on the first build. Send the error text back and they get fixed.

## Get the APK (no installs on your PC)
1. Create a free GitHub account and a new private repository.
2. Upload everything in this folder (keep the `.github` folder) and commit to `main`.
3. Open the **Actions** tab > "Build Android APK" > wait ~8 minutes (or press *Run workflow*).
4. Open the finished run > **Artifacts** > `music-world-apks` > download. It holds `app-debug.apk` and `app-release.apk`.
5. Copy an APK to the phone, open it, allow "Install unknown apps" for your file manager/browser, install.

The release APK is signed with the Android debug key: fine for installing on your own phone, not for Google Play.

## Build locally instead
Install Flutter + Android Studio (SDK), then in this folder:
`bash tools/setup_android.sh && flutter build apk --debug` (or `--release`).
APK: `build/app/outputs/flutter-apk/`.

## What works (by design)
- Adaptive interface: phone navigation on Android and a desktop navigation rail with a wider dashboard on Windows.
- 60+ instruments: pitched ones on a multi-touch keyboard, percussion as pads. Sounds are **synthesized timbres** (additive/wavetable + drum synthesis), not recorded samples.
- Piano: multi-touch, chords, sustain, volume, octave shift/zoom, auto landscape layout, Expand (full-screen landscape), Bluetooth/USB computer-keyboard keys A–L.
- Low-latency output through a native PCM stream (flutter_pcm_sound).
- Voice recorder: permission handling, input device choice, live waveform, timer, pause/resume, playback, effects (reverb, echo, chorus, deep, high, robot, radio, distortion), rename, trim (copy), WAV share.
- Record instrument takes; export WAV and MIDI.
- Multitrack editor: add tracks, record vocal while the project plays (use headphones), volume, pan, mute, solo, start offset, trim, per-track effect, loop, master volume, auto-mix suggestions with undo, save projects, export finished song (WAV).
- Pitch coach: live note/Hz/sharp-flat, pitch graph, practice mode with accuracy.
- Chords: 17 chord types, listen, favorites, progressions, rule-based backing band (chords/bass/drums on separate tracks) sent to the editor.
- Learn: expanded lesson library across 3 levels with on-screen key guidance, ear training, interval recognition, chord ear training, note recognition, timing test, drum challenge, follow-the-notes, daily challenge, XP, levels, streaks, achievements.
- Our Little Secret: passcode, AES-256 encrypted letters/drafts, hidden messages, surprise dates + preview, memories, love notes (share as image), animated envelope, attach music (stored encrypted), personalization. Sharing = plain copy, **not** a secure link.

## Not implemented (honest list)
MP3 export (WAV/MIDI only) · PDF sheet music / notation · pitch *correction* (auto-tune; detection only) · neural "AI" accompaniment (rule-based instead) · USB/Bluetooth MIDI input · dedicated duet mode (use two tracks + start offsets) · drag-to-move timeline (sliders instead) · guitar/violin-specific playing controls (keyboard layout for all pitched instruments) · EQ/compression in auto-mix (levels + pan only) · other languages · background playback service (audio may stop if Android suspends the app).

## Layout
`lib/engine` synth, effects, mixer, WAV/MIDI, pitch, theory (no UI) · `lib/data` storage + encrypted vault · `lib/ui` screens.
