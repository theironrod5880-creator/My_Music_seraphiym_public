#!/bin/bash
# Manual build of My Music Seraphiym 1.9 (proven pipeline from 4.7-4.9).
# No gradlew. JDK 17, build-tools 34.0.0, debug keystore.
set -e
TC=~/workspace/android-toolchain
export PATH="$TC/jdk-17.0.21+9/bin:$PATH"
SDK="$TC/sdk"
BT="$SDK/build-tools/34.0.0"
AAPT2="$BT/aapt2"; D8="$BT/d8"; ZA="$BT/zipalign"; SIGN="$BT/apksigner"
JAVAC="$TC/jdk-17.0.21+9/bin/javac"
JAR="$TC/jdk-17.0.21+9/bin/jar"
ANDROID_JAR="$SDK/platforms/android-34/android.jar"
L=~/workspace/my-music-public
B=~/workspace/my-music-seraphiym-work/mm-public19-build
KS=~/workspace/briar/bryar-live-vault/my-app-vault-apk/build-manual/debug.keystore
OUT=~/workspace/your_files/my-music-seraphiym-1.9.apk
rm -rf "$B"; mkdir -p "$B/compiled" "$B/gen" "$B/classes" "$B/dex"
cd "$B"

# 1. Temp manifest: package + version + uses-sdk (temp copy only).
python3 - "$L/app/src/main/AndroidManifest.xml" > AndroidManifest.tmp.xml <<'PY'
import sys
src = open(sys.argv[1]).read()
src = src.replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
                  '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="app.seraphiym.mymusic.pub" android:versionCode="10" android:versionName="1.9">', 1)
src = src.replace('    <uses-permission android:name="android.permission.INTERNET" />',
                  '    <uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34" />\n    <uses-permission android:name="android.permission.INTERNET" />', 1)
src = src.replace('__FILEPROVIDER_AUTHORITY__', 'app.seraphiym.mymusic.pub.fileprovider')
assert 'android.intent.action.SEND' in src and 'SEND_MULTIPLE' in src and 'ShareFileProvider' in src
assert 'REQUEST_INSTALL_PACKAGES' not in src.replace('No REQUEST_INSTALL_PACKAGES','')
assert 'MANAGE_EXTERNAL_STORAGE' not in src and 'READ_EXTERNAL_STORAGE' not in src
print(src, end='')
PY
grep -E "package=|uses-sdk|versionName" AndroidManifest.tmp.xml

# 2. Compile resources, link base APK + R.java (assets included at link time).
"$AAPT2" compile --dir "$L/app/src/main/res" -o compiled/res.zip
"$AAPT2" link -o base.apk --manifest AndroidManifest.tmp.xml -I "$ANDROID_JAR" --java gen -A "$L/app/src/main/assets" compiled/res.zip
ls -l base.apk gen/app/seraphiym/mymusic/pub/R.java

# 3. Compile MainActivity + R.java, jar classes for d8.
"$JAVAC" -encoding UTF-8 -cp "$ANDROID_JAR" -d classes \
  "$L/app/src/main/java/app/seraphiym/studio/MainActivity.java" "$L/app/src/main/java/app/seraphiym/studio/ShareFileProvider.java" gen/app/seraphiym/mymusic/pub/R.java
(cd classes && "$JAR" cf ../app-classes.jar .)
ls -l app-classes.jar

# 4. Dex.
"$D8" --lib "$ANDROID_JAR" --output dex app-classes.jar
ls -l dex/classes.dex

# 5. Add dex to base APK.
cp base.apk app.unaligned.apk
(cd dex && zip -q ../app.unaligned.apk classes.dex)

# 6. Align + sign + verify.
"$ZA" -f 4 app.unaligned.apk app.aligned.apk
"$SIGN" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android --out "$OUT" app.aligned.apk
"$SIGN" verify --verbose --print-certs "$OUT"
ls -l "$OUT"
md5sum "$OUT"

# 7. Verify the packaged voice pack is v3 (md5 837a98a94d24b82f331fa5c693437698).
unzip -p "$OUT" assets/bryar-voice-pack.json | md5sum
unzip -p "$OUT" assets/bryar-voice-pack.json | python3 -c "import json,sys; d=json.load(sys.stdin); print('pack version:', d.get('version'), '| samples:', len(d.get('samples', {}))); assert d.get('version')=='v3' and len(d.get('samples', {}))==42"

# 8. Badging: version, share-receive, provider, permissions.
"$BT/aapt2" dump badging "$OUT" | tee "$L/badging-1.9.txt" | grep -E "^package:|^uses-permission:|^application-label:"
"$BT/aapt2" dump xmltree "$OUT" --file AndroidManifest.xml > "$B/manifest-xmltree.txt"
grep -E "SEND|ShareFileProvider|fileprovider|RECORD_AUDIO" "$B/manifest-xmltree.txt" | head -20
! grep -q "REQUEST_INSTALL_PACKAGES" "$B/manifest-xmltree.txt"
! grep -qE "MANAGE_EXTERNAL_STORAGE|READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE" "$B/manifest-xmltree.txt"
echo "BUILD 1.9 OK: $OUT"
