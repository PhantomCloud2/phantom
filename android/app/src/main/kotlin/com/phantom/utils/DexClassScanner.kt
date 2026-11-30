package com.phantom.utils

/**
 * Zero-dependency DEX class descriptor prefix scanner.
 *
 * Parses only the DEX header tables (`string_ids`, `type_ids`, `class_defs`)
 * and checks class descriptors directly in-place against ASCII package prefixes,
 * avoiding full object-graph allocation and short-circuiting on the first match.
 */
object DexClassScanner {
    private const val DEX_HEADER_MIN_SIZE = 112
    private const val ENDIAN_CONSTANT = 0x12345678
    private const val CLASS_DEF_SIZE_BYTES = 32
    private const val BYTE_SLASH = '/'.code.toByte()
    private const val BYTE_DOLLAR = '$'.code.toByte()
    private const val BYTE_DOT = '.'.code.toByte()
    private const val BYTE_SEMI = ';'.code.toByte()
    private const val BYTE_L = 'L'.code.toByte()

    class PrefixTrie internal constructor(
        internal val root: Array<Node?>,
        internal val isEmpty: Boolean
    ) {
        internal class Node(
            var isTerminal: Boolean = false,
            var edges: ByteArray = EMPTY_BYTES,
            var children: Array<Node> = EMPTY_NODES
        ) {
            fun next(b: Byte): Node? {
                val e = edges
                for (i in e.indices) {
                    if (e[i] == b) return children[i]
                }
                return null
            }

            fun getOrPutChild(b: Byte): Node {
                next(b)?.let { return it }
                val child = Node()
                val oldSize = edges.size
                edges = edges.copyOf(oldSize + 1).also { it[oldSize] = b }
                children = Array(oldSize + 1) { if (it < oldSize) children[it] else child }
                return child
            }
        }

        private companion object {
            val EMPTY_BYTES = ByteArray(0)
            val EMPTY_NODES = emptyArray<Node>()
        }
    }

    fun compilePrefixes(prefixes: List<String>): PrefixTrie {
        val root = arrayOfNulls<PrefixTrie.Node>(128)
        var empty = true
        for (prefix in prefixes) {
            if (prefix.isEmpty()) continue
            val bytes = prefix.toByteArray(Charsets.US_ASCII)
            val first = bytes[0].toInt() and 0xFF
            if (first >= 128) continue
            empty = false
            var node = root[first] ?: PrefixTrie.Node().also { root[first] = it }
            for (i in 1 until bytes.size) {
                node = node.getOrPutChild(bytes[i])
            }
            node.isTerminal = true
        }
        return PrefixTrie(root, empty)
    }

    fun hasMatchingClass(dexBytes: ByteArray, prefixes: List<String>): Boolean {
        if (prefixes.isEmpty()) return false
        return hasMatchingClass(dexBytes, compilePrefixes(prefixes), null)
    }

    fun hasMatchingClass(dexBytes: ByteArray, compiledPrefixes: PrefixTrie): Boolean {
        return hasMatchingClass(dexBytes, compiledPrefixes, null)
    }

