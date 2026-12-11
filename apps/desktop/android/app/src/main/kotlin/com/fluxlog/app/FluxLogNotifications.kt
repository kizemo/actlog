package com.fluxlog.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build

/**
 * B79：通知渠道与提醒广播 extras 的唯一真源。
 *
 * 渠道 id 沿用 B58 既有的 `fluxlog_default`，**不得改字符串** —— 用户的通知设置
 * （重要性 / 声音 / 免打扰）都绑在这个 id 上，换 id 等于把用户的设置丢回默认。
 */
internal object FluxLogNotifications {
    const val CHANNEL_ID = "fluxlog_default"
    const val CHANNEL_NAME = "FluxLog提醒"
    const val CHANNEL_DESCRIPTION = "记录与习惯打卡提醒"

    const val EXTRA_ID = "id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"

    /**
     * 幂等：渠道已存在时重复 createNotificationChannel 只会覆盖名称/描述，
     * 不改用户已调过的重要性与声音设置。
     */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_DEFAULT,
        )
        channel.description = CHANNEL_DESCRIPTION
        manager.createNotificationChannel(channel)
    }
}