package com.felipegouvea.strider.watch

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.net.Uri
import com.google.android.gms.wearable.*
import org.json.JSONObject
import java.io.File
import java.security.*
import java.security.spec.ECGenParameterSpec
import java.util.UUID

object WatchOutbox {
 private const val alias="strider-watch-sign-v1"
 private fun prefs(c:Context)=c.getSharedPreferences("watch-identity",Context.MODE_PRIVATE)
 fun device(c:Context):String {var id=prefs(c).getString("device",null);if(id==null){id=UUID.randomUUID().toString();prefs(c).edit().putString("device",id).commit()};return id}
 fun owner(c:Context)=prefs(c).getString("owner",null)
 fun queue(c:Context)=File(c.filesDir,"outbox-v1").apply{mkdirs()}
 fun setOwner(c:Context,value:String){
  if(!value.matches(Regex("^[a-fA-F0-9-]{36}$")) && value.isNotEmpty())return
  if((queue(c).listFiles()?.isNotEmpty()==true||File(c.filesDir,"active-watch.json").exists())&&value!=owner(c))return
  prefs(c).edit().putString("owner",value.ifEmpty{null}).commit()
 }
 private fun pair():KeyPair {
  val store=KeyStore.getInstance("AndroidKeyStore").apply{load(null)}
  if(!store.containsAlias(alias)){val gen=KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC,"AndroidKeyStore");gen.initialize(KeyGenParameterSpec.Builder(alias,KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY).setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1")).setDigests(KeyProperties.DIGEST_SHA256).build());gen.generateKeyPair()}
  return KeyPair(store.getCertificate(alias).publicKey,store.getKey(alias,null) as PrivateKey)
 }
 fun save(c:Context,payload:JSONObject):File {
  check((queue(c).listFiles()?.size?:0)<100){"Fila cheia. Sincronize com o celular."}
  val bytes=payload.toString().toByteArray(Charsets.UTF_8);require(bytes.size<=4_000_000)
  val key=pair();val signer=Signature.getInstance("SHA256withECDSA").apply{initSign(key.private);update(bytes)}
  val envelope=JSONObject().put("payload",Base64.encodeToString(bytes,Base64.NO_WRAP)).put("signature",Base64.encodeToString(rawSignature(signer.sign()),Base64.NO_WRAP)).put("public_key",Base64.encodeToString(key.public.encoded,Base64.NO_WRAP))
  val f=File(queue(c),payload.getString("run_id")+".json");check(!f.exists()){"Treino já está na fila."};RecordedWorkout.atomic(f,envelope.toString().toByteArray());return f
 }
 fun flush(c:Context){
  for(file in queue(c).listFiles()?.filter{it.extension=="json"}?:emptyList()){
   try { val req=PutDataMapRequest.create("/strider/watch/run/${file.nameWithoutExtension}").apply{dataMap.putAsset("envelope",Asset.createFromBytes(file.readBytes()))}.asPutDataRequest().setUrgent()
   Wearable.getDataClient(c).putDataItem(req).addOnFailureListener { /* Kept on disk and in Data Layer until server acknowledgement. */ }
   }catch(_:Exception){ /* Concurrent ACK or temporary storage failure; original stays on disk. */ }
  }
 }
 fun refreshAccount(c:Context){Wearable.getDataClient(c).dataItems.addOnSuccessListener { data ->try{for(item in data){if(item.uri.path=="/strider/watch/account")setOwner(c,DataMapItem.fromDataItem(item).dataMap.getString("owner")?:"")}}finally{data.release()}}}
 fun acknowledge(c:Context,owner:String,run:String,digest:String){
  if(!run.matches(Regex("^[a-fA-F0-9-]{36}$")))return
  val f=File(queue(c),"$run.json");if(!f.exists())return
  val payload=Base64.decode(JSONObject(f.readText()).getString("payload"),Base64.DEFAULT)
  val data=JSONObject(String(payload,Charsets.UTF_8));val hash=MessageDigest.getInstance("SHA-256").digest(payload).joinToString(""){"%02x".format(it)}
  if(data.optString("owner")!=owner||hash!=digest)return
  check(f.delete())
  Wearable.getDataClient(c).deleteDataItems(Uri.parse("wear://*/strider/watch/run/$run"),DataClient.FILTER_LITERAL)
  refreshAccount(c)
 }
 private fun rawSignature(der:ByteArray):ByteArray {
  var pos=0
  fun next():Int=der[pos++].toInt() and 255
  fun length():Int{var l=next();if(l and 128!=0){val count=l and 127;l=0;repeat(count){l=(l shl 8) or next()}};return l}
  require(next()==48);length();val raw=ByteArray(64)
  repeat(2){part->require(next()==2);val count=length();val v=der.copyOfRange(pos,pos+count).dropWhile{it==0.toByte()}.toByteArray();pos+=count;require(v.size<=32);v.copyInto(raw,part*32+32-v.size)}
  return raw
 }
}
class WatchLinkService:WearableListenerService(){
 override fun onDataChanged(events:DataEventBuffer){
  for(event in events){if(event.type!=DataEvent.TYPE_CHANGED)continue;val path=event.dataItem.uri.path?:continue;val data=DataMapItem.fromDataItem(event.dataItem).dataMap
   if(path=="/strider/watch/account")WatchOutbox.setOwner(this,data.getString("owner")?:"")
   if(path.startsWith("/strider/watch/ack/")){try{WatchOutbox.acknowledge(this,data.getString("owner")?:"",data.getString("run_id")?:"",data.getString("digest")?:"");Wearable.getDataClient(this).deleteDataItems(event.dataItem.uri)}catch(_:Exception){}}
  }
  WatchOutbox.flush(this)
 }
}
