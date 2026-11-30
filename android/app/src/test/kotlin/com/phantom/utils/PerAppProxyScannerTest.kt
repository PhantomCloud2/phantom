package com.phantom.utils

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.file.Files
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class PerAppProxyScannerTest {

    @Test
    fun skipPrefixRespectsPackageBoundaries() {
        assertTrue(PerAppProxyScanner.shouldSkipPackage("com.nanocloud", "com.nanocloud"))
        assertTrue(PerAppProxyScanner.shouldSkipPackage("com.google", "com.nanocloud"))
        assertTrue(PerAppProxyScanner.shouldSkipPackage("com.google.android.gms", "com.nanocloud"))
        assertTrue(PerAppProxyScanner.shouldSkipPackage("com.android.chrome", "com.nanocloud"))
        assertFalse(PerAppProxyScanner.shouldSkipPackage("com.googlelike.app", "com.nanocloud"))
        assertFalse(PerAppProxyScanner.shouldSkipPackage("com.tencent.mm", "com.nanocloud"))
    }

    @Test
    fun matchesChinaPrefixesAndSdkRulesWithBoundaries() {
        assertTrue(PerAppProxyScanner.matchesChinaPrefix("com.tencent.mm"))
        assertTrue(PerAppProxyScanner.matchesChinaPrefix("com.alipay.android"))
        assertTrue(PerAppProxyScanner.matchesChinaPrefix("com.alibaba.sdk"))
        assertTrue(PerAppProxyScanner.matchesChinaPrefix("com.ali.user"))
        assertTrue(PerAppProxyScanner.matchesChinaPrefix("andes.oplus.service"))
        assertTrue(PerAppProxyScanner.matchesChinaPrefix("com.xingin.xhs"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix("com.align.app"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix("com.mxtech.videoplayer"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix("com.stub.app"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix("s.h.e.l.l.app"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix("com.bybit.app"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix("org.mozilla.firefox"))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix(""))
        assertFalse(PerAppProxyScanner.matchesChinaPrefix(null))

        assertFalse(PerAppProxyScanner.matchesChinaSdkPrefix("com.huawei.hms.PushService"))
        assertFalse(PerAppProxyScanner.matchesChinaSdkPrefix("com.xiaomi.mipush.sdk.PushMessageHandler"))
        assertFalse(PerAppProxyScanner.matchesChinaSdkPrefix("com.tencent.mmkv.MMKV"))
        assertFalse(PerAppProxyScanner.matchesChinaSdkPrefix("com.alibaba.fastjson.JSON"))
        assertFalse(PerAppProxyScanner.matchesChinaSdkPrefix("com.stub.Other"))
        assertTrue(PerAppProxyScanner.matchesChinaSdkPrefix("com.stub.StubApp"))
        assertTrue(PerAppProxyScanner.matchesChinaSdkPrefix("s.h.e.l.l.StubApp"))
        assertTrue(PerAppProxyScanner.matchesChinaSdkPrefix("com.umeng.analytics.MobclickAgent"))
    }

    @Test
    fun bybitWithOemPushAndOpenSourceSdksIsNotMisclassified() {
        val dir = Files.createTempDirectory("per_app_scanner_test").toFile()
        try {
            val dex = buildMinimalDex(
                listOf(
                    "Lcom/bybit/app/MainActivity;",
                    "Lcom/huawei/hms/push/HmsMessaging;",
                    "Lcom/xiaomi/mipush/sdk/MiPushClient;",
                    "Lcom/tencent/mmkv/MMKV;",
                    "Lcom/alibaba/fastjson/JSON;",
                    "Lcom/align/MathHelper;",
                    "Lcom/mxtech/VideoHelper;",
                )
            )
            val baseApk = buildTempZipApk(dir, "base.apk", mapOf("classes.dex" to dex))

            val isChina = PerAppProxyScanner.evaluateChinaPackage(
                packageName = "com.bybit.app",
                selfPackageName = "com.nanocloud",
                componentNames = sequenceOf(
                    "com.huawei.hms.support.api.push.service.HmsMsgService",
                    "com.xiaomi.mipush.sdk.PushMessageHandler",
                    "com.coloros.mcssdk.PushService",
                    "com.vivo.push.sdk.service.CommandClientService",
                ),
                baseApk = baseApk,
            )
            assertFalse(isChina)
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun firebaseComponentOrApkEntryExemptsGlobalAppsBeforeSdkOrComponentMatch() {
        val dir = Files.createTempDirectory("per_app_firebase_test").toFile()
        try {
            // Firebase component in Manifest exempts even when China SDK component is present
            val byFirebaseComponent = PerAppProxyScanner.evaluateChinaPackage(
                packageName = "com.bybit.app",
                selfPackageName = "com.nanocloud",
                componentNames = sequenceOf(
                    "com.tencent.mm.opensdk.WXCallbackActivity",
                    "com.google.firebase.provider.FirebaseInitProvider",
                ),
                baseApk = null,
            )
            assertFalse(byFirebaseComponent)

            // firebase-*.properties in base APK exempts even when Umeng component is present
            val baseWithFirebase = buildTempZipApk(
                dir,
                "base_fb.apk",
                mapOf("firebase-messaging.properties" to ByteArray(0))
            )
            val byBaseApkFirebase = PerAppProxyScanner.evaluateChinaPackage(
                packageName = "com.bybit.app",
                selfPackageName = "com.nanocloud",
                componentNames = sequenceOf("com.umeng.analytics.MobclickAgent"),
                baseApk = baseWithFirebase,
            )
            assertFalse(byBaseApkFirebase)

            // firebase-*.properties in split APK also exempts
            val baseWithoutFirebase = buildTempZipApk(
                dir,
                "base_plain.apk",
                mapOf("classes.dex" to buildMinimalDex(listOf("Lcom/bybit/app/App;")))
            )
            val splitWithFirebase = buildTempZipApk(
                dir,
                "split_config.apk",
                mapOf("firebase-analytics.properties" to ByteArray(0))
            )
            val bySplitApkFirebase = PerAppProxyScanner.evaluateChinaPackage(
                packageName = "com.bybit.app",
                selfPackageName = "com.nanocloud",
                componentNames = sequenceOf("com.umeng.analytics.MobclickAgent"),
                baseApk = baseWithoutFirebase,
                splitApks = listOf(splitWithFirebase),
            )
            assertFalse(bySplitApkFirebase)
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun oversizedDexDoesNotFalsePositiveAsChinaApp() {
        val dir = Files.createTempDirectory("per_app_largedex_test").toFile()
        try {
            val oversizedDex = ByteArray(16_000_001)
            val baseApk = buildTempZipApk(
                dir,
                "large.apk",
                mapOf("classes.dex" to oversizedDex)
            )
            val isChina = PerAppProxyScanner.evaluateChinaPackage(
                packageName = "com.bybit.app",
                selfPackageName = "com.nanocloud",
                componentNames = emptySequence(),
                baseApk = baseApk,
            )
            assertFalse(isChina)
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun corruptSplitApkDoesNotSuppressDetectedChinaSdkComponent() {
        val dir = Files.createTempDirectory("per_app_corrupt_split_test").toFile()
        try {
            val baseApk = buildTempZipApk(
                dir,
                "base.apk",
                mapOf("classes.dex" to buildMinimalDex(listOf("Lcom/example/Main;")))
            )
            val corruptSplit = File(dir, "split_corrupt.apk").apply {
                writeText("not-a-valid-zip")
            }
            val isChina = PerAppProxyScanner.evaluateChinaPackage(
                packageName = "com.domestic.sdkapp",
                selfPackageName = "com.nanocloud",
                componentNames = sequenceOf("com.umeng.analytics.MobclickAgent"),
                baseApk = baseApk,
                splitApks = listOf(corruptSplit),
            )
            assertTrue(isChina)
        } finally {
            dir.deleteRecursively()
        }
    }

    @Test
    fun detectsMainlandChinaAppsAndPackersAccurately() {
        val dir = Files.createTempDirectory("per_app_china_test").toFile()
        try {
            // Known mainland package prefixes match even with Firebase
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.tencent.mm",
                    selfPackageName = "com.nanocloud",
                    componentNames = sequenceOf("com.google.firebase.provider.FirebaseInitProvider"),
                    baseApk = null,
                )
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.xiaomi.shop",
                    selfPackageName = "com.nanocloud",
                    componentNames = emptySequence(),
                    baseApk = null,
                )
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.xingin.xhs",
                    selfPackageName = "com.nanocloud",
                    componentNames = sequenceOf("com.google.firebase.provider.FirebaseInitProvider"),
                    baseApk = null,
                )
            )

            // Unknown package with Umeng DEX class and no Firebase -> true
            val umengApk = buildTempZipApk(
                dir,
                "umeng.apk",
                mapOf("classes.dex" to buildMinimalDex(listOf("Lcom/umeng/analytics/MobclickAgent;")))
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.domestic.app",
                    selfPackageName = "com.nanocloud",
                    componentNames = emptySequence(),
                    baseApk = umengApk,
                )
            )

            // Packed app with s.h.e.l.l.StubApp -> true
            val packedApk = buildTempZipApk(
                dir,
                "packed.apk",
                mapOf("classes.dex" to buildMinimalDex(listOf("Ls/h/e/l/l/StubApp;")))
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.domestic.packed",
                    selfPackageName = "com.nanocloud",
                    componentNames = emptySequence(),
                    baseApk = packedApk,
                )
            )

            // Carrier apps with generic firebase-encoders/annotations/components infra properties -> still true
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.ct.client",
                    selfPackageName = "com.nanocloud",
                    componentNames = emptySequence(),
                    baseApk = null,
                )
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.greenpoint.android.mc10086.activity",
                    selfPackageName = "com.nanocloud",
                    componentNames = emptySequence(),
                    baseApk = null,
                )
            )

            val infraFirebaseApk = buildTempZipApk(
                dir,
                "infra_firebase.apk",
                mapOf(
                    "firebase-annotations.properties" to ByteArray(0),
                    "firebase-components.properties" to ByteArray(0),
                    "firebase-encoders.properties" to ByteArray(0),
                    "firebase-encoders-json.properties" to ByteArray(0),
                    "firebase-encoders-proto.properties" to ByteArray(0),
                    "classes.dex" to buildMinimalDex(listOf("Ls/h/e/l/l/A;")),
                )
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.domestic.mlkitapp",
                    selfPackageName = "com.nanocloud",
                    componentNames = sequenceOf("com.alipay.mobile.common.logging.LogService"),
                    baseApk = infraFirebaseApk,
                )
            )

            // Same-package CN edition (e.g., Hearthstone CN) with residual MessageForwardingService
            // + NetEase components & shell, without FirebaseInitProvider -> true
            val hearthstoneCnApk = buildTempZipApk(
                dir,
                "hearthstone_cn.apk",
                mapOf(
                    "firebase-encoders.properties" to ByteArray(0),
                    "classes.dex" to buildMinimalDex(listOf("Lcom/netease/android/protect/ShellSupporter;")),
                )
            )
            assertTrue(
                PerAppProxyScanner.evaluateChinaPackage(
                    packageName = "com.blizzard.wtcg.hearthstone",
                    selfPackageName = "com.nanocloud",
                    componentNames = sequenceOf(
                        "com.netease.ntunisdk.modules.ngwebviewgeneral.fileprovider.NgWebviewFileProvider",
                        "com.google.firebase.messaging.MessageForwardingService",
                        "com.netease.ntunisdk.modules.ngwebviewgeneral.aidl.NGRemoteService",
                    ),
                    baseApk = hearthstoneCnApk,
                )
            )
        } finally {
            dir.deleteRecursively()
        }
    }

    private fun buildTempZipApk(dir: File, name: String, entries: Map<String, ByteArray>): File {
        val file = File(dir, name)
        ZipOutputStream(file.outputStream()).use { zos ->
            for ((entryName, bytes) in entries) {
                zos.putNextEntry(ZipEntry(entryName))
                zos.write(bytes)
                zos.closeEntry()
            }
        }
        return file
    }

    private fun buildMinimalDex(classDescriptors: List<String>): ByteArray {
        val count = classDescriptors.size
        val stringIdsOff = 112
        val typeIdsOff = stringIdsOff + count * 4
        val classDefsOff = typeIdsOff + count * 4
        val stringDataStart = classDefsOff + count * 32

        val stringDataStream = ByteArrayOutputStream()
        val stringOffsets = IntArray(count)
        for (i in 0 until count) {
            stringOffsets[i] = stringDataStart + stringDataStream.size()
            val bytes = classDescriptors[i].toByteArray(Charsets.UTF_8)
            var remaining = classDescriptors[i].length
            do {
                var byte = remaining and 0x7F
                remaining = remaining ushr 7
                if (remaining != 0) byte = byte or 0x80
                stringDataStream.write(byte)
            } while (remaining != 0)
            stringDataStream.write(bytes)
            stringDataStream.write(0)
        }

        val totalSize = stringDataStart + stringDataStream.size()
        val buffer = ByteBuffer.allocate(totalSize).order(ByteOrder.LITTLE_ENDIAN)
        buffer.put("dex\n035\u0000".toByteArray(Charsets.US_ASCII))
        buffer.position(32)
        buffer.putInt(totalSize)
        buffer.putInt(112)
        buffer.putInt(0x12345678)
        buffer.position(56)
        buffer.putInt(count)
        buffer.putInt(stringIdsOff)
        buffer.putInt(count)
        buffer.putInt(typeIdsOff)
        buffer.position(96)
        buffer.putInt(count)
        buffer.putInt(classDefsOff)

        buffer.position(stringIdsOff)
        for (off in stringOffsets) buffer.putInt(off)
        buffer.position(typeIdsOff)
        for (i in 0 until count) buffer.putInt(i)
        for (i in 0 until count) {
            buffer.position(classDefsOff + i * 32)
            buffer.putInt(i)
        }
        buffer.position(stringDataStart)
        buffer.put(stringDataStream.toByteArray())
        return buffer.array()
    }
}
