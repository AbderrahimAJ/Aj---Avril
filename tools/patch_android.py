import re, pathlib

android = pathlib.Path(__file__).resolve().parent.parent / "android"
root = android / "app"

# ---- 1. manifest: permissions + app name
man = root / "src" / "main" / "AndroidManifest.xml"
t = man.read_text()
perms = ['android.permission.RECORD_AUDIO', 'android.permission.MODIFY_AUDIO_SETTINGS']
add = ''.join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in t)
feat = '' if 'android.hardware.microphone' in t else \
    '    <uses-feature android:name="android.hardware.microphone" android:required="false"/>\n'
if add or feat:
    t = t.replace('<application', add + feat + '    <application', 1)
t = re.sub(r'android:label="[^"]*"', 'android:label="Melody of Us"', t, count=1)
man.write_text(t)

# ---- 2. app module: minSdk 24
for name in ("build.gradle", "build.gradle.kts"):
    g = root / name
    if g.exists():
        s = g.read_text()
        s = re.sub(r'minSdk(?:Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = 24', s)
        g.write_text(s)

# ---- 3. force every plugin (library) module to compile against a new Android SDK
KTS = '''
// Melody of Us: some plugins still compile against an old Android SDK
subprojects {
    afterEvaluate {
        if (plugins.hasPlugin("com.android.library")) {
            extensions.configure<com.android.build.gradle.LibraryExtension> {
                compileSdk = 36
            }
        }
    }
}

'''
GROOVY = '''
// Melody of Us: some plugins still compile against an old Android SDK
subprojects {
    afterEvaluate { p ->
        if (p.plugins.hasPlugin("com.android.library")) {
            p.android { compileSdk 36 }
        }
    }
}

'''
for name, snippet in (("build.gradle.kts", KTS), ("build.gradle", GROOVY)):
    g = android / name
    if not g.exists():
        continue
    s = g.read_text()
    if "Melody of Us: some plugins" in s:
        continue
    m = re.search(r'subprojects\s*\{\s*project\.evaluationDependsOn', s)
    if m:
        s = s[:m.start()] + snippet.lstrip("\n") + s[m.start():]
    else:
        s = s + "\n" + snippet
    g.write_text(s)

print("android project patched")
