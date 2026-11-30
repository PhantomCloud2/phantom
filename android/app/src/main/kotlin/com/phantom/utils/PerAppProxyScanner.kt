package com.phantom.utils

import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import com.phantom.Application
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import java.util.zip.ZipEntry
import java.util.zip.ZipFile

object PerAppProxyScanner {
    private const val TAG = "PerAppProxyScanner"
    private const val MAX_DEX_BYTES_BEFORE_MATCH = 16_000_000
    private const val SCAN_CONCURRENCY = 4
    private const val PROGRESS_THROTTLE_MS = 60L

    private val skipPrefixList = listOf(
        "com.google",
        "com.android.chrome",
        "com.android.vending",
        "com.microsoft",
        "com.apple",
        "com.zhiliaoapp.musically",
        "com.android.providers.downloads",
    )

    private val firebaseComponentPrefixes = listOf(
        "com.google.firebase.provider.FirebaseInitProvider",
        "com.google.firebase.messaging.FirebaseMessagingService",
    )

    // Generic Google/Jetpack/MLKit infrastructure artifacts frequently bundled by domestic apps.
    private val nonProductFirebaseEntryPrefixes = listOf(
        "firebase-annotations",
        "firebase-components",
        "firebase-encoders",
    )

    // Shared prefixes matched both as app packageName and as embedded SDK/component classes.
    private val chinaCorePrefixes = listOf(
        "com.tencent",
        "com.alibaba",
        "com.alipay",
        "com.aliyun",
        "com.ali",
        "com.umeng",
        "com.qihoo",
        "com.amap",
        "com.sina",
        "com.weibo",
        "com.taobao",
        "com.netease",
        "com.mx",
        "com.qq.e",
        "com.baidu",
        "com.bytedance",
        "com.bugly",
        "com.unionpay",
        "cn.wps",
    )

    // Package-only prefixes: OEM namespaces and unambiguous mainland-China apps (even if bundled with Firebase).
    private val chinaAppOnlyPackagePrefixes = listOf(
        "com.vivo",
        "com.xiaomi",
        "com.huawei",
        "com.miui",
        "com.oppo",
        "com.coloros",
        "com.iqoo",
        "com.meizu",
        "com.gionee",
        "cn.nubia",
        "com.oplus",
        "andes.oplus",
        "com.eg.android.AlipayGphone",
        "com.ss.android.ugc.aweme",
        "com.xingin.xhs",
        "com.sankuai.meituan",
        "com.jingdong",
        "com.xunmeng.pinduoduo",
        "tv.danmaku.bili",
        "com.smile.gifmaker",
        "com.zhihu.android",
        "com.autonavi",
        "com.sdu.didi.psnger",
        "com.dianping",
        "com.dragon.read",
        "me.ele",
        "com.kuaishou",
        "com.ct.client",
        "com.greenpoint.android.mc10086",
    )

    // Packer/shell prefixes matched only inside Manifest components and DEX classes.
    private val chinaPackerSdkPrefixes = listOf(
        "com.secneo",
        "s.h.e.l.l",
        "com.stub.StubApp",
        "com.kiwisec",
        "com.secshell",
        "com.wrapper.proxyapplication",
        "cn.securitystack",
        "com.mogosec",
        "com.secoen",
    )

    private val chinaAppPackagePrefixes = chinaCorePrefixes + chinaAppOnlyPackagePrefixes
    private val chinaSdkScanPrefixes = chinaCorePrefixes + chinaPackerSdkPrefixes

    // Globally used open-source libraries under Chinese company namespaces.
    private val chinaSdkIgnorePrefixes = listOf(
        "com.tencent.mmkv",
        "com.alibaba.fastjson",
        "com.alibaba.fastjson2",
        "com.alibaba.android.arouter",
    )

    private val compiledChinaSdkPrefixes by lazy {
        DexClassScanner.compilePrefixes(chinaSdkScanPrefixes)
    }

    private val compiledChinaSdkIgnorePrefixes by lazy {
        DexClassScanner.compilePrefixes(chinaSdkIgnorePrefixes)
    }

    fun shouldSkipPackage(packageName: String, selfPackageName: String): Boolean {
        if (packageName == selfPackageName) return true
        return matchesPrefixWithBoundary(packageName, skipPrefixList)
    }

    fun matchesPrefixWithBoundary(name: String?, prefixes: List<String>): Boolean {
        if (name.isNullOrEmpty()) return false
        for (prefix in prefixes) {
            if (name.startsWith(prefix)) {
                if (name.length == prefix.length) return true
                val next = name[prefix.length]
                if (next == '.' || next == '$') return true
            }
        }
        return false
    }

    fun matchesChinaPrefix(name: String?): Boolean {
        return matchesPrefixWithBoundary(name, chinaAppPackagePrefixes)
    }

    fun matchesChinaSdkPrefix(name: String?): Boolean {
        return matchesPrefixWithBoundary(name, chinaSdkScanPrefixes) &&
            !matchesPrefixWithBoundary(name, chinaSdkIgnorePrefixes)
    }

