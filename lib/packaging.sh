#!/usr/bin/env bash
# Asset embedding, native compilation, and Gradle packaging for ArtCraft Android.
# Extracted from lib/build-common.sh as part of modularization (issue #73).

embed_craft_assets() {
    # Craft fonts
    local craft_fonts_dir="$ROOT/source/craft-fonts"
    if [[ -f "$craft_fonts_dir/fonts/manifest.txt" ]]; then
        echo "Reusing the craft-fonts checkout in $craft_fonts_dir"
    elif [[ -e "$craft_fonts_dir" ]]; then
        if [[ -d "$craft_fonts_dir" && -z "$(ls -A "$craft_fonts_dir" 2>/dev/null)" ]]; then
            rmdir "$craft_fonts_dir" 2>/dev/null || true
        fi
        if [[ -e "$craft_fonts_dir" ]]; then
            echo "The craft-fonts checkout at $craft_fonts_dir has no fonts/manifest.txt; leaving it alone." >&2
        fi
    fi
    if [[ ! -e "$craft_fonts_dir" ]]; then
        echo "Fetching craft-fonts (the shared faces the apps embed)..."
        git clone --depth 1 https://github.com/storytold/craft-fonts.git "$craft_fonts_dir" || {
            echo "Could not fetch craft-fonts; the apps will build without the shared faces." >&2
        }
    fi
    if [[ -f "$craft_fonts_dir/fonts/manifest.txt" ]]; then
        export CRAFT_FONTS_DIR="$craft_fonts_dir"
        echo "  -> embedding the craft-fonts faces ($(grep -cve '^#' -e '^$' "$craft_fonts_dir/fonts/manifest.txt") of them)"
    fi

    # Craft i18n
    local craft_i18n_dir="$ROOT/source/craft-i18n"
    if [[ -d "$craft_i18n_dir/locales" ]]; then
        echo "Reusing the craft-i18n checkout in $craft_i18n_dir"
    elif [[ -e "$craft_i18n_dir" ]]; then
        if [[ -d "$craft_i18n_dir" && -z "$(ls -A "$craft_i18n_dir" 2>/dev/null)" ]]; then
            rmdir "$craft_i18n_dir" 2>/dev/null || true
        fi
        if [[ -e "$craft_i18n_dir" ]]; then
            echo "The craft-i18n checkout at $craft_i18n_dir has no locales/; leaving it alone." >&2
        fi
    fi
    if [[ ! -e "$craft_i18n_dir" ]]; then
        echo "Fetching craft-i18n (the shared translations the apps embed)..."
        git clone --depth 1 https://github.com/storytold/craft-i18n.git "$craft_i18n_dir" || {
            echo "Could not fetch craft-i18n; the apps will build without the shared translations." >&2
        }
    fi
    if [[ -d "$craft_i18n_dir/locales" ]]; then
        export CRAFT_I18N_DIR="$craft_i18n_dir"
        echo "  -> embedding the craft-i18n catalogs"
    fi
    # Stage ArtCraft Android Arabic catalogs for DeckCraft and AniCraft before RLI..PDI sanitization.
    if [[ -d "$craft_i18n_dir/locales/ar" ]]; then
        if [[ -f "$ROOT/data/i18n/deckcraft-ar.tsv" ]]; then
            cp -f "$ROOT/data/i18n/deckcraft-ar.tsv" "$craft_i18n_dir/locales/ar/deckcraft.tsv"
            echo "  -> staged DeckCraft Arabic catalog (deckcraft.tsv)"
        fi
        if [[ -f "$ROOT/data/i18n/anicraft-ar.tsv" ]]; then
            cp -f "$ROOT/data/i18n/anicraft-ar.tsv" "$craft_i18n_dir/locales/ar/anicraft.tsv"
            echo "  -> staged AniCraft Arabic catalog (anicraft.tsv)"
        fi
        # Merge ArtCraft Android Arabic override TSVs (data/i18n/overrides/*.tsv) onto upstream craft-i18n catalogs.
        if [[ -d "$ROOT/data/i18n/overrides" ]]; then
            python3 - "$craft_i18n_dir/locales/ar" "$ROOT/data/i18n/overrides" <<'PY'
import pathlib, sys

