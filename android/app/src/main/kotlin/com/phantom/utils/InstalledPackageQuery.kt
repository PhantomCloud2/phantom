package com.phantom.utils

import android.Manifest
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build

internal data class PackageQueryResult(
    val packages: List<Pair<PackageInfo, ApplicationInfo>>,
    val hasInternetMetadata: Boolean,
)

internal object InstalledPackageQuery {

    fun queryInstalledPackages(
        packageManager: PackageManager,
        selfPackage: String,
        includePermissions: Boolean = true,
    ): PackageQueryResult {
        var lastError: Throwable? = null
        var primaryReturnedList = false

        if (includePermissions) {
            val withPermissionsResult = runCatching {
                getInstalledPackagesCompat(packageManager, PackageManager.GET_PERMISSIONS)
            }
            withPermissionsResult.exceptionOrNull()?.let { lastError = it }
            val withPermissions = withPermissionsResult.getOrNull()
            if (withPermissions != null) {
                primaryReturnedList = true
                val candidates = filterNonSelfCandidates(withPermissions, selfPackage)
                if (candidates.isNotEmpty()) {
                    return PackageQueryResult(
                        packages = candidates,
                        hasInternetMetadata = resolveHasInternetMetadata(
                            candidates,
                            permissionsRequested = true,
                        ),
                    )
                }
            }
        }

        if (!includePermissions || !primaryReturnedList) {
            val withoutPermissionsResult = runCatching {
                getInstalledPackagesCompat(packageManager, 0)
            }
            withoutPermissionsResult.exceptionOrNull()?.let { lastError = it }
            val withoutPermissions = withoutPermissionsResult.getOrNull()
            if (withoutPermissions != null) {
                primaryReturnedList = true
                val candidates = filterNonSelfCandidates(withoutPermissions, selfPackage)
                if (candidates.isNotEmpty()) {
                    return PackageQueryResult(
                        packages = candidates,
                        hasInternetMetadata = false,
                    )
                }
            }
        }

        val launcherResult = runCatching {
            queryLauncherCandidates(
                packageManager = packageManager,
                selfPackage = selfPackage,
                includePermissions = includePermissions,
            )
        }
        launcherResult.exceptionOrNull()?.let { lastError = it }
        val launcherCandidates = launcherResult.getOrNull().orEmpty()
        if (launcherCandidates.isNotEmpty()) {
            return PackageQueryResult(
                packages = launcherCandidates,
                hasInternetMetadata = resolveHasInternetMetadata(
                    launcherCandidates,
                    permissionsRequested = includePermissions,
                ),
            )
        }

        if (!primaryReturnedList) {
            lastError?.let { throw it }
        }

        return PackageQueryResult(
            packages = emptyList(),
            hasInternetMetadata = false,
        )
    }

    internal fun filterNonSelfCandidates(
        packages: List<PackageInfo>,
        selfPackage: String,
    ): List<Pair<PackageInfo, ApplicationInfo>> {
        if (packages.isEmpty()) return emptyList()
        return packages.mapNotNull { packageInfo ->
            val appInfo = packageInfo.applicationInfo ?: return@mapNotNull null
            if (packageInfo.packageName == selfPackage) return@mapNotNull null
            packageInfo to appInfo
        }
    }

    internal fun resolveHasInternetMetadata(
        candidates: List<Pair<PackageInfo, ApplicationInfo>>,
        permissionsRequested: Boolean,
    ): Boolean {
        if (!permissionsRequested || candidates.isEmpty()) return false
        return candidates.any { (pkg, _) ->
            pkg.requestedPermissions?.contains(Manifest.permission.INTERNET) == true
        }
    }

    private fun getInstalledPackagesCompat(
        packageManager: PackageManager,
        flags: Int,
    ): List<PackageInfo> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getInstalledPackages(PackageManager.PackageInfoFlags.of(flags.toLong()))
        } else {
            @Suppress("DEPRECATION")
            packageManager.getInstalledPackages(flags)
        }
    }

    fun getPackageInfoCompat(
        packageManager: PackageManager,
        packageName: String,
        flags: Int,
    ): PackageInfo? {
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(flags.toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, flags)
            }
        }.getOrNull()
    }

    private fun queryLauncherCandidates(
        packageManager: PackageManager,
        selfPackage: String,
        includePermissions: Boolean,
    ): List<Pair<PackageInfo, ApplicationInfo>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PackageManager.MATCH_ALL
        } else {
            0
        }
        val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                intent,
                PackageManager.ResolveInfoFlags.of(flags.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(intent, flags)
        }

        if (resolveInfos.isEmpty()) return emptyList()

        val seen = HashSet<String>(resolveInfos.size)
        val candidates = ArrayList<Pair<PackageInfo, ApplicationInfo>>(resolveInfos.size)
        for (resolveInfo in resolveInfos) {
            val pkgName = resolveInfo.activityInfo?.packageName ?: continue
            if (pkgName == selfPackage || !seen.add(pkgName)) continue
            val info = (if (includePermissions) {
                getPackageInfoCompat(packageManager, pkgName, PackageManager.GET_PERMISSIONS)
            } else {
                null
            }) ?: getPackageInfoCompat(packageManager, pkgName, 0) ?: continue
            val appInfo = info.applicationInfo ?: continue
            candidates.add(info to appInfo)
        }
        return candidates
    }
}