    private fun isFirebaseComponent(name: String?): Boolean {
        return matchesPrefixWithBoundary(name, firebaseComponentPrefixes)
    }

    internal fun isFirebaseProductEntry(entryName: String): Boolean {
        if (!entryName.startsWith("firebase-")) return false
        for (ignored in nonProductFirebaseEntryPrefixes) {
            if (entryName.startsWith(ignored)) return false
        }
        return true
    }

    suspend fun scanChinaApps(
        targetPackages: Set<String>? = null,
        onProgress: ((current: Int, total: Int) -> Unit)? = null
    ): Set<String> = withContext(Dispatchers.IO) {
        val installed = getInstalledPackagesCompat(0)
        val packagesToScan = if (targetPackages.isNullOrEmpty()) {
            installed
        } else {
            installed.filter { it.packageName in targetPackages }
        }
        scanChinaPackages(packagesToScan, onProgress)
    }

    suspend fun scanChinaPackages(
        packages: List<PackageInfo>,
        onProgress: ((current: Int, total: Int) -> Unit)? = null
    ): Set<String> = withContext(Dispatchers.IO) {
        if (packages.isEmpty()) {
            onProgress?.invoke(0, 0)
            return@withContext emptySet()
        }
        val total = packages.size
        val semaphore = Semaphore(SCAN_CONCURRENCY)
        val completed = AtomicInteger(0)
        val lastEmitMs = AtomicLong(0L)
        val chinaApps = HashSet<String>()

        coroutineScope {
            packages.map { packageInfo ->
                async {
                    semaphore.withPermit {
                        if (scanChinaPackage(packageInfo)) {
                            synchronized(chinaApps) {
                                chinaApps.add(packageInfo.packageName)
                            }
                        }
                    }
                    if (onProgress != null) {
                        val current = completed.incrementAndGet()
                        val now = System.currentTimeMillis()
                        val prev = lastEmitMs.get()
                        if (current == total || now - prev >= PROGRESS_THROTTLE_MS) {
                            if (lastEmitMs.compareAndSet(prev, now) || current == total) {
                                onProgress.invoke(current, total)
                            }
                        }
                    }
                }
            }.awaitAll()
        }
        chinaApps
    }

    fun scanSinglePackage(packageName: String): Boolean? {
        val packageInfo = getPackageInfoCompat(packageName, 0) ?: return null
        return scanChinaPackage(packageInfo)
    }