ar_dir = pathlib.Path(sys.argv[1])
ov_dir = pathlib.Path(sys.argv[2])
total_applied = 0
files_patched = 0
for ov_file in sorted(ov_dir.glob("*.tsv")):
    target = ar_dir / ov_file.name
    overrides = {}
    for line in ov_file.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        overrides[(parts[0], parts[1])] = "\t".join(parts[2:])
    if not overrides:
        continue
    if not target.is_file():
        target.write_text(ov_file.read_text(encoding="utf-8"), encoding="utf-8")
        files_patched += 1
        total_applied += len(overrides)
        continue
    out_lines = []
    seen = set()
    applied = 0
    for line in target.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            out_lines.append(line)
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            out_lines.append(line)
            continue
        k = (parts[0], parts[1])
        if k in overrides:
            out_lines.append(f"{parts[0]}\t{parts[1]}\t{overrides[k]}")
            seen.add(k)
            applied += 1
        else:
            out_lines.append(line)
    for k, val in overrides.items():
        if k not in seen:
            out_lines.append(f"{k[0]}\t{k[1]}\t{val}")
            applied += 1
    target.write_text("\n".join(out_lines) + "\n", encoding="utf-8")
    files_patched += 1
    total_applied += applied
if files_patched:
    print(f"  -> applied {total_applied} Arabic catalog override(s) across {files_patched} file(s)")
PY
        fi
    fi
    # Wrap Arabic catalog values in Unicode RLI..PDI (U+2067..U+2069) so Arabic sentences,
    # punctuation, and mixed Arabic+English runs render with RTL paragraph direction inside
    # the familiar LTR UI layout (storytold/egui epaint keeps zero-width BiDi controls).
    if [[ -d "$craft_i18n_dir/locales/ar" ]]; then
        python3 - "$craft_i18n_dir/locales/ar" <<'PY'
import pathlib, re, sys

RLI, PDI = "\u2067", "\u2069"
AR_RE = re.compile(r"[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]")
PURE_TECH_KEY_RE = re.compile(
    r"^(?:H\.26[45](?:\s*\(HEVC\))?|HEVC|AV1|VP[89]|"
    r"(?:Apple\s+)?ProRes(?:\s+(?:422|4444)(?:\s+(?:HQ|LT|Proxy|XQ))?)?|"
    r"(?:Avid\s+)?DNxH[DR](?:\s+(?:LB|SQ|HQ|HQX|444))?|"
    r"Avid\s+Log\s+Exchange|"
    r"MXF\s+OP(?:-Atom|1a)(?:\s+[A-Za-z0-9.()\- ]{1,24})?|"
    r"FLAC|WAV|AIFF|ALAC|MP[34]|MOV|MKV|WebM|AAC|Opus|PCM|OGG|"
    r"BMP|DPX|EXR|PNG|JPEG|JPG|TIFF|WebP|AVIF|JXL|HEIF|HEIC|GIF|SVG|PDF|PSD|RAW|DNG|"
    r"EDL|AAF|OMF|XML|FCPXML|OTIO|SRT|ASS|WebVTT(?:\s*\(\.vtt\))?|VTT|"
    r"Parade(?:\s*\((?:RGB|\{kind\})\))?|"
    r"Vectorscope(?:\s+(?:HLS|YUV|\+\s*Waveform\s+YC|\(YUV\)))?|"
    r"Waveform\s*\(RGB\)|"
    r"HDR|HDR10|HLG|LUT|YUV|RGB|RGBA|CMYK|sRGB|ACES|OCIO|CBR|VBR|CRF)(?:…|\.\.\.)?$"
)

TECH_TRANSLIT_MAP = [
    ("Discord", ("الديسكورد", "ديسكورد")),
    ("GitHub", ("جيثب",)),
    ("FCPXML", ("فكبكسمل",)),
    ("DirectX", ("دايركت اكس",)),
    ("BMP", ("بي إم بي",)),
    ("kbps", ("كيلو بايت في الثانية",)),
]

def sanitize_ar_value(key: str, val: str) -> str:
    if PURE_TECH_KEY_RE.match(key):
        return key
    for en_tok, bad_forms in TECH_TRANSLIT_MAP:
        if en_tok in key:
            for bad in bad_forms:
                val = val.replace(bad, en_tok)
    return val

def isolate_value(val: str) -> str:
    if not AR_RE.search(val):
        return val
    # Handle escaped \n inside TSV values so each paragraph gets its own RTL isolate.
    parts = val.split("\\n")
    out = []
    for part in parts:
        if AR_RE.search(part) and not (part.startswith(RLI) and part.endswith(PDI)):
            out.append(f"{RLI}{part}{PDI}")
        else:
            out.append(part)
    return "\\n".join(out)

