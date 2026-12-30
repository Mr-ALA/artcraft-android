package com.artcraft.updater;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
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
    private static final String KEY_LAST_EXIT_TS = "last_exit_ts";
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
            EXECUTOR.execute(() -> {
                uploadPending(appCtx);
                reportHistoricalExits(appCtx, appId, appVersion);
                startLogcatCapture(appCtx);
            });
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

    private static String exitReasonName(int reason) {
        switch (reason) {
            case ApplicationExitInfo.REASON_CRASH: return "CRASH";
            case ApplicationExitInfo.REASON_CRASH_NATIVE: return "CRASH_NATIVE";
            case ApplicationExitInfo.REASON_ANR: return "ANR";
            case ApplicationExitInfo.REASON_LOW_MEMORY: return "LOW_MEMORY";
            case ApplicationExitInfo.REASON_SIGNALED: return "SIGNALED";
            case ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE: return "EXCESSIVE_RESOURCE";
            case ApplicationExitInfo.REASON_INITIALIZATION_FAILURE: return "INIT_FAILURE";
            case ApplicationExitInfo.REASON_PERMISSION_CHANGE: return "PERMISSION_CHANGE";
            case ApplicationExitInfo.REASON_DEPENDENCY_DIED: return "DEPENDENCY_DIED";
            case ApplicationExitInfo.REASON_OTHER: return "OTHER";
            default: return "REASON_" + reason;
        }
    }

    private static void reportHistoricalExits(Context ctx, String appId, String appVersion) {
        if (Build.VERSION.SDK_INT < 30) return;
        try {
            ActivityManager am = (ActivityManager) ctx.getSystemService(Context.ACTIVITY_SERVICE);
            if (am == null) return;
            SharedPreferences prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
            long lastTs = prefs.getLong(KEY_LAST_EXIT_TS, 0L);
            long maxSeen = lastTs;
            java.util.List<ApplicationExitInfo> list = am.getHistoricalProcessExitReasons(ctx.getPackageName(), 0, 5);
            if (list == null) return;
            String abi = (Build.SUPPORTED_ABIS != null && Build.SUPPORTED_ABIS.length > 0)
                    ? Build.SUPPORTED_ABIS[0]
                    : "arm64-v8a";
            for (ApplicationExitInfo info : list) {
                long ts = info.getTimestamp();
                if (ts <= lastTs) continue;
                if (ts > maxSeen) maxSeen = ts;
                int reason = info.getReason();
                // Ignore clean user exits, self exits, and package updates.
                if (reason == ApplicationExitInfo.REASON_EXIT_SELF
                        || reason == ApplicationExitInfo.REASON_USER_REQUESTED
                        || reason == ApplicationExitInfo.REASON_USER_STOPPED
                        || reason == ApplicationExitInfo.REASON_PACKAGE_UPDATED
                        || reason == ApplicationExitInfo.REASON_PACKAGE_STATE_CHANGE) {
                    continue;
                }
                JSONObject obj = new JSONObject();
                obj.put("app", appId != null ? appId : ctx.getPackageName());
                obj.put("version", appVersion != null ? appVersion : "unknown");
                obj.put("kind", "os_exit_" + exitReasonName(reason).toLowerCase());
                obj.put("device", Build.MANUFACTURER + " " + Build.MODEL);
                obj.put("android", Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")");
                obj.put("abi", abi);
                String desc = info.getDescription() != null ? info.getDescription() : "";
                String msg = "OS Exit: " + exitReasonName(reason)
                        + " status=" + info.getStatus()
                        + " pssKB=" + info.getPss()
                        + " rssKB=" + info.getRss()
                        + (desc.isEmpty() ? "" : " desc=" + desc);
                obj.put("message", scrub(msg));
                try {
                    java.io.InputStream traceStream = info.getTraceInputStream();
                    if (traceStream != null) {
                        ByteArrayOutputStream tout = new ByteArrayOutputStream();
                        byte[] tbuf = new byte[4096];
                        int tn;
                        while ((tn = traceStream.read(tbuf)) != -1 && tout.size() < 9000) {
                            tout.write(tbuf, 0, Math.min(tn, 9000 - tout.size()));
                        }
                        traceStream.close();
                        String trace = tout.toString("UTF-8");
                        if (!trace.isEmpty()) {
                            obj.put("trace", scrub(trace));
                        }
                    }
                } catch (Throwable ignored) {
                }
                String logTail = readLogTail(ctx);
                if (!logTail.isEmpty()) {
                    obj.put("log_tail", scrub(logTail));
                }
                byte[] payload = obj.toString().getBytes(StandardCharsets.UTF_8);
                postReport(payload);
            }
            if (maxSeen > lastTs) {
                prefs.edit().putLong(KEY_LAST_EXIT_TS, maxSeen).apply();
            }
        } catch (Throwable ignored) {
        }
    }

    private static void startLogcatCapture(Context ctx) {
        try {
            int pid = android.os.Process.myPid();
            File out = new File(ctx.getFilesDir(), "last_log.txt");
            java.util.ArrayDeque<String> ring = new java.util.ArrayDeque<>(80);
            Process proc = new ProcessBuilder("logcat", "-v", "time", "--pid=" + pid, "-s", ctx.getPackageName() + ":V", "DEBUG:V", "libc:V", "AndroidRuntime:E")
                    .redirectErrorStream(true)
                    .start();
            try (java.io.BufferedReader br = new java.io.BufferedReader(
                    new java.io.InputStreamReader(proc.getInputStream(), StandardCharsets.UTF_8))) {
                String line;
                while ((line = br.readLine()) != null) {
                    if (ring.size() >= 60) {
                        ring.removeFirst();
                    }
                    ring.addLast(scrub(line));
                    StringBuilder sb = new StringBuilder();
                    for (String s : ring) {
                        sb.append(s).append('\n');
                    }
                    try (FileOutputStream fos = new FileOutputStream(out, false)) {
                        fos.write(sb.toString().getBytes(StandardCharsets.UTF_8));
                    }
                }
            }
        } catch (Throwable ignored) {
        }
    }

    private static String readLogTail(Context ctx) {
        try {
            // Prefer Rust breadcrumbs (independent of logcat permissions), then own-process logcat.
            File[] candidates = new File[]{
                new File(ctx.getFilesDir(), "breadcrumbs_prev.log"),
                new File(ctx.getFilesDir(), "breadcrumbs.log"),
                new File(ctx.getFilesDir(), "last_log.txt"),
                new File("/storage/emulated/0/Android/media/" + ctx.getPackageName() + "/files/config/logs/lightcraft.log")
            };
            for (File f : candidates) {
                if (f.isFile() && f.length() > 0) {
                    long start = Math.max(0, f.length() - 5000);
                    try (java.io.RandomAccessFile raf = new java.io.RandomAccessFile(f, "r")) {
                        raf.seek(start);
                        byte[] buf = new byte[(int) (f.length() - start)];
                        raf.readFully(buf);
                        return new String(buf, StandardCharsets.UTF_8);
                    }
                }
            }
        } catch (Throwable ignored) {
        }
        return "";
    }

    private static boolean postReport(byte[] payload) throws Exception {
        HttpURLConnection conn = (HttpURLConnection) new URL(DEFAULT_ENDPOINT).openConnection();
        conn.setConnectTimeout(6000);
        conn.setReadTimeout(8000);
        conn.setRequestMethod("POST");
        conn.setDoOutput(true);
        conn.setRequestProperty("Content-Type", "application/json; charset=utf-8");
        conn.setRequestProperty("User-Agent", "artcraft-android/1.0");
        conn.setFixedLengthStreamingMode(payload.length);
        try (OutputStream os = conn.getOutputStream()) {
            os.write(payload);
        }
        int code = conn.getResponseCode();
        conn.disconnect();
        return code >= 200 && code < 300;
    }
}
