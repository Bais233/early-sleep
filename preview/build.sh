#!/usr/bin/env bash
set -euo pipefail
root="$(pwd)"
tmp="$(mktemp -d)/early_sleep"
flutter create --no-pub --platforms=android --org com.earlysleep --project-name early_sleep "$tmp"
dest="$tmp/android/app/src/main"
src=app/src/main
pkg=com/earlysleep/app
rm -rf "$dest/kotlin" "$dest/res"
mkdir -p "$dest/kotlin/$pkg/ui" "$dest/kotlin/$pkg/data"
cp -r "$src/res" "$dest/"
cp preview/AndroidManifest.xml "$dest/"
cp -r "$src/java/$pkg/"{alarm,notifications,service,EarlySleepApp.kt} "$dest/kotlin/$pkg/"
cp "$src/java/$pkg/data/SleepPrefs.kt" "$dest/kotlin/$pkg/data/"
cp preview/MainActivity.kt "$dest/kotlin/$pkg/"
cp preview/ReminderActivity.kt "$dest/kotlin/$pkg/ui/"
cp -r lib pubspec.yaml "$tmp/"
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
dart analyze lib --no-fatal-warnings
flutter build apk --release --target-platform android-arm,android-arm64
apk="$root/EarlySleep-Prism-Android9.apk"
cp build/app/outputs/flutter-apk/app-release.apk "$apk"
tools="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
"$tools/apksigner" verify --verbose --min-sdk-version 28 "$apk"
"$tools/aapt" dump badging "$apk" > badging.txt
grep -F "sdkVersion:'28'" badging.txt
grep -F "package: name='com.earlysleep.app.preview'" badging.txt
unzip -Z1 "$apk" > paths.txt
for abi in armeabi-v7a arm64-v8a; do
  grep -Fx "lib/$abi/libapp.so" paths.txt
done
sha256sum "$apk"