ar_dir = pathlib.Path(sys.argv[1])
touched = 0
for tsv in sorted(ar_dir.glob("*.tsv")):
    lines = tsv.read_text(encoding="utf-8").splitlines()
    new_lines = []
    changed = False
    for line in lines:
        if not line or line.startswith("#"):
            new_lines.append(line)
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            new_lines.append(line)
            continue
        ctx, key, val = parts[0], parts[1], "\t".join(parts[2:])
        cleaned = sanitize_ar_value(key, val)
        wrapped = cleaned if PURE_TECH_KEY_RE.match(key) else isolate_value(cleaned)
        if wrapped != val:
            changed = True
            new_lines.append(f"{ctx}\t{key}\t{wrapped}")
        else:
            new_lines.append(line)
    if changed:
        tsv.write_text("\n".join(new_lines) + "\n", encoding="utf-8")
        touched += 1
print(f"  -> applied RTL text isolates (RLI..PDI) to {touched} Arabic catalog file(s)")
PY
    fi
    if [[ ( "$APP" == "filmcraft" || "$APP" == "effectcraft" ) && -d "$ROOT/$SRC/crates/ui-egui/src/i18n" ]]; then
        local ar_out="$ROOT/$SRC/crates/ui-egui/src/i18n/ar.tsv"
        python3 - "$ar_out" "$APP" \
            "$craft_i18n_dir/locales/ar/common.tsv" \
            "$craft_i18n_dir/locales/ar/${APP}.tsv" \
            "$ROOT/data/i18n/${APP}-ar-extra.tsv" <<'PY'
import pathlib, re, sys

RLI, PDI = "\u2067", "\u2069"
AR_RE = re.compile(r"[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]")

def isolate_value(val: str) -> str:
    if not AR_RE.search(val):
        return val
    parts = val.split("\\n")
    out = []
    for part in parts:
        if AR_RE.search(part) and not (part.startswith(RLI) and part.endswith(PDI)):
            out.append(f"{RLI}{part}{PDI}")
        else:
            out.append(part)
    return "\\n".join(out)

out_path = pathlib.Path(sys.argv[1])
app_name = sys.argv[2]
sources = [pathlib.Path(p) for p in sys.argv[3:]]
entries = {}
loaded = []
for src in sources:
    if not src.is_file():
        continue
    loaded.append(src.name)
    for line in src.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        ctx, key, val = parts[0], parts[1], "\t".join(parts[2:])
        if key:
            entries[(ctx, key)] = isolate_value(val)

lines = [
    f"# Merged Arabic (ar) catalog for {app_name}.",
    "# Sources: " + (", ".join(loaded) if loaded else "none"),
]
for (ctx, key), val in sorted(entries.items(), key=lambda kv: (kv[0][0], kv[0][1])):
    lines.append(f"{ctx}\t{key}\t{val}")
