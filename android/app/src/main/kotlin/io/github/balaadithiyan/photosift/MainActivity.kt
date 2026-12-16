package io.github.balaadithiyan.photosift

import android.app.Activity
import android.content.ContentUris
import android.content.Intent
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.concurrent.Executors
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import android.graphics.BitmapFactory

class MainActivity: FlutterFragmentActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val reader by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    private var pending: MethodChannel.Result? = null
    private fun uri(id: String) = ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id.toLong())

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "photosift").setMethodCallHandler { call, reply ->
            when (call.method) {
                "inspect" -> worker.execute {
                    try {
                        val u = uri(call.argument<String>("id")!!)
                        val result = mutableMapOf<String, Any>()
                        contentResolver.query(u, arrayOf("owner_package_name","relative_path","_size"),null,null,null)?.use {
                            if (it.moveToFirst()) {
                                result["hint"] = "${it.getString(0)} ${it.getString(1)}"
                                result["size"] = it.getLong(2)
                            }
                        }
                        val digest = MessageDigest.getInstance("SHA-256")
                        contentResolver.openInputStream(u)!!.use {
                            val buffer=ByteArray(65536)
                            while (true) {
                                val n=it.read(buffer)
                                if (n<0) break
                                digest.update(buffer,0,n)
                            }
                        }
                        result["sha"] = digest.digest().joinToString("") { "%02x".format(it) }
                        try {
                            val bmp=BitmapFactory.decodeByteArray(call.argument<ByteArray>("image")!!,0,call.argument<ByteArray>("image")!!.size)
                            val text=Tasks.await(reader.process(InputImage.fromBitmap(bmp,0)))
                            result["doc"] = text.text.length >= 90 && text.text.lines().size >= 4
                            bmp.recycle()
                        } catch (_: Exception) { }
                        runOnUiThread { reply.success(result) }
                    } catch (e: Exception) { runOnUiThread { reply.error("read","Image unavailable",null) } }
                }
                "trash" -> {
                    if (pending != null) { reply.error("busy","Already reviewing",null); return@setMethodCallHandler }
                    try {
                        val uris=call.arguments<List<String>>()!!.map { uri(it) }
                        val request=MediaStore.createTrashRequest(contentResolver,uris,true)
                        pending=reply
                        startIntentSenderForResult(request.intentSender,4281,null,0,0,0)
                    } catch (e: Exception) { pending=null; reply.error("trash","Unable to move to trash",null) }
                }
                else -> reply.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if (requestCode==4281) {
            pending?.success(resultCode==Activity.RESULT_OK)
            pending=null
        }
    }
}
