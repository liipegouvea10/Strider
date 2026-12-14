import java.util.Properties
import java.io.FileInputStream
plugins { id("com.android.application"); id("org.jetbrains.kotlin.android") }
android {
 namespace="com.felipegouvea.strider.watch"
 compileSdk=36
 defaultConfig { applicationId="com.felipegouvea.strider";minSdk=30;targetSdk=36;versionCode=providers.gradleProperty("striderWatchVersionCode").orElse("100000022").get().toInt();versionName="1.0.0" }
 compileOptions { sourceCompatibility=JavaVersion.VERSION_17;targetCompatibility=JavaVersion.VERSION_17 }
 val props=Properties();val keyFile=rootProject.file("key.properties")
 if(keyFile.exists())FileInputStream(keyFile).use{props.load(it)}
 signingConfigs { create("release") {if(keyFile.exists()){keyAlias=props.getProperty("keyAlias");keyPassword=props.getProperty("keyPassword");storeFile=rootProject.file("app").resolve(props.getProperty("storeFile"));storePassword=props.getProperty("storePassword")}} }
 buildTypes { release {signingConfig=signingConfigs.getByName("release")} }
}
kotlin { compilerOptions { jvmTarget=org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }
dependencies {
 implementation("androidx.core:core-ktx:1.17.0")
 implementation("androidx.health:health-services-client:1.1.0")
 implementation("com.google.android.gms:play-services-location:21.3.0")
 implementation("com.google.android.gms:play-services-wearable:20.0.1")
}
