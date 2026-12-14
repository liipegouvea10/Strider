package com.felipegouvea.strider.watch

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.UUID
import kotlin.math.roundToLong

object CoachFrases {
 fun tempo(total:Long):String {val t=total.coerceAtLeast(0);val m=t/60;val s=t%60;val parts=mutableListOf<String>();if(m>0)parts.add("$m "+if(m==1L)"minuto" else "minutos");if(s>0||parts.isEmpty())parts.add("$s "+if(s==1L)"segundo" else "segundos");return parts.joinToString(" e ")}
 fun km(n:Int,km:Double,s:Long)="Quilômetro $n concluído. Tempo total: ${tempo(s)}. Ritmo médio: ${tempo((s/km).roundToLong())} por quilômetro."
 fun final(km:Double,s:Long)="Corrida finalizada. Distância total de ${String.format(Locale.ROOT,"%.2f",km).replace('.',',')} ${if(km==1.0)"quilômetro" else "quilômetros"} em ${tempo(s)}."
}
class WatchVoiceCoach(private val context:Context){
 private val prefs=context.getSharedPreferences("strider-coach",Context.MODE_PRIVATE)
 var enabled:Boolean=prefs.getBoolean("enabled",true);private set
 var available=false;private set
 private var initialized=false
 private val main=Handler(Looper.getMainLooper())
 private val audio=context.getSystemService(AudioManager::class.java)
 private var focus:AudioFocusRequest?=null
 private var current:String?=null
 private val queue=ArrayDeque<String>()
 private var onIdle:(()->Unit)?=null
 private var closed=false
 private val deadline=Runnable{stop()}
 private val focusListener=AudioManager.OnAudioFocusChangeListener{change->if(change==AudioManager.AUDIOFOCUS_LOSS||change==AudioManager.AUDIOFOCUS_LOSS_TRANSIENT)main.post{stop()}}
 private val tts=TextToSpeech(context){status->main.post{configure(status)}}
 init{main.postDelayed({if(!initialized){initialized=true;queue.clear();idle()}},10000)}
 private fun configure(status:Int){
  if(closed)return
  initialized=true
  try{
   if(status==TextToSpeech.SUCCESS){
    val voice=tts.voices?.firstOrNull{it.locale.language=="pt"&&it.locale.country=="BR"&&!it.isNetworkConnectionRequired&&!it.features.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)}
    if(voice!=null&&tts.setVoice(voice)==TextToSpeech.SUCCESS){available=true;tts.setSpeechRate(.96f);tts.setPitch(1f);tts.setAudioAttributes(attributes())}
   }
   tts.setOnUtteranceProgressListener(object:UtteranceProgressListener(){
    override fun onStart(id:String){}
    override fun onDone(id:String){main.post{finished(id)}}
    @Deprecated("Deprecated")override fun onError(id:String){main.post{finished(id)}}
    override fun onError(id:String,code:Int){main.post{finished(id)}}
    override fun onStop(id:String,interrupted:Boolean){main.post{finished(id)}}
   })
  }catch(_:Exception){available=false}
  if(!available)queue.clear();pump()
 }
 private fun attributes()=AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
 private fun release(){try{focus?.let{audio.abandonAudioFocusRequest(it)}}catch(_:Exception){};focus=null}
 fun toggle(){enabled=!enabled;prefs.edit().putBoolean("enabled",enabled).apply();if(!enabled)stop()else if(initialized&&!available)configure(TextToSpeech.SUCCESS)}
 fun say(text:String,priority:Boolean=false){if(priority)stop();if(!enabled||closed)return;if(initialized&&!available)return;queue.addLast(text);pump()}
 private fun pump(){
  if(!initialized||current!=null||closed)return
  if(!enabled||!available||queue.isEmpty()){idle();return}
  val text=queue.removeFirst();val id=UUID.randomUUID().toString();current=id
  try{
   val request=AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK).setAudioAttributes(attributes()).setOnAudioFocusChangeListener(focusListener,main).setAcceptsDelayedFocusGain(false).build();focus=request
   if(audio.requestAudioFocus(request)!=AudioManager.AUDIOFOCUS_REQUEST_GRANTED){finished(id);return}
   main.postDelayed(deadline,40000)
   if(tts.speak(text,TextToSpeech.QUEUE_FLUSH,null,id)==TextToSpeech.ERROR)finished(id)
  }catch(_:Exception){finished(id)}
 }
 private fun finished(id:String){if(current!=id)return;main.removeCallbacks(deadline);current=null;release();pump()}
 fun stop(){queue.clear();current=null;main.removeCallbacks(deadline);try{tts.stop()}catch(_:Exception){};release();idle()}
 fun whenIdle(action:()->Unit){onIdle=action;idle()}
 private fun idle(){if(current==null&&queue.isEmpty()){val action=onIdle;onIdle=null;action?.invoke()}}
 fun close(){closed=true;onIdle=null;stop();tts.shutdown()}
}
