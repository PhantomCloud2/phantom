package com.phantom

import android.content.Context
import com.phantom.constant.SettingsKey
import org.json.JSONArray

object Settings {

    const val PER_APP_PROXY_MODE_EXCLUDE = "exclude"
    const val PER_APP_PROXY_MODE_INCLUDE = "include"

    private val preferences by lazy {
        Application.application.applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    }

    private val perAppProxyLock = Any()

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

    var perAppProxyEnabled: Boolean
        get() = preferences.getBoolean(SettingsKey.PER_APP_PROXY_ENABLED, false)
        set(value) = preferences.edit().putBoolean(SettingsKey.PER_APP_PROXY_ENABLED, value).apply()

    var perAppProxyMode: String
        get() = normalizePerAppProxyMode(preferences.getString(SettingsKey.PER_APP_PROXY_MODE, PER_APP_PROXY_MODE_EXCLUDE))
        set(value) = preferences.edit().putString(SettingsKey.PER_APP_PROXY_MODE, normalizePerAppProxyMode(value)).apply()

    var perAppProxyList: Set<String>
        get() = readStringSet(SettingsKey.PER_APP_PROXY_LIST)
        set(value) = writeStringSet(SettingsKey.PER_APP_PROXY_LIST, value)

    var perAppProxyManagedMode: Boolean
        get() = preferences.getBoolean(SettingsKey.PER_APP_PROXY_MANAGED_MODE, false)
        set(value) = preferences.edit().putBoolean(SettingsKey.PER_APP_PROXY_MANAGED_MODE, value).apply()

    var perAppProxyManagedList: Set<String>
        get() = readStringSet(SettingsKey.PER_APP_PROXY_MANAGED_LIST)
        set(value) = writeStringSet(SettingsKey.PER_APP_PROXY_MANAGED_LIST, value)

    var perAppProxyManagedOverrides: Set<String>
        get() = readStringSet(SettingsKey.PER_APP_PROXY_MANAGED_OVERRIDES)
        set(value) = writeStringSet(SettingsKey.PER_APP_PROXY_MANAGED_OVERRIDES, value)

    fun updatePerAppProxyManagedList(transform: (MutableSet<String>) -> Unit) =
        updateStringSet(SettingsKey.PER_APP_PROXY_MANAGED_LIST, transform)

    fun updatePerAppProxyManagedOverrides(transform: (MutableSet<String>) -> Unit) =
        updateStringSet(SettingsKey.PER_APP_PROXY_MANAGED_OVERRIDES, transform)

    fun savePerAppProxyConfig(
        enabled: Boolean? = null,
        mode: String? = null,
        list: Set<String>? = null,
        managedMode: Boolean? = null,
        managedList: Set<String>? = null,
        managedOverrides: Set<String>? = null,
    ) = synchronized(perAppProxyLock) {
        preferences.edit().apply {
            enabled?.let { putBoolean(SettingsKey.PER_APP_PROXY_ENABLED, it) }
            mode?.let { putString(SettingsKey.PER_APP_PROXY_MODE, normalizePerAppProxyMode(it)) }
            list?.let { putString(SettingsKey.PER_APP_PROXY_LIST, encodeStringSet(it)) }
            managedMode?.let { putBoolean(SettingsKey.PER_APP_PROXY_MANAGED_MODE, it) }
            managedList?.let { putString(SettingsKey.PER_APP_PROXY_MANAGED_LIST, encodeStringSet(it)) }
            managedOverrides?.let { putString(SettingsKey.PER_APP_PROXY_MANAGED_OVERRIDES, encodeStringSet(it)) }
        }.apply()
    }

    private fun readStringSet(key: String): Set<String> = synchronized(perAppProxyLock) {
        decodeStringSet(preferences.getString(key, null))
    }

    private fun writeStringSet(key: String, value: Set<String>) = synchronized(perAppProxyLock) {
        preferences.edit().putString(key, encodeStringSet(value)).apply()
    }

    private fun updateStringSet(key: String, transform: (MutableSet<String>) -> Unit) {
        synchronized(perAppProxyLock) {
            val current = decodeStringSet(preferences.getString(key, null)).toMutableSet()
            transform(current)
            preferences.edit().putString(key, encodeStringSet(current)).apply()
        }
    }

    fun getEffectivePerAppProxyMode(): String = if (perAppProxyManagedMode) {
        PER_APP_PROXY_MODE_EXCLUDE
    } else {
        perAppProxyMode
    }

    fun getEffectivePerAppProxyList(): Set<String> = if (perAppProxyManagedMode) {
        perAppProxyManagedList - perAppProxyManagedOverrides
    } else {
        perAppProxyList
    }

    private fun normalizePerAppProxyMode(raw: String?): String = when (raw) {
        PER_APP_PROXY_MODE_INCLUDE -> PER_APP_PROXY_MODE_INCLUDE
        else -> PER_APP_PROXY_MODE_EXCLUDE
    }

    private fun decodeStringSet(raw: String?): Set<String> {
        if (raw.isNullOrBlank()) return emptySet()
        return runCatching {
            val array = JSONArray(raw)
            buildSet(array.length()) {
                for (i in 0 until array.length()) {
                    val item = array.optString(i, "")
                    if (item.isNotEmpty()) add(item)
                }
            }
        }.getOrDefault(emptySet())
    }

    private fun encodeStringSet(values: Set<String>): String {
        val array = JSONArray()
        values.forEach { if (it.isNotEmpty()) array.put(it) }
        return array.toString()
    }

    var heartbeatUrl: String = ""
    var heartbeatToken: String = ""
    var heartbeatMachineId: String = ""
    var heartbeatInterval: Int = 900
}
