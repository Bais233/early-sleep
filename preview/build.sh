#!/usr/bin/env bash
set -euo pipefail
root="$(pwd)"
tmp="$(mktemp -d)/early_sleep"
flutter create --no-pub --platforms=android --org com.earlysleep --project-name early_sleep "$tmp"
dest="$tmp/android/app/src/main"
src=app/src/main
pkg=com/earlysleep/app
rm -rf "$dest/kotlin" "$dest/res"
mkdir -p "$dest/kotlin/$pkg/data"
cp -r "$src/res" "$dest/"
cp preview/AndroidManifest.xml "$dest/"
cp -r "$src/java/$pkg/"{alarm,notifications,service,EarlySleepApp.kt} "$dest/kotlin/$pkg/"
cp "$src/java/$pkg/data/SleepPrefs.kt" "$dest/kotlin/$pkg/data/"
cp preview/MainActivity.kt "$dest/kotlin/$pkg/"
cp -r lib pubspec.yaml pubspec.lock test "$tmp/"
cd "$tmp"
gradle=android/app/build.gradle.kts
sed -i -E 's/namespace = .*/namespace = "com.earlysleep.app"/;s/applicationId = .*/applicationId = "com.earlysleep.app.preview"/;s/minSdk = .*/minSdk = 28/' "$gradle"
cat >> "$gradle" <<'END'

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.datastore:datastore-preferences:1.1.2")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
}
END
flutter pub get
dart analyze lib test
flutter test --no-pub
flutter build apk --release --target-platform android-arm,android-arm64,android-x64
apk="$root/EarlySleep-2.0.0-preview.2.apk"
cp build/app/outputs/flutter-apk/app-release.apk "$apk"
tools="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
"$tools/apksigner" verify --verbose --min-sdk-version 28 "$apk"
"$tools/aapt" dump badging "$apk" > badging.txt
grep -F "sdkVersion:'28'" badging.txt
grep -F "package: name='com.earlysleep.app.preview'" badging.txt
unzip -Z1 "$apk" > paths.txt
for abi in armeabi-v7a arm64-v8a x86_64; do
  grep -Fx "lib/$abi/libapp.so" paths.txt
done
"$tools/aapt" dump resources "$apk" > resources.txt
for tone in starlight woodland; do
  grep -F ":raw/$tone:" resources.txt
done
python3 - "$apk" "$root/$src/res/raw" <<'PYTHON'
from pathlib import Path
from zipfile import ZipFile
import sys
with ZipFile(sys.argv[1]) as z:
    audio = [z.read(i) for i in z.infolist() if i.filename.endswith(".ogg") and not i.compress_type]
    for name in ("starlight", "woodland"):
        if (Path(sys.argv[2]) / (name + ".ogg")).read_bytes() not in audio:
            raise SystemExit("Missing or compressed audio: " + name)
PYTHON
sha256sum "$apk"
