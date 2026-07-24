package com.example.location_plugin

import android.annotation.SuppressLint
import android.content.Context
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.PowerManager
import com.google.android.gms.location.*
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel

class LocationPlugin : FlutterPlugin, EventChannel.StreamHandler {
    companion object {
        const val EVENT_CHANNEL = "com.example.fitlog_app/location"
    }

    private var eventChannel: EventChannel? = null
    private var fusedClient: FusedLocationProviderClient? = null
    private var locationCallback: LocationCallback? = null
    private var locationManager: LocationManager? = null
    private var fallbackListener: LocationListener? = null
    private lateinit var context: Context

    private var handlerThread: HandlerThread? = null
    private var backgroundHandler: Handler? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var wakeLock: PowerManager.WakeLock? = null
    private var lastLocationTime: Long = 0L

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL)
        eventChannel!!.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        stopUpdates()
        eventChannel?.setStreamHandler(null)
        eventChannel = null
    }

    @SuppressLint("MissingPermission")
    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        acquireWakeLock()
        startBackgroundThread()

        fusedClient = LocationServices.getFusedLocationProviderClient(context)
        locationManager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager

        val request = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 1000L)
            .setMinUpdateIntervalMillis(500L)
            .setMaxUpdateDelayMillis(0L) // Crucial: Force immediate location delivery without OS batching in background
            .setMinUpdateDistanceMeters(0f)
            .setGranularity(Granularity.GRANULARITY_FINE)
            .setWaitForAccurateLocation(false)
            .build()

        locationCallback = object : LocationCallback() {
            override fun onLocationResult(result: LocationResult) {
                for (loc in result.locations) {
                    dispatchLocation(loc, sink)
                }
            }
        }

        // Request location updates on background HandlerThread looper
        val looper = backgroundHandler?.looper ?: Looper.getMainLooper()
        fusedClient!!.requestLocationUpdates(request, locationCallback!!, looper)

        // Fallback raw Android LocationManager setup to ensure updates if FusedProvider stalls
        startFallbackLocationManager(looper, sink)
    }

    @SuppressLint("MissingPermission")
    private fun startFallbackLocationManager(looper: Looper, sink: EventChannel.EventSink) {
        try {
            val lm = locationManager ?: return
            fallbackListener = object : LocationListener {
                override fun onLocationChanged(loc: Location) {
                    // Only dispatch from fallback if FusedProvider hasn't sent a location in > 3 seconds
                    if (System.currentTimeMillis() - lastLocationTime > 3000L) {
                        dispatchLocation(loc, sink)
                    }
                }
            }
            if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 0f, fallbackListener!!, looper)
            }
        } catch (_: Exception) {}
    }

    private fun dispatchLocation(loc: Location, sink: EventChannel.EventSink) {
        lastLocationTime = System.currentTimeMillis()
        mainHandler.post {
            sink.success(mapOf(
                "timestamp" to loc.time,
                "latitude"  to loc.latitude,
                "longitude" to loc.longitude,
                "altitude"  to loc.altitude,
                "accuracy"  to loc.accuracy.toDouble(),
                "speed"     to loc.speed.toDouble()
            ))
        }
    }

    override fun onCancel(arguments: Any?) = stopUpdates()

    private fun stopUpdates() {
        locationCallback?.let { fusedClient?.removeLocationUpdates(it) }
        locationCallback = null
        fusedClient = null

        fallbackListener?.let { locationManager?.removeUpdates(it) }
        fallbackListener = null
        locationManager = null

        stopBackgroundThread()
        releaseWakeLock()
    }

    private fun startBackgroundThread() {
        if (handlerThread == null) {
            handlerThread = HandlerThread("FitLogLocationThread", android.os.Process.THREAD_PRIORITY_BACKGROUND).apply {
                start()
                backgroundHandler = Handler(looper)
            }
        }
    }

    private fun stopBackgroundThread() {
        handlerThread?.quitSafely()
        handlerThread = null
        backgroundHandler = null
    }

    @SuppressLint("WakelockTimeout")
    private fun acquireWakeLock() {
        if (wakeLock == null) {
            val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            wakeLock = powerManager?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "FitLog::LocationWakeLock")
            wakeLock?.acquire()
        }
    }

    private fun releaseWakeLock() {
        if (wakeLock?.isHeld == true) {
            wakeLock?.release()
        }
        wakeLock = null
    }
}

