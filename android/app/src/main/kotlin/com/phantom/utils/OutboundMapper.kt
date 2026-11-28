package com.phantom.utils

import io.nekohasekai.libbox.OutboundGroup
import io.nekohasekai.libbox.OutboundGroupItem
import org.json.JSONArray
import org.json.JSONObject

data class ParsedOutboundGroup(
    val tag: String,
    val type: String,
    val selected: String,
    val items: List<ParsedOutboundGroupItem>
) {
    fun toJsonObject(): JSONObject = JSONObject().apply {
        put("tag", tag)
        put("type", type)
        put("selected", selected)
        put("items", JSONArray().apply {
            items.forEach { put(it.toJsonObject()) }
        })
    }

    companion object {
        fun fromOutbound(group: OutboundGroup): ParsedOutboundGroup {
            val items = mutableListOf<ParsedOutboundGroupItem>()
            val outboundItems = group.items
            while (outboundItems.hasNext()) {
                items.add(ParsedOutboundGroupItem(outboundItems.next()))
            }
            return ParsedOutboundGroup(group.tag, group.type, group.selected, items)
        }

        fun toJsonArrayString(groups: List<OutboundGroup>): String {
            val array = JSONArray()
            groups.forEach { array.put(fromOutbound(it).toJsonObject()) }
            return array.toString()
        }
    }
}

data class ParsedOutboundGroupItem(
    val tag: String,
    val type: String,
    val urlTestDelay: Int
) {
    constructor(item: OutboundGroupItem) : this(item.tag, item.type, item.urlTestDelay)

    fun toJsonObject(): JSONObject = JSONObject().apply {
        put("tag", tag)
        put("type", type)
        put("url-test-delay", urlTestDelay)
    }
}