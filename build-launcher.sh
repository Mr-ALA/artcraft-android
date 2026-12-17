# Build ArtCraft Launcher's Android APK and output to output/Artcraft-launcher.apk
#
# Usage:
#   ./build-launcher.sh              # release APK
#   PROFILE=dev ./build-launcher.sh  # dev APK (faster, unoptimized)
#   RELEASE_BUILD=3 ./build-launcher.sh  # 3rd Android release of this version

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="$HOME/.cargo/bin:/home/linuxbrew/.linuxbrew/bin:$PATH"
LAUNCHER_DIR="$SCRIPT_DIR/launcher/apps/artcraft-launcher-android"
OUT_DIR="$SCRIPT_DIR/output"
DIST_DIR="$SCRIPT_DIR/dist-apk"
OUT_APK="$OUT_DIR/Artcraft-launcher.apk"
DIST_APK="$DIST_DIR/Artcraft-launcher.apk"

# Bootstrap SDK/NDK/JDK and persistent release keystore if missing
ROOT="$SCRIPT_DIR"
APP="launcher"
TITLE="ArtCraft Launcher"
MODE="${PROFILE:-release}"
source "$SCRIPT_DIR/lib/toolchain.sh"
source "$SCRIPT_DIR/lib/signing.sh"
if [[ ! -d "${ANDROID_HOME:-$SCRIPT_DIR/android-sdk}/platforms/android-34" ]] || [[ ! -d "${ANDROID_HOME:-$SCRIPT_DIR/android-sdk}/build-tools/34.0.0" ]] || ! find_android_ndk >/dev/null 2>&1; then
    if [[ -d "$SCRIPT_DIR/android-sdk/cmdline-tools/latest/bin" ]]; then
        JAVA_HOME="${JAVA_HOME:-$(find_gradle_jdk || bootstrap_gradle_jdk)}"
        export JAVA_HOME
        mkdir -p "$SCRIPT_DIR/android-sdk/licenses"
        printf 'y\ny\ny\ny\ny\ny\ny\n' | "$SCRIPT_DIR/android-sdk/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SCRIPT_DIR/android-sdk" --licenses >/dev/null 2>&1 || true
        if [[ ! -d "$SCRIPT_DIR/android-sdk/build-tools/34.0.0" ]]; then
            "$SCRIPT_DIR/android-sdk/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SCRIPT_DIR/android-sdk" "build-tools;34.0.0"
        fi
        if ! find_android_ndk >/dev/null 2>&1; then
            echo "==> Installing NDK 27.2.12479018 into $HOME/android-ndk-root (native Linux FS for speed)..."
            mkdir -p "$HOME/android-ndk-root"
            "$SCRIPT_DIR/android-sdk/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$HOME/android-ndk-root" "ndk;27.2.12479018"
        fi
    else
        init_toolchain
    fi
fi
prepare_signing_key
export ANDROID_HOME="${ANDROID_HOME:-$SCRIPT_DIR/android-sdk}"
export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-$(find_android_ndk)}"
export JAVA_HOME="${JAVA_HOME:-$(find_gradle_jdk || bootstrap_gradle_jdk)}"
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-4}"

# Run the launcher's build script
cd "$LAUNCHER_DIR"
PROFILE="${PROFILE:-release}" RELEASE_BUILD="${RELEASE_BUILD:-0}" ./build.sh

# Find the built APK
VERSION=$(grep '^version' "$SCRIPT_DIR/launcher/Cargo.toml" | head -1 | sed -E 's/.*"([^"]+)".*/\1/')
RELEASE_BUILD="${RELEASE_BUILD:-0}"
if [[ "$RELEASE_BUILD" -gt 0 ]]; then
    APK_VERSION="${VERSION}-${RELEASE_BUILD}"
else
    APK_VERSION="${VERSION}"
fi

BUILT_APK="$SCRIPT_DIR/launcher/target/android/artcraft-launcher-${APK_VERSION}-arm64-v8a.apk"

if [[ ! -f "$BUILT_APK" ]]; then
    echo "error: built APK not found at $BUILT_APK" >&2
    exit 1
fi

# Copy to output and dist-apk folders as Artcraft-launcher.apk
mkdir -p "$OUT_DIR" "$DIST_DIR"
cp "$BUILT_APK" "$OUT_APK"
cp "$BUILT_APK" "$DIST_APK"

echo "✓ APK ready: $OUT_APK (and $DIST_APK)"
sha256sum "$OUT_APK"