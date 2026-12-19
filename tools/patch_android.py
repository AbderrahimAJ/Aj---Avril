import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent / "android" / "app"
man = root / "src" / "main" / "AndroidManifest.xml"
t = man.read_text()
perms = ['android.permission.RECORD_AUDIO', 'android.permission.MODIFY_AUDIO_SETTINGS']
add = ''.join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in t)
if add or 'android.hardware.microphone' not in t:
    feat = '    <uses-feature android:name="android.hardware.microphone" android:required="false"/>\n' if 'android.hardware.microphone' not in t else ''
    t = t.replace('<application', add + feat + '    <application', 1)
t = re.sub(r'android:label="[^"]*"', 'android:label="Music World"', t, count=1)
man.write_text(t)
for name in ("build.gradle", "build.gradle.kts"):
    g = root / name
    if g.exists():
        s = g.read_text()
        s = re.sub(r'minSdk(?:Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = 24', s)
        g.write_text(s)
print("android project patched")
