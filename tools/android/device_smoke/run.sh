#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Build and run the Android device smoke APK on a connected device.
#
#   adb devices                     # one device must be authorized
#   tools/android/device_smoke/run.sh
#   tools/android/device_smoke/run.sh --bench
#
# The APK contains a file-backed content:// provider, APK assets, and a native
# shared library built from the Sinter project in ./sinter.  The Java host
# passes the JavaVM/Context through the real JNI entry point; the Sinter code
# exercises AAssetManager, SAF, eventfd, timerfd, liblog, and mbedTLS CA
# verification.  --bench runs the thread-backend task/thread cost curve
# instead of the smoke checks.
set -eu

ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
HERE="$ROOT/tools/android/device_smoke"
NDK=${ANDROID_NDK_HOME:-}
if [ -z "$NDK" ] && [ -d "$HOME/Android/Sdk/ndk" ]; then
    NDK="$HOME/Android/Sdk/ndk/$(ls -1 "$HOME/Android/Sdk/ndk" | sort -V | tail -n 1)"
fi
SDK=${ANDROID_HOME:-$HOME/Android/Sdk}
PLATFORM=${ANDROID_PLATFORM:-android-34}
ANDROID_JAR="$SDK/platforms/$PLATFORM/android.jar"
BT=$(ls -1 "$SDK/build-tools" | sort -V | tail -n 1)
BT="$SDK/build-tools/$BT"
ADB=${ADB:-adb}
ABI=${ANDROID_ABI:-arm64-v8a}
BENCH=0
LIMIT=0
for arg in "$@"; do
    case "$arg" in
        --bench) BENCH=1 ;;
        --limit-test) LIMIT=1 ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "error: unknown argument: $arg" >&2; exit 2 ;;
    esac
done

for f in "$ANDROID_JAR" "$BT/aapt2" "$BT/d8" "$BT/zipalign" "$BT/apksigner"; do
    [ -e "$f" ] || { echo "error: missing Android SDK file: $f" >&2; exit 1; }
done
[ -n "$NDK" ] || { echo "error: Android NDK not found" >&2; exit 1; }

if ! "$ADB" get-state >/dev/null 2>&1; then
    echo "error: no connected adb device (run: adb devices)" >&2
    exit 1
fi

WORK="$HERE/build"
rm -rf "$WORK"
mkdir -p "$WORK"/classes "$WORK"/dex "$WORK"/apk/lib/"$ABI"

echo "== build native $ABI =="
rm -rf "$HERE/sinter/build/android/$ABI"
SINTER_BIN=${SINTER_BIN:-$ROOT/src/sinter/build/cmake/sinter} \
ANDROID_NDK_HOME="$NDK" \
    "$ROOT/tools/android/build.sh" --project "$HERE/sinter" --abi "$ABI" --build >"$WORK/native.log" 2>&1 || {
        tail -40 "$WORK/native.log" >&2
        exit 1
    }
NATIVE=$(find "$HERE/sinter/build/android/$ABI/build" -maxdepth 1 -name 'libsintersmoke.so' | head -n 1)
[ -n "$NATIVE" ] || { echo "error: native library not found" >&2; exit 1; }
cp "$NATIVE" "$WORK/apk/lib/$ABI/libsintersmoke.so"

echo "== compile Java =="
find "$HERE/app/src" -name '*.java' > "$WORK/sources.txt"
javac -source 8 -target 8 -bootclasspath "$ANDROID_JAR" \
    -d "$WORK/classes" @"$WORK/sources.txt" >"$WORK/javac.log" 2>&1 || {
        cat "$WORK/javac.log" >&2
        exit 1
    }
find "$WORK/classes" -name '*.class' > "$WORK/classes.txt"
"$BT/d8" --lib "$ANDROID_JAR" --min-api 24 --output "$WORK/dex" @"$WORK/classes.txt" \
    >"$WORK/d8.log" 2>&1 || { cat "$WORK/d8.log" >&2; exit 1; }