out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"  -> built merged Arabic UI catalog ({len(entries)} entries from {', '.join(loaded) or 'none'}) -> {out_path}")
PY
    fi

    # LightCraft JSON Arabic catalogs (embedded by build.rs and i18n.rs)
    if [[ "$APP" == "lightcraft" && -d "$ROOT/$SRC/crates/ui-egui/locales" ]]; then
        if [[ -f "$ROOT/data/i18n/lightcraft-ar.json" ]]; then
            cp -f "$ROOT/data/i18n/lightcraft-ar.json" "$ROOT/$SRC/crates/ui-egui/locales/ar.json"
            echo "  -> embedded LightCraft Arabic catalog (ar.json)"
        fi
        if [[ -f "$ROOT/data/i18n/lightcraft-ar-formats.json" ]]; then
            cp -f "$ROOT/data/i18n/lightcraft-ar-formats.json" "$ROOT/$SRC/crates/ui-egui/locales/ar-formats.json"
            echo "  -> embedded LightCraft Arabic format catalog (ar-formats.json)"
        fi
    fi

    # GridCraft Rust Arabic catalog module
    if [[ "$APP" == "gridcraft" && -d "$ROOT/$SRC/crates/ui-egui/src/i18n" ]]; then
        if [[ -f "$ROOT/data/i18n/gridcraft-ar.rs" ]]; then
            cp -f "$ROOT/data/i18n/gridcraft-ar.rs" "$ROOT/$SRC/crates/ui-egui/src/i18n/ar.rs"
            echo "  -> embedded GridCraft Arabic catalog (ar.rs)"
        fi
    fi

    # SoundCraft Rust Arabic locale module
    if [[ "$APP" == "soundcraft" && -d "$ROOT/$SRC/crates/ui-egui/locales" ]]; then
        if [[ -f "$ROOT/data/i18n/soundcraft-ar.rs" ]]; then
            mkdir -p "$ROOT/$SRC/crates/ui-egui/locales/ar"
            cp -f "$ROOT/data/i18n/soundcraft-ar.rs" "$ROOT/$SRC/crates/ui-egui/locales/ar/mod.rs"
            echo "  -> embedded SoundCraft Arabic catalog (locales/ar/mod.rs)"
        fi
    fi

    # PdfCraft OCR models
    if [[ "$APP" == "pdfcraft" ]]; then
        local models_dir="$ROOT/$SRC/assets/models"
        if [[ ! -f "$models_dir/text-detection.onnx" || ! -f "$models_dir/text-recognition.onnx" ]]; then
            echo "Fetching OCR models for PdfCraft..."
            mkdir -p "$models_dir"
            curl -sSL "https://ocrs-models.s3-accelerate.amazonaws.com/text-detection.onnx" -o "$models_dir/text-detection.onnx" || true
            curl -sSL "https://ocrs-models.s3-accelerate.amazonaws.com/text-recognition.onnx" -o "$models_dir/text-recognition.onnx" || true
        fi
        if [[ -f "$models_dir/text-detection.onnx" && -f "$models_dir/text-recognition.onnx" ]]; then
            echo "  -> packaging OCR models for PdfCraft"
        fi
    fi

    # Contributor credits
    if [[ -f "$ROOT/data/contributors/$APP.json" && -d "$ROOT/$SRC/contributors" ]]; then
        echo "  -> embedding refreshed contributor snapshot from data/contributors/$APP.json"
        cp "$ROOT/data/contributors/$APP.json" "$ROOT/$SRC/contributors/contributors.json"
    fi
}

