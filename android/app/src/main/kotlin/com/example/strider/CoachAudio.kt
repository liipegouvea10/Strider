package com.example.strider

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Transient focus is always abandoned on completion, cancellation, error or teardown. */
class CoachAudio(context:Context,messenger:BinaryMessenger){
 private val manager=context.getSystemService(AudioManager::class.java)
 private val channel=MethodChannel(messenger,"strider/coach_audio")
 private val handler=Handler(Looper.getMainLooper())
 private val attributes=AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
 private var request:AudioFocusRequest?=null
 private val watchdog=Runnable{release();channel.invokeMethod("interrupted",null)}
 private val listener=AudioManager.OnAudioFocusChangeListener{change->
  if(change==AudioManager.AUDIOFOCUS_LOSS||change==AudioManager.AUDIOFOCUS_LOSS_TRANSIENT){
   release();handler.post{channel.invokeMethod("interrupted",null)}
  }
 }
 init{channel.setMethodCallHandler{call,result->try{when(call.method){
  "activate"->{release();val status=if(Build.VERSION.SDK_INT>=26){val r=AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK).setAudioAttributes(attributes).setOnAudioFocusChangeListener(listener,handler).setAcceptsDelayedFocusGain(false).build();request=r;manager.requestAudioFocus(r)}else manager.requestAudioFocus(listener,AudioManager.STREAM_MUSIC,AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK);if(status==AudioManager.AUDIOFOCUS_REQUEST_GRANTED)handler.postDelayed(watchdog,45000);result.success(status==AudioManager.AUDIOFOCUS_REQUEST_GRANTED)}
  "deactivate"->{release();result.success(null)}
  else->result.notImplemented()
 }}catch(_:Exception){release();result.success(false)}}}
 private fun release(){handler.removeCallbacks(watchdog);try{if(Build.VERSION.SDK_INT>=26)request?.let{manager.abandonAudioFocusRequest(it)}else manager.abandonAudioFocus(listener)}catch(_:Exception){};request=null}
 fun close(){release();channel.setMethodCallHandler(null)}
}
