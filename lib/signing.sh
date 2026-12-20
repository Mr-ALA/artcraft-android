#!/usr/bin/env bash
# Keystore and signing configuration for ArtCraft Android builder.
# Extracted from lib/build-common.sh as part of modularization (issue #73).

prepare_signing_key() {
    if [[ "${ARTCRAFT_SKIP_SIGNING:-0}" == "1" ]]; then
        say 5 "Skipping signing (ARTCRAFT_SKIP_SIGNING=1); will produce unsigned APK for isolated signing job..."
        KEY=""
        KEY_PASSWORD=""
        KEY_ALIAS=""
        return 0
    fi

    say 5 "Preparing persistent release signing key..."
    KEY="$ROOT/keystore/artcraft-release.jks"
    KEY_PASSWORD_FILE="$ROOT/keystore/.keystore-password"
    LEGACY_KEY="$ROOT/keys/artcraft-builder.jks"
    LEGACY_PASS_FILE="$ROOT/keys/.keystore-password"

    if [[ -n "${CI:-}" && "$MODE" == "release" \
        && ! -f "$KEY" && ! -f "$LEGACY_KEY" \
        && -z "${ARTCRAFT_KEYSTORE_BASE64:-}" ]]; then
        fail "CI release builds require a persistent signing keystore. Refusing to generate an ephemeral signing key or publish an update-incompatible APK."
    fi

    mkdir -p "$ROOT/keystore" "$ROOT/keys"
    chmod 700 "$ROOT/keystore" "$ROOT/keys"

    if [[ ! -f "$KEY" && -f "$LEGACY_KEY" ]]; then
        cp -f "$LEGACY_KEY" "$KEY"
        chmod 600 "$KEY"
        [[ -f "$LEGACY_PASS_FILE" && ! -f "$KEY_PASSWORD_FILE" ]] && cp -f "$LEGACY_PASS_FILE" "$KEY_PASSWORD_FILE"
    fi

    if [[ -n "${ARTCRAFT_KEYSTORE_BASE64:-}" && ! -f "$KEY" ]]; then
        echo "$ARTCRAFT_KEYSTORE_BASE64" | base64 -d > "$KEY"
        chmod 600 "$KEY"
    fi

    if [[ ! -f "$KEY_PASSWORD_FILE" ]]; then
        if [[ -n "${ARTCRAFT_KEYSTORE_PASSWORD:-}" ]]; then
            printf '%s\n' "$ARTCRAFT_KEYSTORE_PASSWORD" > "$KEY_PASSWORD_FILE"
        elif [[ -f "$KEY" ]]; then
            # Compatibility with earlier builder versions, which used this local-only password.
            printf 'android\n' > "$KEY_PASSWORD_FILE"
        else
            python3 -c 'import secrets; print(secrets.token_hex(24))' > "$KEY_PASSWORD_FILE"
        fi
        chmod 600 "$KEY_PASSWORD_FILE"
    fi
    KEY_PASSWORD="$(<"$KEY_PASSWORD_FILE")"
    KEY_ALIAS="${ARTCRAFT_KEY_ALIAS:-artcraftbuilder}"
    if [[ ! -f "$KEY" ]]; then
        if [[ -n "${CI:-}" && "$MODE" == "release" && "${GITHUB_REF:-}" =~ ^refs/tags/ ]]; then
            fail "Release tag builds in CI require a persistent release keystore (set ARTCRAFT_KEYSTORE_BASE64 secret) to maintain Android update signature continuity."
        fi
        if [[ -n "${CI:-}" ]]; then
            echo "WARNING: Generating an ephemeral signing key for CI non-tag build. Generated APKs will not be update-compatible with official releases." >&2
        fi
        command -v keytool >/dev/null 2>&1 || fail "keytool is required. Install a JDK (on Fedora: sudo dnf install java-25-openjdk-devel)."
        keytool -genkeypair -noprompt -v \
            -keystore "$KEY" -storetype JKS \
            -storepass "$KEY_PASSWORD" -keypass "$KEY_PASSWORD" \
            -alias "$KEY_ALIAS" -keyalg RSA -keysize 2048 -validity 10000 \
            -dname "CN=ArtCraft Android Builder, OU=Local Builds, O=ArtCraft, C=US"
        chmod 600 "$KEY"
    fi
    cp -f "$KEY" "$LEGACY_KEY" && chmod 600 "$LEGACY_KEY"
    cp -f "$KEY_PASSWORD_FILE" "$LEGACY_PASS_FILE" && chmod 600 "$LEGACY_PASS_FILE"

    # A keystore whose password or alias does not match would leave Gradle unable to sign,
    # which is exactly how an APK with "no certificates" reaches a device. Check the key
    # here and fail with a useful message instead of building an unsigned artifact.
    if command -v keytool >/dev/null 2>&1 \
        && ! keytool -list -keystore "$KEY" -storepass "$KEY_PASSWORD" -alias "$KEY_ALIAS" >/dev/null 2>&1; then
        if [[ -n "${ARTCRAFT_KEYSTORE_PASSWORD:-}" || -n "${ARTCRAFT_KEYSTORE_BASE64:-}" ]] \
            && [[ -f "$ROOT/keys/.keystore-password" ]]; then
            local embedded
            embedded="$(<"$ROOT/keys/.keystore-password")"
            if [[ "$embedded" != "$KEY_PASSWORD" ]] \
                && keytool -list -keystore "$KEY" -storepass "$embedded" -alias "$KEY_ALIAS" >/dev/null 2>&1; then
                echo "  -> using the password stored with the keystore (the environment password did not match)"
                KEY_PASSWORD="$embedded"
            fi
        fi
        if ! keytool -list -keystore "$KEY" -storepass "$KEY_PASSWORD" -alias "$KEY_ALIAS" >/dev/null 2>&1; then
            fail "The signing key $KEY cannot be opened with the configured password/alias ($KEY_ALIAS). Refusing to build an unsigned APK. Check ARTCRAFT_KEYSTORE_PASSWORD/ARTCRAFT_KEY_ALIAS or restore keys/.keystore-password."
        fi
    fi
}
