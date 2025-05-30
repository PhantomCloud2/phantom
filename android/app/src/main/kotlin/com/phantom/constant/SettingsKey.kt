package com.phantom.constant

object SettingsKey {
    private const val KEY_PREFIX = "flutter."

    const val ACTIVE_CONFIG = "${KEY_PREFIX}active_config"
    const val ACTIVE_PROFILE_NAME = "${KEY_PREFIX}active_profile_name"
    const val DEBUG_MODE = "${KEY_PREFIX}debug_mode"
    const val DISABLE_MEMORY_LIMIT = "${KEY_PREFIX}disable_memory_limit"
    const val DYNAMIC_NOTIFICATION = "${KEY_PREFIX}dynamic_notification"
    const val SYSTEM_PROXY_ENABLED = "${KEY_PREFIX}system_proxy_enabled"
    const val STARTED_BY_USER = "${KEY_PREFIX}started_by_user"

    fun getKey(key: String) = KEY_PREFIX + key
}