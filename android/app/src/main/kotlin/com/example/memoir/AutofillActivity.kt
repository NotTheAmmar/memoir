package com.example.memoir

import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Lightweight, translucent [FlutterActivity] dedicated to Android Autofill fill and save flows.
 *
 * Uses [FlutterActivity] (rather than [FlutterFragmentActivity]) so [shouldDestroyEngineWithHost]
 * keeps the cached `autofill_engine` alive across activity finishes instead of a wrapper fragment
 * tearing down `FlutterJNI`.
 */
class AutofillActivity : FlutterActivity() {

    companion object {
        private const val ENGINE_ID = "autofill_engine"
        private const val HOST_CHANNEL = "com.vaultasic.memoir/autofill_host"
        private var isEngineWarm = false
    }

    private var hostChannel: MethodChannel? = null
    private var launchWithWarmEngine = false

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        val cached = cache.get(ENGINE_ID)
        if (cached != null) {
            launchWithWarmEngine = true
            return cached
        }

        launchWithWarmEngine = false
        val engine = FlutterEngine(context.applicationContext)
        val appBundlePath = FlutterInjector.instance().flutterLoader().findAppBundlePath()
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(appBundlePath, "autofillEntryPoint")
        )
        cache.put(ENGINE_ID, engine)
        return engine
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        hostChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HOST_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "markReady") {
                    isEngineWarm = true
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (launchWithWarmEngine && isEngineWarm) {
            hostChannel?.invokeMethod("processAutofillIntent", null)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (isEngineWarm) {
            hostChannel?.invokeMethod("processAutofillIntent", null)
        }
    }
}
