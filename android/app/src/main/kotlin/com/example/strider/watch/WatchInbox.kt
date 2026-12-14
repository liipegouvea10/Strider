package com.example.strider.watch

import android.content.Context
import android.util.Base64
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest

object WatchInbox {
    private val id = Regex("^[a-fA-F0-9-]{36}$")
    @Synchronized fun receive(context: Context, bytes: ByteArray) {
        require(bytes.size <= 6_000_000)
        val envelope = JSONObject(String(bytes, Charsets.UTF_8))
        val payloadBytes = Base64.decode(envelope.getString("payload"), Base64.DEFAULT)
        require(payloadBytes.size <= 4_000_000)
        val payload = JSONObject(String(payloadBytes, Charsets.UTF_8))
        val owner = payload.getString("owner"); val run = payload.getString("run_id")
        require(id.matches(owner) && id.matches(run))
        val dir = directory(context); val file = File(dir, "${owner.lowercase()}_${run.lowercase()}.json")
        if (file.exists()) { require(file.readBytes().contentEquals(bytes)); return }
        require((dir.listFiles()?.size ?: 0) < 100)
        val temp = File(dir, file.name + ".tmp")
        java.io.FileOutputStream(temp).use { it.write(bytes); it.fd.sync() }
        check(temp.renameTo(file))
    }
    fun directory(context: Context) = File(context.noBackupFilesDir, "strider-watch-v1").apply { mkdirs() }
    @Synchronized fun pending(context: Context, owner: String): List<Map<String,String>> {
        require(id.matches(owner))
        return directory(context).listFiles()?.filter { it.name.startsWith(owner.lowercase()+"_") && it.extension=="json" }?.take(100)?.map { mapOf("envelope" to it.readText(), "file" to it.name) } ?: emptyList()
    }
    @Synchronized fun acknowledged(context: Context, owner: String, run: String, digest: String, remove: Boolean=false): Boolean {
        require(id.matches(owner) && id.matches(run) && digest.matches(Regex("^[a-f0-9]{64}$")))
        val file=File(directory(context),"${owner.lowercase()}_${run.lowercase()}.json")
        if(!file.exists())return false
        val bytes=Base64.decode(JSONObject(file.readText()).getString("payload"),Base64.DEFAULT)
        val hash=MessageDigest.getInstance("SHA-256").digest(bytes).joinToString(""){"%02x".format(it)}
        require(hash==digest)
        if(remove)check(file.delete())
        return true
    }
}