cp "$WORK/dex/classes.dex" "$WORK/apk/classes.dex"

echo "== package APK =="
"$BT/aapt2" link -o "$WORK/unsigned.apk" -I "$ANDROID_JAR" \
    --manifest "$HERE/app/AndroidManifest.xml" \
    -A "$HERE/app/assets" \
    --min-sdk-version 24 --target-sdk-version 34
(
    cd "$WORK/apk"
    zip -q -r "$WORK/unsigned.apk" classes.dex lib
)
"$BT/zipalign" -f -p 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
KS=${ANDROID_DEBUG_KEYSTORE:-$HOME/.android/debug.keystore}
if [ ! -f "$KS" ]; then
    mkdir -p "$(dirname "$KS")"
    keytool -genkeypair -keystore "$KS" -storepass android -keypass android \
        -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
        -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
    --ks-key-alias androiddebugkey --out "$WORK/smoke.apk" "$WORK/aligned.apk"
"$BT/apksigner" verify "$WORK/smoke.apk" >/dev/null

echo "== install =="
"$ADB" install -r -t "$WORK/smoke.apk" >"$WORK/install.log" 2>&1 || {
    cat "$WORK/install.log" >&2
    exit 1
}
"$ADB" shell am force-stop com.example.sintersmoke
"$ADB" logcat -c || true

if [ "$LIMIT" = 1 ]; then
    echo "== thread limit abort test =="
    "$ADB" shell am start -W -n com.example.sintersmoke/.MainActivity \
        --ez limit true --ei threadLimit "${SINTER_THREAD_LIMIT:-16}" \
        >"$WORK/start.log" 2>&1 || true
    sleep 4
    "$ADB" logcat -d >"$WORK/limit.log" 2>&1 || true
    if grep -q "error\\[E_ANDROID_ASYNC_THREADS\\]" "$WORK/limit.log"; then
        grep -m1 "E_ANDROID_ASYNC_THREADS" "$WORK/limit.log" || true
        echo "SINTER_ANDROID_DEVICE_THREAD_LIMIT status=ok"
        exit 0
    fi
    echo "SINTER_ANDROID_DEVICE_THREAD_LIMIT status=fail (diagnostic not found)" >&2
    exit 1
fi

if [ "$BENCH" = 1 ]; then
    echo "== run thread cost bench =="
    "$ADB" shell am start -W -n com.example.sintersmoke/.MainActivity \
        --ez bench true >"$WORK/start.log" 2>&1 || true
    RESULT_FILE=files/bench-result.txt
else
    echo "== run device smoke =="
    "$ADB" shell am start -W -n com.example.sintersmoke/.MainActivity \
        >"$WORK/start.log" 2>&1 || true
    RESULT_FILE=files/smoke-result.txt
fi

RESULT=""
i=0
while [ "$i" -lt 45 ]; do
    RESULT=$("$ADB" shell run-as com.example.sintersmoke cat "$RESULT_FILE" 2>/dev/null | tr -d '\r' || true)
    case "$RESULT" in
        OK*|FAIL*|BENCH*) break ;;
    esac
    sleep 1
    i=$((i + 1))
done

echo "== logcat =="
"$ADB" logcat -d -s SinterSmoke:I '*:S' || true

if [ "$BENCH" = 1 ]; then
    case "$RESULT" in
        BENCH*)
            echo "$RESULT"
            echo "SINTER_ANDROID_DEVICE_BENCH status=ok"
            exit 0
            ;;
        *) echo "SINTER_ANDROID_DEVICE_BENCH status=fail result=$RESULT" >&2; exit 1 ;;
    esac
fi

case "$RESULT" in
    OK)
        echo "SINTER_ANDROID_DEVICE_SMOKE status=ok"
        exit 0
        ;;
    *)
        echo "SINTER_ANDROID_DEVICE_SMOKE status=fail result=$RESULT" >&2
        exit 1
        ;;
esac