build_native_library() {
    # Generate AndroidManifest.xml, themes.xml and Gradle project
    echo "  -> generating AndroidManifest.xml, the theme resource and the Gradle project"
    python3 "$ROOT/lib/android_project.py" "$ROOT" "$ANDROID_DIR" "$APP" "$APP_VERSION"

    # shellcheck source=/dev/null
    source "$ANDROID_DIR/.artcraft-gradle.properties"

    echo "  -> pre-fetching Cargo dependencies"
    cargo fetch --manifest-path "$ANDROID_DIR/Cargo.toml" || true

    echo "  -> patching wgpu for Adreno Vulkan swapchain support across the suite"
    python3 "$ROOT/lib/cargo_patches.py" patch-wgpu-registry "${CARGO_HOME:-}" "$APP"

    # craft-platform compiles its Wayland/X11 clipboard backend on every Unix target, Android
    # included, and that backend needs the Linux-only wl_clipboard_rs crate. Route Android to
    # the no-op backend (the real clipboard goes through the patched egui-winit JNI bridge).
    python3 "$ROOT/lib/cargo_patches.py" patch-craft-libs

    if [[ "$MODE" == "release" ]]; then
        local var_sha="${APP_UPPER}_BUILD_SHA"
        if [[ -z "${!var_sha:-}" && -d "$ROOT/$SRC/.git" ]]; then
            local app_commit_sha
            app_commit_sha="$(git -C "$ROOT/$SRC" rev-parse HEAD 2>/dev/null || true)"
            if [[ -n "$app_commit_sha" ]]; then
                export "${APP_UPPER}_BUILD_SHA"="$app_commit_sha"
                export "${APP_UPPER}_BUILD_DATE"="$(date -u +%Y-%m-%d)"
                export BUILD_SHA="$app_commit_sha"
                export BUILD_DATE="$(date -u +%Y-%m-%d)"
            fi
        fi
    fi

    export RUST_FONTCONFIG_DLOPEN=1
    echo "  -> building the native library with cargo-ndk (arm64-v8a, API $MIN_SDK)"
    rm -rf "$ANDROID_DIR/jniLibs"

    # For apps using path dependencies from workspace root
    local ndk_jobs=""
    if [[ "$APP" == "solidcraft" ]]; then
        export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-1}"
        export CARGO_BUILD_PIPELINING=false
        ndk_jobs="-j ${CARGO_BUILD_JOBS}"
    else
        export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-4}"
        ndk_jobs="-j ${CARGO_BUILD_JOBS}"
    fi

    if [[ "$APP" == "solidcraft" || "$APP" == "pcbcraft" || "$APP" == "fieldcraft" || "$APP" == "ferrite" || "$APP" == "papercraft" || "$APP" == "pixelcraft" || "$APP" == "clothcraft" ]]; then
        local ndk_package="$APP-android"
        local ndk_manifest="$ROOT/$SRC/Cargo.toml"
        if [[ "$MODE" == "release" ]]; then
            if ! cargo ndk -t arm64-v8a -P "$MIN_SDK" -o "$ANDROID_DIR/jniLibs" --manifest-path "$ndk_manifest" build --release $ndk_jobs -p "$ndk_package" 2>&1 | tee "$ROOT/$LOG"; then
                fail "Release native build failed. Log: $ROOT/$LOG"
            fi
        else
            if ! cargo ndk -t arm64-v8a -P "$MIN_SDK" -o "$ANDROID_DIR/jniLibs" --manifest-path "$ndk_manifest" build $ndk_jobs -p "$ndk_package" 2>&1 | tee "$ROOT/$LOG"; then
                fail "Debug native build failed. Log: $ROOT/$LOG"
            fi
        fi
    else
        if [[ "$MODE" == "release" ]]; then
            if ! cargo ndk -t arm64-v8a -P "$MIN_SDK" -o "$ANDROID_DIR/jniLibs" build --release $ndk_jobs 2>&1 | tee "$ROOT/$LOG"; then
                fail "Release native build failed. Log: $ROOT/$LOG"
            fi
        else
            if ! cargo ndk -t arm64-v8a -P "$MIN_SDK" -o "$ANDROID_DIR/jniLibs" build $ndk_jobs 2>&1 | tee "$ROOT/$LOG"; then
                fail "Debug native build failed. Log: $ROOT/$LOG"
            fi
        fi
    fi

    # Bundle libc++_shared.so if needed
    local needs_libcxx
    needs_libcxx="$(find "$ANDROID_DIR/jniLibs" -name "*.so" -exec readelf -d {} + 2>/dev/null | grep 'Shared library: \[libc++_shared\.so\]' || true)"
    if [[ -n "$needs_libcxx" ]]; then
        echo "  -> bundling libc++_shared.so from NDK..."
        local libcxx="$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"
        if [[ -f "$libcxx" ]]; then
            mkdir -p "$ANDROID_DIR/jniLibs/arm64-v8a"
            cp -f "$libcxx" "$ANDROID_DIR/jniLibs/arm64-v8a/libc++_shared.so"
        else
            echo "  -> WARNING: the NDK has no libc++_shared.so; the app will not start" >&2
        fi
    fi
}

