package __PACKAGE__;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.IBinder;
import android.os.PowerManager;

/**
 * Lightweight foreground service keeping long-running media exports alive when the screen locks
 * or the app moves to the background on Android 12+ / HarmonyOS 4.3.
 *
 * Uses only standard Android SDK classes (no extra Gradle dependencies) and guards API 34+
 * foreground service type constants so minSdk 31 devices never hit missing-symbol crashes.
 */
public final class ExportForegroundService extends Service {
    private static final String CHANNEL_ID = "artcraft_export";
    private static final int NOTIF_ID = 0x415254;
    private static final String ACTION_START = "com.artcraft.action.EXPORT_START";
    private static final String ACTION_STOP = "com.artcraft.action.EXPORT_STOP";
    private static final long WAKELOCK_TIMEOUT_MS = 4L * 60L * 60L * 1000L;

    private static volatile ExportForegroundService activeInstance;
    private PowerManager.WakeLock wakeLock;

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent != null ? intent.getAction() : null;
        if (ACTION_STOP.equals(action)) {
            stopExport();
            return START_NOT_STICKY;
        }
        String title = intent != null ? intent.getStringExtra("title") : null;
        String status = intent != null ? intent.getStringExtra("status") : null;
        if (title == null || title.isEmpty()) {
            title = getApplicationInfo().loadLabel(getPackageManager()).toString();
        }
        if (status == null || status.isEmpty()) {
            status = "Exporting...";
        }
        activeInstance = this;
        acquireWakeLock();
        startOrUpdateNotification(title, status);
        return START_NOT_STICKY;
    }

    public static boolean updateActiveStatus(String title, String status) {
        ExportForegroundService inst = activeInstance;
        if (inst == null) {
            return false;
        }
        inst.updateNotificationOnly(title, status);
        return true;
    }

    private void acquireWakeLock() {
        try {
            if (wakeLock == null) {
                PowerManager pm = (PowerManager) getSystemService(Context.POWER_SERVICE);
                if (pm != null) {
                    wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, getPackageName() + ":export");
                    wakeLock.setReferenceCounted(false);
                }
            }
            if (wakeLock != null && !wakeLock.isHeld()) {
                wakeLock.acquire(WAKELOCK_TIMEOUT_MS);
            }
        } catch (Throwable ignored) {}
    }

    private void releaseWakeLock() {
        try {
            if (wakeLock != null && wakeLock.isHeld()) {
                wakeLock.release();
            }
        } catch (Throwable ignored) {}
    }

    private void ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
                if (nm != null && nm.getNotificationChannel(CHANNEL_ID) == null) {
                    NotificationChannel ch = new NotificationChannel(
                            CHANNEL_ID,
                            "Media Export",
                            NotificationManager.IMPORTANCE_LOW
                    );
                    ch.setSound(null, null);
                    ch.enableVibration(false);
                    ch.setShowBadge(false);
                    nm.createNotificationChannel(ch);
                }
            } catch (Throwable ignored) {}
        }
    }

    private Notification buildNotification(String title, String status) {
        ensureChannel();
        Notification.Builder builder = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
                ? new Notification.Builder(this, CHANNEL_ID)
                : new Notification.Builder(this);
        int smallIcon = getApplicationInfo().icon;
        if (smallIcon == 0) {
            smallIcon = android.R.drawable.stat_sys_upload;
        }
        builder.setSmallIcon(smallIcon)
                .setContentTitle(title)
                .setContentText(status)
                .setOngoing(true)
                .setOnlyAlertOnce(true);
        try {
            Intent launch = getPackageManager().getLaunchIntentForPackage(getPackageName());
            if (launch != null) {
                launch.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
                int piFlags = PendingIntent.FLAG_UPDATE_CURRENT;
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    piFlags |= PendingIntent.FLAG_IMMUTABLE;
                }
                PendingIntent pi = PendingIntent.getActivity(this, 0, launch, piFlags);
                builder.setContentIntent(pi);
            }
        } catch (Throwable ignored) {}
        return builder.build();
    }

    private void updateNotificationOnly(String title, String status) {
        try {
            NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) {
                nm.notify(NOTIF_ID, buildNotification(title, status));
            }
        } catch (Throwable ignored) {}
    }

    private void startOrUpdateNotification(String title, String status) {
        Notification notif = buildNotification(title, status);
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC);
            } else {
                startForeground(NOTIF_ID, notif);
            }
        } catch (Throwable ignored) {
            // Fallback notification update or graceful degradation if OS blocks FGS start
            try {
                NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
                if (nm != null) {
                    nm.notify(NOTIF_ID, notif);
                }
            } catch (Throwable ignored2) {}
        }
    }

    private void stopExport() {
        activeInstance = null;
        releaseWakeLock();
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE);
            } else {
                stopForeground(true);
            }
        } catch (Throwable ignored) {}
        stopSelf();
    }

    @Override
    public void onDestroy() {
        activeInstance = null;
        releaseWakeLock();
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE);
            } else {
                stopForeground(true);
            }
        } catch (Throwable ignored) {}
        super.onDestroy();
    }
}
