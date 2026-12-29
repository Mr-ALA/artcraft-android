package com.artcraft.updater;

import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.OutputStream;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Automatic, scrubbed crash reporter shared across all ArtCraft Android apps.
 *
 * <p>Captures uncaught Java exceptions into {@code last_crash.json} inside the app's internal
 * files directory and also checks for Rust panic reports written there by
 * {@code crash_reporter.rs}. On launch, any pending report is uploaded asynchronously to the
 * Cloudflare Worker relay ({@link #DEFAULT_ENDPOINT}), which deduplicates and opens a GitHub
 * issue without embedding any token in the APK.
 */
public final class CrashReporter {

    public static final String DEFAULT_ENDPOINT = "https://artcraft-crash-relay.mrala.workers.dev/report";
    private static final String PREFS_NAME = "artcraft_crash_reporter";
    private static final String KEY_ENABLED = "crash_reports_enabled";
    private static final String CRASH_FILE = "last_crash.json";
    private static final ExecutorService EXECUTOR = Executors.newSingleThreadExecutor();
    private static volatile boolean installed = false;

    private CrashReporter() {}

    public static boolean isEnabled(Context context) {
        try {
            SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
            return prefs.getBoolean(KEY_ENABLED, true);
        } catch (Throwable ignored) {
            return true;
        }
    }

    public static void setEnabled(Context context, boolean enabled) {
        try {
            SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
            prefs.edit().putBoolean(KEY_ENABLED, enabled).apply();
        } catch (Throwable ignored) {
        }
    }

    private static String scrub(String input) {
        if (input == null) return "";
        return input
                .replaceAll("/storage/emulated/\\d+/[^\\s\"':)]+", "/storage/emulated/0/<redacted>")
                .replaceAll("/sdcard/[^\\s\"':)]+", "/sdcard/<redacted>")
                .replaceAll("/data/user/\\d+/[^\\s\"':)]+", "/data/user/0/<redacted>")
                .replaceAll("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", "<email>");
    }

    public static void install(final Activity activity, final String appId, final String appVersion) {
        if (activity == null) return;
        final Context appCtx = activity.getApplicationContext();

        if (!installed) {
            installed = true;
            final Thread.UncaughtExceptionHandler prev = Thread.getDefaultUncaughtExceptionHandler();
            Thread.setDefaultUncaughtExceptionHandler((thread, throwable) -> {
                try {
                    if (isEnabled(appCtx)) {
                        writeJavaCrash(appCtx, appId, appVersion, thread, throwable);
                    }
                } catch (Throwable ignored) {
                    // Never mask the original crash.
                }
                if (prev != null) {
                    prev.uncaughtException(thread, throwable);
                }
            });
        }

        if (isEnabled(appCtx)) {
            EXECUTOR.execute(() -> uploadPending(appCtx));
        }
    }

    private static void writeJavaCrash(Context ctx, String appId, String appVersion, Thread thread, Throwable t) {
        try {
            StringWriter sw = new StringWriter();
            PrintWriter pw = new PrintWriter(sw);
            t.printStackTrace(pw);
            pw.flush();

            String abi = (Build.SUPPORTED_ABIS != null && Build.SUPPORTED_ABIS.length > 0)
                    ? Build.SUPPORTED_ABIS[0]
                    : "arm64-v8a";

            JSONObject obj = new JSONObject();
            obj.put("app", appId != null ? appId : ctx.getPackageName());
            obj.put("version", appVersion != null ? appVersion : "unknown");
            obj.put("kind", "java_exception");
            obj.put("device", Build.MANUFACTURER + " " + Build.MODEL);
            obj.put("android", Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")");
            obj.put("abi", abi);
            obj.put("message", scrub(t.getClass().getSimpleName() + ": " + String.valueOf(t.getMessage()) + " [thread=" + thread.getName() + "]"));
            String trace = scrub(sw.toString());
            if (trace.length() > 10000) trace = trace.substring(0, 10000);
            obj.put("trace", trace);

            File out = new File(ctx.getFilesDir(), CRASH_FILE);
            try (FileOutputStream fos = new FileOutputStream(out)) {
                fos.write(obj.toString().getBytes(StandardCharsets.UTF_8));
            }
        } catch (Throwable ignored) {
        }
    }

    private static File[] candidateFiles(Context ctx) {
        File internal = new File(ctx.getFilesDir(), CRASH_FILE);
        File ext = ctx.getExternalFilesDir(null);
        File extFile = ext != null ? new File(ext, CRASH_FILE) : null;
        File mediaFile = new File("/storage/emulated/0/Android/media/" + ctx.getPackageName() + "/files/" + CRASH_FILE);
        return new File[]{internal, extFile, mediaFile};
    }

    private static void uploadPending(Context ctx) {
        for (File file : candidateFiles(ctx)) {
            if (file == null || !file.isFile() || file.length() == 0 || file.length() > 32768) {
                continue;
            }
            try {
                byte[] payload = readAll(file);
                if (postReport(payload)) {
                    //noinspection ResultOfMethodCallIgnored
                    file.delete();
                }
            } catch (Throwable ignored) {
                // Keep file to retry on the next launch.
            }
        }
    }

    private static byte[] readAll(File f) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (FileInputStream in = new FileInputStream(f)) {
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) != -1) {
                out.write(buf, 0, n);
            }
        }
        return out.toByteArray();
    }

    private static boolean postReport(byte[] payload) throws Exception {
        HttpURLConnection conn = (HttpURLConnection) new URL(DEFAULT_ENDPOINT).openConnection();
        conn.setConnectTimeout(6000);
        conn.setReadTimeout(8000);
        conn.setRequestMethod("POST");
        conn.setDoOutput(true);
        conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
        conn.setFixedLengthStreamingMode(payload.length);
        try (OutputStream os = conn.getOutputStream()) {
            os.write(payload);
        }
        int code = conn.getResponseCode();
        conn.disconnect();
        return code >= 200 && code < 300;
    }
}