package_and_sign_apk() {
    local gradle_jdk
    gradle_jdk="$(find_gradle_jdk || true)"
    if [[ -z "$gradle_jdk" ]]; then
        echo "  -> no JDK 17-23 found; downloading Temurin JDK 21 into .cache/jdk"
        gradle_jdk="$(bootstrap_gradle_jdk)"
    fi
    echo "  -> Gradle JDK: $gradle_jdk"

    local gradle_task gradle_variant final_apk apk_ver="$APP_VERSION"
    if [[ "${RELEASE_BUILD:-0}" -gt 0 ]]; then
        if [[ "$APP_VERSION" =~ ^(.*)-android\.([0-9]+)$ ]]; then
            apk_ver="${BASH_REMATCH[1]}-android.$(( ${BASH_REMATCH[2]} + RELEASE_BUILD ))"
        elif [[ "$APP_VERSION" == *-android ]]; then
            apk_ver="${APP_VERSION}.${RELEASE_BUILD}"
        else
            apk_ver="${APP_VERSION}-android.${RELEASE_BUILD}"
        fi
    fi
    local skip_signing="${ARTCRAFT_SKIP_SIGNING:-0}"
    if [[ "$MODE" == "release" ]]; then
        gradle_task="assembleRelease"
        gradle_variant="release"
        if [[ "$skip_signing" == "1" ]]; then
            final_apk="$ROOT/output/$APP-${apk_ver}-unsigned.apk"
        else
            final_apk="$ROOT/output/$APP-${apk_ver}.apk"
        fi
    else
        gradle_task="assembleDebug"
        gradle_variant="debug"
        if [[ "$skip_signing" == "1" ]]; then
            final_apk="$ROOT/output/$APP-${apk_ver}-debug-unsigned.apk"
        else
            final_apk="$ROOT/output/$APP-${apk_ver}-debug.apk"
        fi
    fi

    if [[ "$skip_signing" == "1" ]]; then
        echo "  -> packaging unsigned APK with Gradle ($gradle_task)"
    else
        echo "  -> packaging and signing with Gradle ($gradle_task)"
    fi
    local gradle_status=0
    local gradle_attempt=1
    while (( gradle_attempt <= 5 )); do
        gradle_status=0
        (
            cd "$ANDROID_DIR/android" && \
            JAVA_HOME="$gradle_jdk" \
            ARTCRAFT_SKIP_SIGNING="$skip_signing" \
            ARTCRAFT_KEYSTORE="$KEY" \
            ARTCRAFT_KEYSTORE_PASSWORD="$KEY_PASSWORD" \
            ARTCRAFT_KEY_ALIAS="$KEY_ALIAS" \
            ARTCRAFT_KEY_PASSWORD="$KEY_PASSWORD" \
            ./gradlew --console=plain "$gradle_task"
        ) 2>&1 | tee -a "$ROOT/$LOG" || gradle_status="${PIPESTATUS[0]}"
        if [[ "$gradle_status" -eq 0 ]]; then
            break
        fi
        if (( gradle_attempt < 5 )); then
            echo "  -> Gradle $gradle_task failed (attempt $gradle_attempt/5, exit $gradle_status); retrying in 30s (transient Maven Central 429/network error)..." | tee -a "$ROOT/$LOG"
            sleep 30
        fi
        gradle_attempt=$((gradle_attempt + 1))
    done
    if [[ "$gradle_status" -ne 0 ]]; then
        fail "Gradle $gradle_task failed (exit $gradle_status). Log: $ROOT/$LOG"
    fi

    local apk_dir="$ANDROID_DIR/android/build/outputs/apk/$gradle_variant"
    local built_apk
    if [[ "$skip_signing" == "1" ]]; then
        built_apk="$(find "$apk_dir" -maxdepth 1 -type f -name '*-unsigned.apk' 2>/dev/null | head -n1)"
        [[ -n "$built_apk" && -f "$built_apk" ]] || built_apk="$(find "$apk_dir" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | head -n1)"
    else
        built_apk="$(find "$apk_dir" -maxdepth 1 -type f -name '*.apk' ! -name '*-unsigned.apk' 2>/dev/null | head -n1)"
    fi
    [[ -n "$built_apk" && -f "$built_apk" ]] || {
        echo "Expected a Gradle APK under $apk_dir" >&2
        echo "Searching generated artifacts:" >&2
        find "$ANDROID_DIR/android/build/outputs" -type f -name '*.apk' -print >&2 || true
        fail "Gradle reported success but the APK artifact was not found. Log: $ROOT/$LOG"
    }
    cp -f "$built_apk" "${final_apk}.tmp" && mv -f "${final_apk}.tmp" "$final_apk"
    mkdir -p "$ROOT/dist-apk"
    local dist_apk="$ROOT/dist-apk/$(basename "$final_apk")"
    cp -f "$final_apk" "${dist_apk}.tmp" && mv -f "${dist_apk}.tmp" "$dist_apk"

    if [[ "$skip_signing" == "1" ]]; then
        say 7 "Verifying the Android file bridge in the unsigned APK (signing deferred)..."
        verify_android_bridge "$APP" "$built_apk"
    else
        say 7 "Verifying the Android file bridge and signature in the built APK..."
        verify_apk_signature "$final_apk"
        verify_android_bridge "$APP" "$built_apk"
    fi

    say 8 "Build succeeded."
    echo "App: $TITLE"
    echo "Mode: $MODE"
    echo "APK: $final_apk"
    echo "Dist APK: $dist_apk"
    echo "Size: $(du -h "$final_apk" | awk '{print $1}')"
    echo "SHA-256: $(sha256sum "$final_apk" | awk '{print $1}')"
    echo "Log: $ROOT/$LOG"
    echo
    echo "This is a locally signed build. Keep keystore/artcraft-release.jks (and keys/artcraft-builder.jks) for compatible future updates."
    echo "Public distribution should use a separately managed signing key."
}
