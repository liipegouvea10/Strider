package com.felipegouvea.strider.watch

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.*
import android.location.Location
import androidx.core.content.ContextCompat
import androidx.health.services.client.HealthServices
import androidx.health.services.client.ExerciseUpdateCallback
import androidx.health.services.client.data.*
import com.google.android.gms.location.*
import com.google.common.util.concurrent.ListenableFuture
import org.json.JSONObject
import java.io.File

class WorkoutService:Service(){
 inner class LocalBinder:Binder(){val service get()=this@WorkoutService}
 private val binder=LocalBinder()
 val coach by lazy{WatchVoiceCoach(this)}
 var run:RecordedWorkout?=null;private set
 var summary:JSONObject?=null;private set
 var latest:Location?=null;private set
 var heart:Double?=null;private set
 var error:String?=null;private set
 private var foreground=false
 private var healthReady=false
 private var healthStarted=false
 private var healthStarting=false
 private var healthEnding=false
 private var lastHeartBoot=-1L
 private var ticks=0
 private val health by lazy{HealthServices.getClient(this).exerciseClient}
 private val gps by lazy{LocationServices.getFusedLocationProviderClient(this)}
 private val main=Handler(Looper.getMainLooper())
 private val locationCallback=object:LocationCallback(){override fun onLocationResult(result:LocationResult){for(p in result.locations){latest=p;val r=run;if(r!=null&&!r.paused&&r.add(p)){val n=(r.distance/1000).toInt();val last=r.json.optInt("voice_km",0);if(n>last){r.json.put("voice_km",n);r.checkpoint(this@WorkoutService);for(k in last+1..n)coach.say(CoachFrases.km(k,r.distance/1000,r.activeMillis()/1000))};r.checkpoint(this@WorkoutService)}}}}
 private val ticker=object:Runnable{override fun run(){if(run!=null){run?.checkpoint(this@WorkoutService);if(foreground)notification()};if(++ticks%12==0)WatchOutbox.flush(this@WorkoutService);main.postDelayed(this,5000)}}
 private val metrics=object:ExerciseUpdateCallback {
  override fun onRegistered(){}
  override fun onRegistrationFailed(throwable:Throwable){error="Sensores indisponíveis; GPS preservado."}
  override fun onExerciseUpdateReceived(update:ExerciseUpdate){
   val r=run?:return;if(r.paused)return
   val sample=update.latestMetrics.getData(DataType.HEART_RATE_BPM).lastOrNull()
   if(sample!=null&&sample.timeDurationFromBoot.toMillis()>lastHeartBoot){val bpm=sample.value
    val timestamp=System.currentTimeMillis()-(SystemClock.elapsedRealtime()-sample.timeDurationFromBoot.toMillis())
    if(bpm in 25.0..250.0&&timestamp>=r.json.getLong("started_ms")&&timestamp<=System.currentTimeMillis()){
     lastHeartBoot=sample.timeDurationFromBoot.toMillis();heart=bpm;if(r.hr.length()<20000)r.hr.put(JSONObject().put("t",timestamp).put("bpm",bpm))
    }
   }
   update.latestMetrics.getData(DataType.CALORIES_TOTAL)?.total?.let{r.json.put("kcal",it)}
  }
  override fun onLapSummaryReceived(lapSummary:ExerciseLapSummary){}
  override fun onAvailabilityChanged(dataType:DataType<*,*>,availability:Availability){}
 }
 override fun onCreate(){super.onCreate();coach;run=RecordedWorkout.restore(this);if(run!=null)error="Treino recuperado e pausado.";main.post(ticker);prepare();WatchOutbox.refreshAccount(this);WatchOutbox.flush(this)}
 override fun onBind(intent:Intent)=binder
 override fun onUnbind(intent:Intent):Boolean{if(run==null&&!foreground){gps.removeLocationUpdates(locationCallback);coach.whenIdle{if(run==null)stopSelf()}};return false}
 override fun onStartCommand(intent:Intent?,flags:Int,startId:Int):Int {if(run!=null){notification();foreground=true};return START_NOT_STICKY}
 private fun <T> complete(future:ListenableFuture<T>,success:(T)->Unit={}){future.addListener({try{success(future.get())}catch(_:Exception){error="Sensores indisponíveis; GPS preservado."}},ContextCompat.getMainExecutor(this))}
 fun prepare(){
  if(checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)!=PackageManager.PERMISSION_GRANTED)return
  try{gps.requestLocationUpdates(LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY,2000).setMinUpdateDistanceMeters(5f).build(),locationCallback,Looper.getMainLooper())}catch(_:SecurityException){error="Autorize o GPS."}
  try{health.setUpdateCallback(metrics);complete(health.getCapabilitiesAsync()){caps->healthReady=caps.supportedExerciseTypes.contains(ExerciseType.RUNNING);if(run!=null)startHealth()}}catch(_:Exception){healthReady=false}
 }
 fun gpsReady():Boolean {val p=latest?:return false;return p.hasAccuracy()&&p.accuracy>0&&p.accuracy<=20&&System.currentTimeMillis()-p.time in 0..15000}
 fun start(){
  if(run!=null||healthStarting||healthEnding)return
  val owner=WatchOutbox.owner(this);if(owner.isNullOrEmpty()){error="Abra o Strider no celular para vincular sua conta.";return}
  if(!gpsReady()){error="Aguarde um sinal GPS preciso.";return}
  if((WatchOutbox.queue(this).listFiles()?.size?:0)>=100){error="Sincronize a fila com o celular.";return}
  run=RecordedWorkout.start(owner,WatchOutbox.device(this));summary=null;error=null;heart=null;lastHeartBoot=-1;run!!.checkpoint(this)
  try{ContextCompat.startForegroundService(this,Intent(this,WorkoutService::class.java));notification();foreground=true}catch(_:Exception){run?.pause();run?.checkpoint(this);error="Autorize localização e atividade física para continuar.";return}
  startHealth();coach.say("Corrida iniciada.",true)
 }
 private fun startHealth(){
  if(!healthReady||healthStarting||healthStarted||run==null)return
  healthStarting=true
  val info=health.getCurrentExerciseInfoAsync()
  info.addListener({try{
   val current=info.get()
   when(current.exerciseTrackedStatus){
    ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS->{healthStarted=true;healthStarting=false;if(run?.paused==true)complete(health.pauseExerciseAsync())else complete(health.resumeExerciseAsync())}
    ExerciseTrackedStatus.OTHER_APP_IN_PROGRESS->{healthStarting=false;error="Outro treino usa os sensores; GPS preservado."}
    else->{
     if(run?.paused==true){healthStarting=false;return@addListener}
     val future=health.getCapabilitiesAsync()
     future.addListener(capabilities@{try{
      if(run==null){healthStarting=false;return@capabilities}
      val supported=future.get().getExerciseTypeCapabilities(ExerciseType.RUNNING).supportedDataTypes
      val types=mutableSetOf<DataType<*,*>>()
      if(checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION)==PackageManager.PERMISSION_GRANTED&&supported.contains(DataType.CALORIES_TOTAL))types.add(DataType.CALORIES_TOTAL)
      val hrPermission=if(Build.VERSION.SDK_INT>=36)"android.permission.health.READ_HEART_RATE" else Manifest.permission.BODY_SENSORS
      if(checkSelfPermission(hrPermission)==PackageManager.PERMISSION_GRANTED&&supported.contains(DataType.HEART_RATE_BPM))types.add(DataType.HEART_RATE_BPM)
      val config=ExerciseConfig.builder(ExerciseType.RUNNING).setDataTypes(types).setIsGpsEnabled(true).setIsAutoPauseAndResumeEnabled(false).build()
      val starting=health.startExerciseAsync(config)
      starting.addListener({try{starting.get();healthStarted=true;if(run==null){complete(health.endExerciseAsync());healthStarted=false}else if(run?.paused==true)complete(health.pauseExerciseAsync())}catch(_:Exception){error="Sensores indisponíveis; GPS preservado."}finally{healthStarting=false}},ContextCompat.getMainExecutor(this))
     }catch(_:Exception){healthStarting=false;error="Sensores indisponíveis; GPS preservado."}},ContextCompat.getMainExecutor(this))
    }
   }
  }catch(_:Exception){healthStarting=false;error="Sensores indisponíveis; GPS preservado."}},ContextCompat.getMainExecutor(this))
 }

 fun pause(){val r=run?:return;if(!r.paused)coach.say("Corrida pausada.",true);r.pause();r.checkpoint(this);if(healthStarted)complete(health.pauseExerciseAsync());notification()}
 fun resume(){val r=run?:return;if(!r.paused)return;try{ContextCompat.startForegroundService(this,Intent(this,WorkoutService::class.java));notification();foreground=true}catch(_:Exception){error="Autorize localização e atividade física para continuar.";return};error=null;r.begin();coach.say("Corrida retomada.",true);r.checkpoint(this);if(healthStarted)complete(health.resumeExerciseAsync())else startHealth();notification()}
 fun save(){
  val r=run?:return
  try{if(r.distance<=5){error="Registre um percurso antes de salvar, ou descarte este treino.";return};val payload=r.finish(this);WatchOutbox.save(this,payload);coach.say(CoachFrases.final(r.distance/1000,r.activeMillis()/1000),true);summary=payload;File(filesDir,"active-watch.json").delete();run=null;endHealth();foreground=false;stopForeground(STOP_FOREGROUND_REMOVE);WatchOutbox.flush(this)}catch(_:Exception){r.paused=true;error="Não foi possível salvar. O treino permanece neste relógio."}
 }
 fun discard(){coach.stop();run=null;File(filesDir,"active-watch.json").delete();endHealth();foreground=false;stopForeground(STOP_FOREGROUND_REMOVE)}
 private fun endHealth(){
  if(!healthStarted)return
  healthEnding=true;healthStarted=false
  val future=health.endExerciseAsync();future.addListener({try{future.get()}catch(_:Exception){error="Sensores finalizando; GPS preservado."}finally{healthEnding=false}},ContextCompat.getMainExecutor(this))
 }
 fun clearSummary(){summary=null;error=null;WatchOutbox.refreshAccount(this);prepare();WatchOutbox.flush(this)}
 private fun notification(){
  val r=run?:return
  val manager=getSystemService(NotificationManager::class.java);manager.createNotificationChannel(NotificationChannel("strider_watch_run","Treino Strider",NotificationManager.IMPORTANCE_LOW))
  val open=PendingIntent.getActivity(this,0,Intent(this,WatchActivity::class.java),PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
  val n=Notification.Builder(this,"strider_watch_run").setSmallIcon(com.felipegouvea.strider.watch.R.drawable.watch_small).setContentTitle(if(r.paused)"Strider — Pausada" else "Strider — Corrida em andamento").setContentText(String.format(java.util.Locale.getDefault(),"%.2f km",r.distance/1000)).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(open).build()
  if(Build.VERSION.SDK_INT>=34)startForeground(7210,n,ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION or ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH)else startForeground(7210,n)
 }
 override fun onDestroy(){coach.close();main.removeCallbacks(ticker);gps.removeLocationUpdates(locationCallback);try{health.clearUpdateCallbackAsync(metrics)}catch(_:Exception){};run?.checkpoint(this);super.onDestroy()}
}
