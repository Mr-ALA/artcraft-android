//! Shared Rust panic hook for ArtCraft Android apps.
//!
//! Writes a scrubbed `last_crash.json` file into the app's writable files directory on panic so
//! `com.artcraft.updater.CrashReporter` uploads it automatically on the next launch. Zero extra
//! crate dependencies (`std` only).

use std::backtrace::Backtrace;
use std::path::PathBuf;
use std::sync::Once;

static INSTALL_ONCE: Once = Once::new();

fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 8);
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push(' '),
            c => out.push(c),
        }
    }
    out
}

fn scrub(input: &str) -> String {
    let mut current = input.to_owned();
    for prefix in ["/storage/emulated/", "/sdcard/", "/data/user/"] {
        let mut rebuilt = String::with_capacity(current.len());
        let mut cursor = current.as_str();
        while let Some(idx) = cursor.find(prefix) {
            rebuilt.push_str(&cursor[..idx]);
            rebuilt.push_str(prefix);
            rebuilt.push_str("<redacted>");
            let after = &cursor[idx + prefix.len()..];
            let end = after
                .find(|c: char| c.is_whitespace() || c == '"' || c == '\'' || c == ':' || c == ')')
                .unwrap_or(after.len());
            cursor = &after[end..];
        }
        rebuilt.push_str(cursor);
        current = rebuilt;
    }
    current
}

fn truncate_chars(s: &str, max_chars: usize) -> &str {
    match s.char_indices().nth(max_chars) {
        Some((idx, _)) => &s[..idx],
        None => s,
    }
}

/// Install the panic hook once. `crash_dir` should be `app.internal_data_path()` (always writable).
pub fn install(app_id: &'static str, app_version: &'static str, crash_dir: Option<PathBuf>) {
    INSTALL_ONCE.call_once(move || {
        let prev = std::panic::take_hook();
        std::panic::set_hook(Box::new(move |info| {
            let msg = if let Some(s) = info.payload().downcast_ref::<&str>() {
                (*s).to_owned()
            } else if let Some(s) = info.payload().downcast_ref::<String>() {
                s.clone()
            } else {
                "Rust panic".to_owned()
            };
            let loc = info
                .location()
                .map(|l| format!("{}:{}:{}", l.file(), l.line(), l.column()))
                .unwrap_or_default();
            let bt = Backtrace::capture();
            let bt_str = bt.to_string();

            let full_msg = if loc.is_empty() {
                msg
            } else {
                format!("{msg} at {loc}")
            };

            let clean_msg = scrub(truncate_chars(&full_msg, 1800));
            let clean_trace = scrub(truncate_chars(&bt_str, 9000));

            let json = format!(
                "{{\"app\":\"{}\",\"version\":\"{}\",\"kind\":\"rust_panic\",\"abi\":\"arm64-v8a\",\"message\":\"{}\",\"trace\":\"{}\"}}",
                json_escape(app_id),
                json_escape(app_version),
                json_escape(&clean_msg),
                json_escape(&clean_trace),
            );

            if let Some(dir) = &crash_dir {
                let _ = std::fs::create_dir_all(dir);
                let _ = std::fs::write(dir.join("last_crash.json"), json.as_bytes());
            }

            prev(info);
        }));
    });
}
