package com.phantom.utils

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

class DexClassScannerTest {

    private val samplePrefixes = listOf(
        "com.tencent",
        "com.ali",
        "com.alibaba",
        "com.alipay",
        "com.mx",
        "s.h.e.l.l",
        "andes.oplus",
        "cn.wps",
    )

    @Test
    fun matchesChinaSdkClassPrefix() {
        val dex = buildMinimalDex(listOf("Lcom/example/MainActivity;", "Lcom/tencent/mm/opensdk/WXApi;"))
        assertTrue(DexClassScanner.hasMatchingClass(dex, samplePrefixes))
    }

    @Test
    fun matchesInnerClassDollarSeparator() {
        val dex = buildMinimalDex(listOf("Lcom/mx\$Inner;"))
        assertTrue(DexClassScanner.hasMatchingClass(dex, samplePrefixes))
    }

    @Test
    fun matchesPackerShellPrefix() {
        val dex = buildMinimalDex(listOf("Ls/h/e/l/l/StubApp;"))
        assertTrue(DexClassScanner.hasMatchingClass(dex, samplePrefixes))
    }

    @Test
    fun matchesSubsumedAndNonComPrefixes() {
        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/ali/user/Auth;")), samplePrefixes))
        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/alibaba/fastjson/JSON;")), samplePrefixes))
        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/alipay/sdk/PayTask;")), samplePrefixes))
        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Landes/oplus/Service;")), samplePrefixes))
        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcn/wps/moffice/Main;")), samplePrefixes))
    }

    @Test
    fun enforcesSegmentBoundariesAndExclusionTrie() {
        val prefixTrie = DexClassScanner.compilePrefixes(samplePrefixes)
        val excludeTrie = DexClassScanner.compilePrefixes(
            listOf("com.tencent.mmkv", "com.alibaba.fastjson")
        )

        assertFalse(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/align/Foo;")), prefixTrie, excludeTrie))
        assertFalse(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/mxtech/Player;")), prefixTrie, excludeTrie))
        assertFalse(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/mx测试/Foo;")), prefixTrie, excludeTrie))
        assertFalse(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/tencent/mmkv/MMKV;")), prefixTrie, excludeTrie))
        assertFalse(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/alibaba/fastjson/JSON;")), prefixTrie, excludeTrie))

        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/tencent/mm/opensdk/WXApi;")), prefixTrie, excludeTrie))
        assertTrue(DexClassScanner.hasMatchingClass(buildMinimalDex(listOf("Lcom/alibaba/sdk/A;")), prefixTrie, excludeTrie))
    }

    @Test
    fun returnsFalseForNonMatchingClasses() {
        val dex = buildMinimalDex(
            listOf(
                "Lcom/example/app/MainActivity;",
                "Landroidx/core/app/ComponentActivity;",
                "Lkotlin/collections/CollectionsKt;",
                "Ljava/lang/String;",
                "Lcom/google/firebase/FirebaseApp;",
            )
        )
        assertFalse(DexClassScanner.hasMatchingClass(dex, samplePrefixes))
        assertFalse(DexClassScanner.hasMatchingClass(dex, emptyList()))
    }

    @Test
    fun handlesShortAndCorruptDexSafely() {
        assertFalse(DexClassScanner.hasMatchingClass(ByteArray(0), samplePrefixes))
        assertFalse(DexClassScanner.hasMatchingClass(ByteArray(64), samplePrefixes))

        val badMagic = buildMinimalDex(listOf("Lcom/tencent/mm/App;")).also { it[0] = 'x'.code.toByte() }
        assertFalse(DexClassScanner.hasMatchingClass(badMagic, samplePrefixes))

        val badBounds = buildMinimalDex(listOf("Lcom/tencent/mm/App;"))
        ByteBuffer.wrap(badBounds).order(ByteOrder.LITTLE_ENDIAN).putInt(96, 999999)
        assertFalse(DexClassScanner.hasMatchingClass(badBounds, samplePrefixes))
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
            writeUleb128(stringDataStream, classDescriptors[i].length)
            stringDataStream.write(bytes)
            stringDataStream.write(0)
        }

        val totalSize = stringDataStart + stringDataStream.size()
        val buffer = ByteBuffer.allocate(totalSize).order(ByteOrder.LITTLE_ENDIAN)

        // Header
        buffer.put("dex\n035\u0000".toByteArray(Charsets.US_ASCII))
        buffer.position(32)
        buffer.putInt(totalSize)
        buffer.putInt(112) // header_size
        buffer.putInt(0x12345678) // endian_tag
        buffer.position(56)
        buffer.putInt(count) // string_ids_size
        buffer.putInt(stringIdsOff)
        buffer.putInt(count) // type_ids_size
        buffer.putInt(typeIdsOff)
        buffer.position(96)
        buffer.putInt(count) // class_defs_size
        buffer.putInt(classDefsOff)

        // string_ids
        buffer.position(stringIdsOff)
        for (off in stringOffsets) {
            buffer.putInt(off)
        }

        // type_ids (1:1 with string_ids)
        buffer.position(typeIdsOff)
        for (i in 0 until count) {
            buffer.putInt(i)
        }

        // class_defs (32 bytes each, class_idx at offset 0)
        buffer.position(classDefsOff)
        for (i in 0 until count) {
            buffer.position(classDefsOff + i * 32)
            buffer.putInt(i)
        }

        buffer.position(stringDataStart)
        buffer.put(stringDataStream.toByteArray())
        return buffer.array()
    }

    private fun writeUleb128(out: ByteArrayOutputStream, value: Int) {
        var remaining = value
        do {
            var byte = remaining and 0x7F
            remaining = remaining ushr 7
            if (remaining != 0) {
                byte = byte or 0x80
            }
            out.write(byte)
        } while (remaining != 0)
    }
}
