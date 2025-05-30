package com.phantom.utils

import com.google.gson.annotations.SerializedName
import io.nekohasekai.libbox.OutboundGroup
import io.nekohasekai.libbox.OutboundGroupItem
import androidx.annotation.Keep

@Keep
data class ParsedOutboundGroup(
    @SerializedName("tag") val tag: String,
    @SerializedName("type") val type: String,
    @SerializedName("selected") val selected: String,
    @SerializedName("items") val items: List<ParsedOutboundGroupItem>
) {
    companion object {
        fun fromOutbound(group: OutboundGroup): ParsedOutboundGroup {
            val items = mutableListOf<ParsedOutboundGroupItem>()
            val outboundItems = group.items
            while (outboundItems.hasNext()) {
                items.add(ParsedOutboundGroupItem(outboundItems.next()))
            }
            return ParsedOutboundGroup(group.tag, group.type, group.selected, items)
        }
    }
}

@Keep
data class ParsedOutboundGroupItem(
    @SerializedName("tag") val tag: String,
    @SerializedName("type") val type: String,
    @SerializedName("url-test-delay") val urlTestDelay: Int
) {
    constructor(item: OutboundGroupItem) : this(item.tag, item.type, item.urlTestDelay)
}