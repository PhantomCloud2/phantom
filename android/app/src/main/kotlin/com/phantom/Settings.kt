package com.phantom

import android.content.Context
import android.util.Base64
import com.phantom.constant.SettingsKey
import java.io.ByteArrayInputStream
import java.io.ObjectInputStream

object Settings {

    private val preferences by lazy {
        Application.application.applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    }

    var activeConfig: String
        get() = preferences.getString(SettingsKey.ACTIVE_CONFIG, "") ?: ""
        set(value) = preferences.edit().putString(SettingsKey.ACTIVE_CONFIG, value).apply()

    var activeProfileName: String
        get() = preferences.getString(SettingsKey.ACTIVE_PROFILE_NAME, "") ?: ""
        set(value) = preferences.edit().putString(SettingsKey.ACTIVE_PROFILE_NAME, value).apply()

    var disableMemoryLimit: Boolean
        get() = preferences.getBoolean(SettingsKey.DISABLE_MEMORY_LIMIT, false)
        set(value) = preferences.edit().putBoolean(SettingsKey.DISABLE_MEMORY_LIMIT, value).apply()

    var dynamicNotification: Boolean
        get() = preferences.getBoolean(SettingsKey.DYNAMIC_NOTIFICATION, true)
        set(value) = preferences.edit().putBoolean(SettingsKey.DYNAMIC_NOTIFICATION, value).apply()

    var systemProxyEnabled: Boolean
        get() = preferences.getBoolean(SettingsKey.SYSTEM_PROXY_ENABLED, true)
        set(value) = preferences.edit().putBoolean(SettingsKey.SYSTEM_PROXY_ENABLED, value).apply()

    var startedByUser: Boolean
        get() = preferences.getBoolean(SettingsKey.STARTED_BY_USER, false)
        set(value) = preferences.edit().putBoolean(SettingsKey.STARTED_BY_USER, value).apply()

    var notificationPermissionRequested: Boolean
        get() = preferences.getBoolean(SettingsKey.NOTIFICATION_PERMISSION_REQUESTED, false)
        set(value) = preferences.edit().putBoolean(SettingsKey.NOTIFICATION_PERMISSION_REQUESTED, value).apply()

    var heartbeatUrl: String = ""
    var heartbeatToken: String = ""
    var heartbeatMachineId: String = ""
    var heartbeatInterval: Int = 900
}
