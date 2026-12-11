#!/bin/bash
# Manual build of My Music Seraphiym 6.4 (proven pipeline from 4.7-4.9).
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
B=~/workspace/my-music-seraphiym-work/mm-public13-build
KS=~/workspace/briar/bryar-live-vault/my-app-vault-apk/build-manual/debug.keystore
OUT=~/workspace/your_files/my-music-seraphiym-public-1.3.apk
rm -rf "$B"; mkdir -p "$B/compiled" "$B/gen" "$B/classes" "$B/dex"
cd "$B"

# 1. Temp manifest: package + version + uses-sdk (temp copy only).
python3 - "$L/app/src/main/AndroidManifest.xml" > AndroidManifest.tmp.xml <<'PY'
import sys
src = open(sys.argv[1]).read()
src = src.replace('<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
                  '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="app.seraphiym.mymusic.pub" android:versionCode="4" android:versionName="1.3">', 1)
src = src.replace('    <uses-permission android:name="android.permission.INTERNET" />',
                  '    <uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34" />\n    <uses-permission android:name="android.permission.INTERNET" />', 1)
print(src, end='')
PY
grep -E "package=|uses-sdk|versionName" AndroidManifest.tmp.xml

# 2. Compile resources, link base APK + R.java (assets included at link time).
"$AAPT2" compile --dir "$L/app/src/main/res" -o compiled/res.zip
"$AAPT2" link -o base.apk --manifest AndroidManifest.tmp.xml -I "$ANDROID_JAR" --java gen -A "$L/app/src/main/assets" compiled/res.zip
ls -l base.apk gen/app/seraphiym/mymusic/pub/R.java

# 3. Compile MainActivity + R.java, jar classes for d8.
"$JAVAC" -encoding UTF-8 -cp "$ANDROID_JAR" -d classes \
  "$L/app/src/main/java/app/seraphiym/studio/MainActivity.java" gen/app/seraphiym/mymusic/pub/R.java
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
