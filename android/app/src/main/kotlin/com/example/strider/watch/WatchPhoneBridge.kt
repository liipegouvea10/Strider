package com.example.strider.watch

import android.content.*
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import com.google.android.gms.wearable.*

class WatchPhoneBridge(private val context: Context, messenger: BinaryMessenger) {
    private val channel=MethodChannel(messenger,"strider/watch")
    private val prefs=context.getSharedPreferences("strider_watch_account",Context.MODE_PRIVATE)
    private val receiver=object:BroadcastReceiver(){ override fun onReceive(c:Context,i:Intent){ channel.invokeMethod("pending",null) } }
    init {
        ContextCompat.registerReceiver(context,receiver,IntentFilter("${context.packageName}.WATCH_PENDING"),ContextCompat.RECEIVER_NOT_EXPORTED)
        channel.setMethodCallHandler { call,result ->
            try {
                when(call.method) {
                    "account" -> {
                        val owner=call.argument<String>("owner")?:""
                        require(owner.isEmpty() || owner.matches(Regex("^[a-fA-F0-9-]{36}$")))
                        prefs.edit().putString("owner",owner).apply()
                        val request=PutDataMapRequest.create("/strider/watch/account").apply { dataMap.putString("owner",owner) }.asPutDataRequest().setUrgent()
                        Wearable.getDataClient(context).putDataItem(request).addOnFailureListener { /* Retried at the next app sync. */ }
                        result.success(null)
                    }
                    "pending" -> {
                        val owner=call.argument<String>("owner")?:""
                        require(owner==prefs.getString("owner",null))
                        result.success(WatchInbox.pending(context,owner))
                    }
                    "ack" -> {
                        val owner=call.argument<String>("owner")?:"";val run=call.argument<String>("run_id")?:"";val digest=call.argument<String>("digest")?:""
                        require(owner==prefs.getString("owner",null))
                        if(!WatchInbox.acknowledged(context,owner,run,digest)){result.success(null);return@setMethodCallHandler}
                        val request=PutDataMapRequest.create("/strider/watch/ack/$run").apply {dataMap.putString("owner",owner);dataMap.putString("run_id",run);dataMap.putString("digest",digest)}.asPutDataRequest().setUrgent()
                        Wearable.getDataClient(context).putDataItem(request).addOnSuccessListener {
                            try { WatchInbox.acknowledged(context,owner,run,digest,true);result.success(null) }catch(_:Exception){result.error("ack","Could not persist acknowledgement",null)}
                        }.addOnFailureListener { result.error("offline","Acknowledgement queued for retry",null) }
                    }
                    else -> result.notImplemented()
                }
            }catch(_:Exception){result.error("watch","Watch transfer could not be processed",null)}
        }
    }
    fun close(){try{context.unregisterReceiver(receiver)}catch(_:Exception){};channel.setMethodCallHandler(null)}
}
