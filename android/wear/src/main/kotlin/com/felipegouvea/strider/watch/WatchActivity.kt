package com.felipegouvea.strider.watch
import android.Manifest
import android.app.*
import android.os.*
import android.content.*
import android.content.pm.PackageManager
import android.graphics.*
import android.graphics.drawable.*
import android.provider.Settings
import android.net.Uri
import android.view.*
import android.widget.*
import java.text.SimpleDateFormat
import java.util.*

class WatchActivity:Activity(){
 private var service:WorkoutService?=null;private var bound=false;private var key="";private val handler=Handler(Looper.getMainLooper())
 private val fields=mutableMapOf<String,TextView>();private var play:ImageButton?=null;private var voice:ImageButton?=null
 private val accent=Color.WHITE;private val muted=Color.LTGRAY
 private val font by lazy{Typeface.createFromAsset(assets,"Rajdhani-Bold.ttf")}
 private val connection=object:ServiceConnection{override fun onServiceConnected(name:ComponentName,binder:IBinder){service=(binder as WorkoutService.LocalBinder).service;key="";render()};override fun onServiceDisconnected(name:ComponentName){service=null}}
 private val tick=object:Runnable{override fun run(){render();handler.postDelayed(this,1000)}}
 override fun onCreate(state:Bundle?){super.onCreate(state);window.decorView.setBackgroundColor(Color.BLACK);requestNeeded()}
 override fun onStart(){super.onStart();bound=bindService(Intent(this,WorkoutService::class.java),connection,BIND_AUTO_CREATE);handler.post(tick)}
 override fun onStop(){handler.removeCallbacks(tick);if(bound){unbindService(connection);bound=false};super.onStop()}
 private fun requestNeeded(){val list=mutableListOf(Manifest.permission.ACCESS_FINE_LOCATION,Manifest.permission.ACCESS_COARSE_LOCATION,Manifest.permission.ACTIVITY_RECOGNITION);list.add(if(Build.VERSION.SDK_INT>=36)"android.permission.health.READ_HEART_RATE" else Manifest.permission.BODY_SENSORS);if(Build.VERSION.SDK_INT>=33)list.add(Manifest.permission.POST_NOTIFICATIONS);val missing=list.filter{checkSelfPermission(it)!=PackageManager.PERMISSION_GRANTED};if(missing.isNotEmpty())requestPermissions(missing.toTypedArray(),8201)}
 override fun onRequestPermissionsResult(code:Int,permissions:Array<out String>,results:IntArray){super.onRequestPermissionsResult(code,permissions,results);service?.prepare();key="";render()}
 private fun dp(v:Int)=(v*resources.displayMetrics.density).toInt()
 private fun text(id:String,size:Float,color:Int=Color.WHITE):TextView=TextView(this).apply{typeface=font;textSize=size;setTextColor(color);gravity=Gravity.CENTER;fields[id]=this}
 private fun metricRow(root:LinearLayout,left:String,right:String,size:Float){val row=LinearLayout(this);row.gravity=Gravity.CENTER;row.addView(text(left,size),LinearLayout.LayoutParams(0,dp(30),1f));row.addView(text(right,size),LinearLayout.LayoutParams(0,dp(30),1f));root.addView(row)}
 private fun button(symbol:Int,color:Int,label:String,action:()->Unit):ImageButton=ImageButton(this).apply{
  contentDescription=label;setImageDrawable(Symbol(symbol,if(color==accent)Color.BLACK else Color.rgb(255,177,187)));scaleType=ImageView.ScaleType.CENTER_INSIDE;setPadding(dp(15),dp(10),dp(15),dp(10));background=GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,intArrayOf(color,if(color==accent)Color.LTGRAY else Color.rgb(71,12,26))).apply{cornerRadius=dp(30).toFloat();setStroke(dp(1),color)};elevation=dp(5).toFloat();setOnClickListener{performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY);action();key="";render()}
 }
 private fun render(){
  val s=service;val run=s?.run;val summary=s?.summary;val phase=if(run!=null)if(run.paused)"paused" else "running" else if(summary!=null)"summary" else "ready";val newKey="$phase:${s?.error}"
  if(newKey!=key){key=newKey;fields.clear();val scroll=ScrollView(this);val root=LinearLayout(this);root.orientation=LinearLayout.VERTICAL;root.gravity=Gravity.CENTER;root.setPadding(dp(18),dp(7),dp(18),dp(14));scroll.isFillViewport=true;scroll.addView(root);setContentView(scroll)
   val header=LinearLayout(this);header.gravity=Gravity.CENTER;header.addView(ImageView(this).apply{setImageResource(R.drawable.strider_logo)},LinearLayout.LayoutParams(dp(24),dp(24)));header.addView(text("clock",13f,Color.LTGRAY),LinearLayout.LayoutParams(0,dp(24),1f));voice=ImageButton(this).apply{background=null;setOnClickListener{s?.coach?.toggle();if(s?.coach?.enabled==true&&!s.coach.available)Toast.makeText(this@WatchActivity,"Instale a voz português (Brasil) no relógio para usar offline.",Toast.LENGTH_LONG).show();key="";render()}};header.addView(voice,LinearLayout.LayoutParams(dp(32),dp(30)));root.addView(header);root.addView(text("status",13f,if(phase=="paused")muted else accent))
   if(phase=="ready"){
    root.addView(text("title",22f).apply{text="STRIDER"});val controls=LinearLayout(this);controls.gravity=Gravity.CENTER;play=button(0,accent,"Iniciar corrida"){if(checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION)!=PackageManager.PERMISSION_GRANTED)requestNeeded()else s?.start()};controls.addView(play,LinearLayout.LayoutParams(dp(76),dp(52)));root.addView(controls);root.addView(text("pair",12f,Color.LTGRAY));fields["status"]?.setOnClickListener{startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,Uri.parse("package:$packageName")))}
   }else{
    root.addView(text("distance",if(resources.configuration.screenHeightDp<210)38f else 46f));metricRow(root,"pace","time",22f);metricRow(root,"hr","kcal",18f);val controls=LinearLayout(this);controls.gravity=Gravity.CENTER
    if(phase=="running")controls.addView(button(1,accent,"Pausar corrida"){s?.pause()},LinearLayout.LayoutParams(dp(76),dp(48)))
    if(phase=="paused"){controls.addView(button(0,accent,"Retomar corrida"){s?.resume()},LinearLayout.LayoutParams(dp(65),dp(46)).apply{marginEnd=dp(10)});controls.addView(button(2,Color.rgb(139,38,61),"Encerrar corrida"){confirmSave()},LinearLayout.LayoutParams(dp(65),dp(46)))}
    if(phase=="summary")controls.addView(button(0,accent,"Novo treino"){s?.clearSummary()},LinearLayout.LayoutParams(dp(65),dp(46)));root.addView(controls);if(phase=="summary")root.addView(text("queue",12f,Color.LTGRAY))
   };if(!s?.error.isNullOrEmpty())root.addView(TextView(this).apply{text=s?.error;textSize=11f;gravity=Gravity.CENTER;setTextColor(muted)})
  }
  voice?.setImageResource(if(s?.coach?.enabled!=false)android.R.drawable.ic_lock_silent_mode_off else android.R.drawable.ic_lock_silent_mode);voice?.setColorFilter(accent);voice?.contentDescription=if(s?.coach?.enabled!=false)"Silenciar coach de voz" else "Ativar coach de voz"
  fields["clock"]?.text=SimpleDateFormat("HH:mm",Locale.getDefault()).format(Date());fields["status"]?.text=when(phase){"paused"->"Ⅱ PAUSADA";"running"->if(s?.gpsReady()==true)"● GPS"else"GPS · buscando";"summary"->"TREINO SALVO";else->if(s?.gpsReady()==true)"● GPS PRONTO"else"GPS · buscando"}
  if(phase=="ready"){fields["pair"]?.text=if(WatchOutbox.owner(this).isNullOrEmpty())"Abra o Strider no celular para vincular sua conta." else "Fila offline: ${WatchOutbox.queue(this).listFiles()?.size?:0}";play?.isEnabled=s?.gpsReady()==true&&!WatchOutbox.owner(this).isNullOrEmpty();play?.alpha=if(play?.isEnabled==true)1f else .4f}
  val meters=run?.distance?:summary?.optDouble("distance_m",0.0)?:0.0;val sec=(run?.activeMillis()?:summary?.optLong("active_ms",0)?:0)/1000
  fields["distance"]?.text=String.format(Locale.getDefault(),"%.2f KM",meters/1000);fields["pace"]?.text=if(meters>0)"${duration((sec*1000/meters).toLong())} /KM"else"— /KM";fields["time"]?.text=duration(sec)
  val average=summary?.optJSONArray("hr")?.let{a->if(a.length()>0)(0 until a.length()).sumOf{a.getJSONObject(it).getDouble("bpm")}/a.length() else null};val bpm=if(phase=="summary")average else s?.heart;fields["hr"]?.text="♥ ${bpm?.toInt()?:"—"} BPM";fields["hr"]?.setTextColor(Color.rgb(237,74,98));val kcal=(run?.json?:summary)?.let{if(it.isNull("kcal"))null else it.optDouble("kcal")};fields["kcal"]?.text="♨ ${kcal?.toInt()?:"—"} KCAL";fields["queue"]?.text="Fila offline: ${WatchOutbox.queue(this).listFiles()?.size?:0} · envio automático ao celular"
 }
 private fun duration(s:Long)=if(s>=3600)String.format(Locale.ROOT,"%d:%02d:%02d",s/3600,s%3600/60,s%60)else String.format(Locale.ROOT,"%02d:%02d",s/60,s%60)
 private fun confirmSave(){val dialog=AlertDialog.Builder(this).setMessage("Salvar corrida?").setPositiveButton("✓"){_,_->service?.save();key="";render()}.setNegativeButton("×",null).setNeutralButton("⌫"){_,_->AlertDialog.Builder(this).setMessage("Descartar corrida?").setPositiveButton("✓"){_,_->service?.discard();key="";render()}.setNegativeButton("×",null).show()}.create();dialog.setOnShowListener{dialog.getButton(AlertDialog.BUTTON_POSITIVE).contentDescription="Salvar corrida";dialog.getButton(AlertDialog.BUTTON_NEGATIVE).contentDescription="Voltar ao treino pausado";dialog.getButton(AlertDialog.BUTTON_NEUTRAL).contentDescription="Descartar corrida"};dialog.show()}
 private class Symbol(val kind:Int,val color:Int):Drawable(){override fun draw(canvas:Canvas){val p=Paint(Paint.ANTI_ALIAS_FLAG).apply{color=this@Symbol.color};val r=bounds;val x=r.exactCenterX();val y=r.exactCenterY();val size=minOf(r.width(),r.height())*.32f;when(kind){0->{val path=Path().apply{moveTo(x-size*.65f,y-size);lineTo(x+size,y);lineTo(x-size*.65f,y+size);close()};canvas.drawPath(path,p)};1->{canvas.drawRoundRect(x-size,y-size,x-size*.25f,y+size,2f,2f,p);canvas.drawRoundRect(x+size*.25f,y-size,x+size,y+size,2f,2f,p)};else->canvas.drawRoundRect(x-size,y-size,x+size,y+size,3f,3f,p)}};override fun setAlpha(alpha:Int){};override fun setColorFilter(filter:ColorFilter?){};@Deprecated("Deprecated")override fun getOpacity()=PixelFormat.TRANSLUCENT}
}
