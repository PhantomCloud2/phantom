package com.phantom.constant

object SettingsKey {
    private const val KEY_PREFIX = "flutter."

    const val ACTIVE_CONFIG = "${KEY_PREFIX}active_config"
    const val ACTIVE_PROFILE_NAME = "${KEY_PREFIX}active_profile_name"
    const val DISABLE_MEMORY_LIMIT = "${KEY_PREFIX}disable_memory_limit"
    const val DYNAMIC_NOTIFICATION = "${KEY_PREFIX}dynamic_notification"
    const val SYSTEM_PROXY_ENABLED = "${KEY_PREFIX}system_proxy_enabled"
    const val STARTED_BY_USER = "${KEY_PREFIX}started_by_user"
    const val NOTIFICATION_PERMISSION_REQUESTED = "${KEY_PREFIX}notification_permission_requested"
    const val PER_APP_PROXY_ENABLED = "${KEY_PREFIX}per_app_proxy_enabled"
    const val PER_APP_PROXY_MODE = "${KEY_PREFIX}per_app_proxy_mode"
    const val PER_APP_PROXY_LIST = "${KEY_PREFIX}per_app_proxy_list"
    const val PER_APP_PROXY_MANAGED_MODE = "${KEY_PREFIX}per_app_proxy_managed_mode"
    const val PER_APP_PROXY_MANAGED_LIST = "${KEY_PREFIX}per_app_proxy_managed_list"
    const val PER_APP_PROXY_MANAGED_OVERRIDES = "${KEY_PREFIX}per_app_proxy_managed_overrides"
}