    fun hasMatchingClass(
        dexBytes: ByteArray,
        compiledPrefixes: PrefixTrie,
        compiledExcludedPrefixes: PrefixTrie?
    ): Boolean {
        if (compiledPrefixes.isEmpty || dexBytes.size < DEX_HEADER_MIN_SIZE) {
            return false
        }
        // Check DEX magic: "dex\n03x\0" / "dex\n04x\0"
        if (dexBytes[0] != 'd'.code.toByte() ||
            dexBytes[1] != 'e'.code.toByte() ||
            dexBytes[2] != 'x'.code.toByte() ||
            dexBytes[3] != '\n'.code.toByte() ||
            dexBytes[7] != 0.toByte()
        ) {
            return false
        }
        if (readUIntLE(dexBytes, 40) != ENDIAN_CONSTANT.toLong()) {
            return false
        }

        val fileLen = dexBytes.size.toLong()
        val stringIdsSize = readUIntLE(dexBytes, 56)
        val stringIdsOff = readUIntLE(dexBytes, 60)
        val typeIdsSize = readUIntLE(dexBytes, 64)
        val typeIdsOff = readUIntLE(dexBytes, 68)
        val classDefsSize = readUIntLE(dexBytes, 96)
        val classDefsOff = readUIntLE(dexBytes, 100)

        if (classDefsSize == 0L || typeIdsSize == 0L || stringIdsSize == 0L) {
            return false
        }
        if (stringIdsOff + stringIdsSize * 4L > fileLen ||
            typeIdsOff + typeIdsSize * 4L > fileLen ||
            classDefsOff + classDefsSize * CLASS_DEF_SIZE_BYTES > fileLen
        ) {
            return false
        }

        val strOffBase = stringIdsOff.toInt()
        val typeOffBase = typeIdsOff.toInt()
        val classOffBase = classDefsOff.toInt()
        val classCount = classDefsSize.toInt()

        for (i in 0 until classCount) {
            val classIdx = readUIntLE(dexBytes, classOffBase + i * CLASS_DEF_SIZE_BYTES)
            if (classIdx >= typeIdsSize) continue

            val descriptorIdx = readUIntLE(dexBytes, typeOffBase + classIdx.toInt() * 4)
            if (descriptorIdx >= stringIdsSize) continue

            val stringDataOff = readUIntLE(dexBytes, strOffBase + descriptorIdx.toInt() * 4)
            if (stringDataOff >= fileLen) continue

            var pos = skipUleb128(dexBytes, stringDataOff.toInt())
            if (pos < 0 || pos >= dexBytes.size) continue
            if (dexBytes[pos] != BYTE_L) continue
            pos++ // skip leading 'L'
            if (pos >= dexBytes.size) continue

            if (matchesPrefix(dexBytes, pos, compiledPrefixes)) {
                if (compiledExcludedPrefixes == null ||
                    compiledExcludedPrefixes.isEmpty ||
                    !matchesPrefix(dexBytes, pos, compiledExcludedPrefixes)
                ) {
                    return true
                }
            }
        }
        return false
    }

    private fun isDescriptorBoundary(dexBytes: ByteArray, nextIdx: Int, len: Int): Boolean {
        if (nextIdx >= len) return true
        val b = dexBytes[nextIdx]
        return b == 0.toByte() || b == BYTE_SLASH || b == BYTE_DOLLAR || b == BYTE_DOT || b == BYTE_SEMI
    }

    private fun matchesPrefix(
        dexBytes: ByteArray,
        start: Int,
        trie: PrefixTrie
    ): Boolean {
        val len = dexBytes.size
        val firstRaw = dexBytes[start]
        if (firstRaw <= 0.toByte() || firstRaw == BYTE_SEMI) return false
        val firstNorm = if (firstRaw == BYTE_SLASH || firstRaw == BYTE_DOLLAR) BYTE_DOT else firstRaw
        var node = trie.root[firstNorm.toInt()] ?: return false
        if (node.isTerminal && isDescriptorBoundary(dexBytes, start + 1, len)) return true

        var idx = start + 1
        while (idx < len) {
            val raw = dexBytes[idx]
            if (raw <= 0.toByte() || raw == BYTE_SEMI) return false
            val norm = if (raw == BYTE_SLASH || raw == BYTE_DOLLAR) BYTE_DOT else raw
            node = node.next(norm) ?: return false
            if (node.isTerminal && isDescriptorBoundary(dexBytes, idx + 1, len)) return true
            idx++
        }
        return false
    }

    private fun skipUleb128(bytes: ByteArray, offset: Int): Int {
        var pos = offset
        val limit = bytes.size
        var count = 0
        while (pos < limit && count < 5) {
            val b = bytes[pos].toInt() and 0xFF
            pos++
            count++
            if ((b and 0x80) == 0) {
                return pos
            }
        }
        return -1
    }

    private fun readUIntLE(bytes: ByteArray, offset: Int): Long {
        return (bytes[offset].toLong() and 0xFF) or
            ((bytes[offset + 1].toLong() and 0xFF) shl 8) or
            ((bytes[offset + 2].toLong() and 0xFF) shl 16) or
            ((bytes[offset + 3].toLong() and 0xFF) shl 24)
    }
}
