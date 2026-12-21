package com.hi2shark.hi2nw.plugins

import com.hi2shark.hi2nw.ServiceController
import com.hi2shark.hi2nw.ServiceState
import com.hi2shark.hi2nw.common.GlobalState
import com.hi2shark.hi2nw.core.Core
import com.hi2shark.hi2nw.core.NativeCore
import com.hi2shark.hi2nw.service.NetworkObserver
import com.hi2shark.hi2nw.service.ServiceConfig
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.flow.collect

class ServicePlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    internal lateinit var serviceChannel: ServiceChannel
        private set
    private lateinit var scope: CoroutineScope

    @Volatile
    private var dartSession = 0L

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
        // The main thread is also Flutter's UI thread, where "init" would load it.
        scope.launch {
            runCatching { Core.load() }
                .onFailure { error -> GlobalState.log("Unable to load the Core: $error") }
        }
        val channel = ServiceChannel(binding.binaryMessenger, ServiceState.machine, scope, onPluginCall = this)
        serviceChannel = channel
        serviceChannel.reportUsageKept()
        scope.launch {
            ServiceConfig.wifiWatchState.collect(channel::notifyWifiWatchState)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        serviceChannel.detach()
        scope.cancel()
        closeDartSession()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "init" -> initialize(result)
            "session" -> attachSession(call, result)
            "getWifiWatchState" -> scope.launch { result.success(ServiceController.getWifiWatchState()) }
            else -> result.notImplemented()
        }
    }

    private fun initialize(result: MethodChannel.Result) {
        NetworkObserver.start()
        scope.launch {
            runCatching { Core.load() }
                .onSuccess { result.success("") }
                .onFailure { error -> result.success(error.message.orEmpty()) }
        }
    }

    private fun attachSession(call: MethodCall, result: MethodChannel.Result) {
        dartSession = (call.arguments as? Number)?.toLong() ?: 0L
        result.success(null)
    }

    private fun closeDartSession() {
        val session = dartSession
        dartSession = 0L
        if (session != 0L) NativeCore.close(session)
    }
}
