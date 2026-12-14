package com.felipegouvea.strider.watch

import android.content.Context
import android.location.Location
import android.os.SystemClock
import org.json.JSONObject
import org.json.JSONArray
import java.io.File
import java.time.Instant
import java.util.UUID
import kotlin.math.*

class RecordedWorkout(val json:JSONObject) {
 val id:String get()=json.getString("run_id")
 val owner:String get()=json.getString("owner")
 val points:JSONArray get()=json.getJSONArray("route")
 val intervals:JSONArray get()=json.getJSONArray("intervals")
 val hr:JSONArray get()=json.getJSONArray("hr")
 var paused:Boolean get()=json.optBoolean("paused",false);set(v){json.put("paused",v)}
 var openStart:Long get()=json.optLong("open_start",0);set(v){json.put("open_start",v)}
 var distance:Double get()=json.optDouble("distance_m",0.0);set(v){json.put("distance_m",v)}
 private var bootStart:Long=SystemClock.elapsedRealtime()
 fun activeMillis():Long {
  var value=0L;for(i in 0 until intervals.length()){val s=intervals.getJSONArray(i);value+=s.getLong(1)-s.getLong(0)}
  return value+if(!paused&&openStart>0) max(0L,SystemClock.elapsedRealtime()-bootStart) else 0L
 }
 fun begin(){openStart=System.currentTimeMillis();bootStart=SystemClock.elapsedRealtime();paused=false}
 fun pause(){if(paused)return;val end=openStart+(SystemClock.elapsedRealtime()-bootStart);intervals.put(JSONArray(listOf(openStart,end)));paused=true;openStart=0}
 fun checkpoint(context:Context){json.put("active_ms",activeMillis());json.put("checkpoint_ms",System.currentTimeMillis());atomic(File(context.filesDir,"active-watch.json"),json.toString().toByteArray())}
 fun finish(context:Context):JSONObject {pause();val end=System.currentTimeMillis();json.put("ended_ms",end).put("active_ms",activeMillis()).put("offset_minutes",java.util.TimeZone.getDefault().getOffset(end)/60000);json.put("splits",splits());return JSONObject(json.toString()).apply{remove("paused");remove("open_start");remove("checkpoint_ms")}}
 fun add(location:Location):Boolean {
  if(paused||location.time<openStart||location.time>System.currentTimeMillis()+5000||!location.hasAccuracy()||location.accuracy<=0||location.accuracy>20||points.length()>=20000)return false
  val previous=if(points.length()>0)points.getJSONObject(points.length()-1) else null
  val segment=intervals.length()
  if(previous!=null&&location.time<=previous.getLong("t"))return false
  if(previous!=null&&previous.getInt("segment")==segment){
   val d=meters(previous.getDouble("lat"),previous.getDouble("lng"),location.latitude,location.longitude)
   if(d<max(3.0,min(8.0,max(previous.getDouble("acc"),location.accuracy.toDouble())*.5))||d/(location.time-previous.getLong("t"))*3600>45)return false
   distance+=d
  }
  val mocked=if(android.os.Build.VERSION.SDK_INT>=31)location.isMock else location.isFromMockProvider
  points.put(JSONObject().put("lat",location.latitude).put("lng",location.longitude).put("t",location.time).put("acc",location.accuracy.toDouble()).put("segment",segment).put("mocked",mocked).put("alt",if(location.hasAltitude()&&location.hasVerticalAccuracy()&&location.verticalAccuracyMeters<20)location.altitude else JSONObject.NULL))
  return true
 }
 fun splits():JSONArray {
  val out=JSONArray();var sum=0.0;var time=0.0;var lastActive=0.0
  for(i in 1 until points.length()){
   val a=points.getJSONObject(i-1);val b=points.getJSONObject(i);if(a.getInt("segment")!=b.getInt("segment"))continue
   val segment=b.getInt("segment");var elapsed=0.0
   for(j in 0 until segment){val v=intervals.getJSONArray(j);elapsed+=v.getLong(1)-v.getLong(0)}
   elapsed+=b.getLong("t")-intervals.getJSONArray(segment).getLong(0)
   val m=meters(a.getDouble("lat"),a.getDouble("lng"),b.getDouble("lat"),b.getDouble("lng"));val dt=elapsed-lastActive;var remaining=m
   while(remaining>1e-7){val part=min(remaining,1000-sum);sum+=part;time+=dt*part/m;if(sum>=999.999999){out.put(JSONObject().put("m",sum).put("s",time/1000).put("e",JSONObject.NULL));sum=0.0;time=0.0};remaining-=part};lastActive=elapsed
  }
  if(sum>0)out.put(JSONObject().put("m",sum).put("s",(time+max(0.0,activeMillis()-lastActive))/1000).put("e",JSONObject.NULL))
  return out
 }
 companion object {
  fun start(owner:String,device:String)=RecordedWorkout(JSONObject().put("version",1).put("owner",owner).put("device_id",device).put("run_id",UUID.randomUUID().toString()).put("platform","wearos").put("started_ms",System.currentTimeMillis()).put("route",JSONArray()).put("intervals",JSONArray()).put("hr",JSONArray()).put("kcal",JSONObject.NULL).put("distance_m",0)).apply{begin()}
  fun restore(context:Context):RecordedWorkout?{val f=File(context.filesDir,"active-watch.json");if(!f.exists())return null;return try{RecordedWorkout(JSONObject(f.readText())).let{r->if(File(WatchOutbox.queue(context),r.id+".json").exists()){f.delete();null}else r.apply{if(!paused&&openStart>0){intervals.put(JSONArray(listOf(openStart,max(openStart+1,json.optLong("checkpoint_ms",openStart+1)))));openStart=0;paused=true}}}}catch(_:Exception){null}}
  fun atomic(file:File,bytes:ByteArray){file.parentFile?.mkdirs();val temp=File(file.parentFile,file.name+".tmp");java.io.FileOutputStream(temp).use{it.write(bytes);it.fd.sync()};check(temp.renameTo(file))}
  fun meters(a:Double,b:Double,c:Double,d:Double):Double{val r=Math.PI/180;val x=(c-a)*r;val y=(d-b)*r;val v=sin(x/2).pow(2)+cos(a*r)*cos(c*r)*sin(y/2).pow(2);return 6371000*2*atan2(sqrt(v),sqrt(max(0.0,1-v)))}
 }
}
