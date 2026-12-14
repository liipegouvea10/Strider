package com.example.strider.watch

import android.content.Intent
import com.google.android.gms.wearable.*

class WatchReceiverService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        for(event in events) {
            if(event.type!=DataEvent.TYPE_CHANGED || !event.dataItem.uri.path.orEmpty().startsWith("/strider/watch/run/"))continue
            val asset=DataMapItem.fromDataItem(event.dataItem).dataMap.getAsset("envelope")?:continue
            Wearable.getDataClient(this).getFdForAsset(asset).addOnSuccessListener { response ->
                Thread {
                    try {
                        val bytes=response.inputStream.use { stream ->
                            val output=java.io.ByteArrayOutputStream();val buffer=ByteArray(8192)
                            while(true){val count=stream.read(buffer);if(count<0)break;require(output.size()+count<=6_000_000);output.write(buffer,0,count)}
                            output.toByteArray()
                        }
                        WatchInbox.receive(this,bytes)
                        sendBroadcast(Intent("$packageName.WATCH_PENDING").setPackage(packageName))
                    } catch(_:Exception) { /* No ACK: the durable watch outbox retries. */ }
                    finally { response.release() }
                }.start()
            }
        }
    }
}