    fun scanChinaPackage(packageInfo: PackageInfo): Boolean {
        val packageName = packageInfo.packageName
        if (shouldSkipPackage(packageName, Application.application.packageName)) {
            return false
        }
        if (matchesChinaPrefix(packageName)) {
            return true
        }
        try {
            val appInfo = packageInfo.applicationInfo ?: return false
            val disabledFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                PackageManager.MATCH_DISABLED_COMPONENTS
            } else {
                @Suppress("DEPRECATION")
                PackageManager.GET_DISABLED_COMPONENTS
            }
            val componentFlags = PackageManager.GET_ACTIVITIES or
                PackageManager.GET_SERVICES or
                PackageManager.GET_RECEIVERS or
                PackageManager.GET_PROVIDERS or
                disabledFlag

            // Prefer PackageManager cache to avoid redundant APK archive parsing.
            val componentInfo = getPackageInfoCompat(packageName, componentFlags)
                ?: getPackageArchiveInfoCompat(appInfo.publicSourceDir, appInfo.splitPublicSourceDirs, componentFlags)

            // Providers first so FirebaseInitProvider short-circuits before scanning large activity lists.
            val componentNames = sequence {
                componentInfo?.providers?.forEach { yield(it.name) }
                componentInfo?.services?.forEach { yield(it.name) }
                componentInfo?.receivers?.forEach { yield(it.name) }
                componentInfo?.activities?.forEach { yield(it.name) }
            }
            val baseApk = appInfo.publicSourceDir?.let(::File)
            val splitApks = appInfo.splitPublicSourceDirs?.map(::File).orEmpty()

            return evaluatePackageArtifacts(
                componentNames = componentNames,
                baseApk = baseApk,
                splitApks = splitApks,
            )
        } catch (e: Exception) {
            Log.e(TAG, "Error scanning package $packageName", e)
        }
        return false
    }

    internal fun evaluateChinaPackage(
        packageName: String,
        selfPackageName: String,
        componentNames: Sequence<String?>,
        baseApk: File?,
        splitApks: List<File> = emptyList()
    ): Boolean {
        if (shouldSkipPackage(packageName, selfPackageName)) {
            return false
        }
        if (matchesChinaPrefix(packageName)) {
            return true
        }
        return evaluatePackageArtifacts(componentNames, baseApk, splitApks)
    }

    private fun evaluatePackageArtifacts(
        componentNames: Sequence<String?>,
        baseApk: File?,
        splitApks: List<File>
    ): Boolean {
        var hasChinaSdkComponent = false
        for (name in componentNames) {
            if (isFirebaseComponent(name)) {
                return false
            }
            if (!hasChinaSdkComponent && matchesChinaSdkPrefix(name)) {
                hasChinaSdkComponent = true
            }
        }

        if (baseApk == null || !baseApk.isFile) {
            return !hasFirebaseEntryInApks(splitApks) && hasChinaSdkComponent
        }

        ZipFile(baseApk).use { zip ->
            val dexEntries = ArrayList<ZipEntry>(4)
            val entries = zip.entries()
            while (entries.hasMoreElements()) {
                val entry = entries.nextElement()
                val name = entry.name
                if (isFirebaseProductEntry(name)) {
                    return false
                }
                if (name.startsWith("classes") && name.endsWith(".dex")) {
                    dexEntries.add(entry)
                }
            }
            if (hasFirebaseEntryInApks(splitApks)) {
                return false
            }
            if (hasChinaSdkComponent) {
                return true
            }
            for (dexEntry in dexEntries) {
                if (dexEntry.size > MAX_DEX_BYTES_BEFORE_MATCH) {
                    continue
                }
                val dexBytes = zip.getInputStream(dexEntry).use { input ->
                    readCappedBytes(input, dexEntry.size, MAX_DEX_BYTES_BEFORE_MATCH)
                } ?: continue
                if (DexClassScanner.hasMatchingClass(
                        dexBytes,
                        compiledChinaSdkPrefixes,
                        compiledChinaSdkIgnorePrefixes
                    )
                ) {
                    return true
                }
            }
        }
        return false
    }

    private fun hasFirebaseEntryInApks(apks: List<File>): Boolean {
        for (apk in apks) {
            if (!apk.isFile) continue
            val hasFirebase = runCatching {
                ZipFile(apk).use { zip ->
                    val entries = zip.entries()
                    while (entries.hasMoreElements()) {
                        if (isFirebaseProductEntry(entries.nextElement().name)) {
                            return@use true
                        }
                    }
                    false
                }
            }.getOrDefault(false)
            if (hasFirebase) {
                return true
            }
        }
        return false
    }

    private fun readCappedBytes(
        input: InputStream,
        expectedSize: Long,
        maxBytes: Int
    ): ByteArray? {
        if (expectedSize in 1..maxBytes.toLong()) {
            val exact = expectedSize.toInt()
            val buf = ByteArray(exact)
            var total = 0
            while (total < exact) {
                val read = input.read(buf, total, exact - total)
                if (read <= 0) {
                    return if (total == exact) buf else buf.copyOf(total)
                }
                total += read
            }
            val extra = input.read()
            if (extra == -1) {
                return buf
            }
            if (exact + 1 > maxBytes) {
                return null
            }
            val out = ByteArrayOutputStream(minOf(maxBytes, exact + 32768))
            out.write(buf)
            out.write(extra)
            return drainCapped(input, out, exact + 1, maxBytes)
        }
        return drainCapped(input, ByteArrayOutputStream(32768), 0, maxBytes)
    }

    private fun drainCapped(
        input: InputStream,
        out: ByteArrayOutputStream,
        initialTotal: Int,
        maxBytes: Int
    ): ByteArray? {
        val buffer = ByteArray(8192)
        var total = initialTotal
        while (true) {
            val read = input.read(buffer)
            if (read <= 0) break
            total += read
            if (total > maxBytes) {
                return null
            }
            out.write(buffer, 0, read)
        }
        return out.toByteArray()
    }

    private fun getInstalledPackagesCompat(flags: Int): List<PackageInfo> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Application.packageManager.getInstalledPackages(PackageManager.PackageInfoFlags.of(flags.toLong()))
        } else {
            @Suppress("DEPRECATION")
            Application.packageManager.getInstalledPackages(flags)
        }
    }

    private fun getPackageInfoCompat(packageName: String, flags: Int): PackageInfo? {
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Application.packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(flags.toLong())
                )
            } else {
                @Suppress("DEPRECATION")
                Application.packageManager.getPackageInfo(packageName, flags)
            }
        }.getOrNull()
    }

    private fun getPackageArchiveInfoCompat(
        publicSourceDir: String?,
        splitPublicSourceDirs: Array<String>?,
        flags: Int
    ): PackageInfo? {
        if (publicSourceDir.isNullOrEmpty()) return null
        val archivePath = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !splitPublicSourceDirs.isNullOrEmpty()) {
            File(publicSourceDir).parent ?: publicSourceDir
        } else {
            publicSourceDir
        }
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Application.packageManager.getPackageArchiveInfo(
                    archivePath,
                    PackageManager.PackageInfoFlags.of(flags.toLong())
                )
            } else {
                @Suppress("DEPRECATION")
                Application.packageManager.getPackageArchiveInfo(archivePath, flags)
            }
        }.getOrNull()
    }
}
