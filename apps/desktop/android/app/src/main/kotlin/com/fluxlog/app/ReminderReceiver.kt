package com.fluxlog.app

import android.app.Notification
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * B79：AlarmManager 到点后被系统唤起的广播接收器，发一条本地提醒通知。
 *
 * 通知 id 用 `reminderId.hashCode()` —— 同一提醒重复触发是覆盖旧通知，不堆叠。
 * Android 13+ 通知权限被拒时 `notify()` 会静默失败（不抛异常），这里仍整体兜住
 * 异常只记日志，保证接收器不会把进程带崩。
 */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val reminderId = intent.getStringExtra(FluxLogNotifications.EXTRA_ID)
        if (reminderId == null) {
            Log.w(TAG, "reminder broadcast without id, ignored")
            return
        }
        val title = intent.getStringExtra(FluxLogNotifications.EXTRA_TITLE).orEmpty()
        val body = intent.getStringExtra(FluxLogNotifications.EXTRA_BODY).orEmpty()
        try {
            FluxLogNotifications.ensureChannel(context)
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            manager.notify(reminderId.hashCode(), buildNotification(context, title, body))
        } catch (e: Exception) {
            Log.w(TAG, "post reminder notification failed for reminderId=$reminderId", e)
        }
    }

    @Suppress("DEPRECATION")
    private fun buildNotification(context: Context, title: String, body: String): Notification {
        val icon = context.applicationInfo.icon.takeIf { it != 0 }
            ?: android.R.drawable.ic_dialog_info
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, FluxLogNotifications.CHANNEL_ID)
        } else {
            // API 24–25：没有渠道，走旧构造器 + priority。
            Notification.Builder(context)
        }
        return builder
            .setSmallIcon(icon)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setPriority(Notification.PRIORITY_DEFAULT)
            .build()
    }

    private companion object {
        const val TAG = "FluxLogReminder"
    }
}