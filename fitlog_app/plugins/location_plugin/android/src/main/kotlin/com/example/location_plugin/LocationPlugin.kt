package com.example.location_plugin

import android.annotation.SuppressLint
import android.content.Context
import android.location.GnssStatus
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Streams raw GNSS fixes to Dart and reports battery saver restrictions.
 *
 * Only LocationManager.GPS_PROVIDER is used, on purpose. The fused provider
 * silently falls back to Wi-Fi and cell-tower positions when GNSS is
 * unavailable (for example when battery saver turns GNSS off with the screen
 * off). Those positions can be kilometers off, and nothing in the Location
 * object reliably identifies them. With GNSS only, a missing signal produces
 * a gap in the track instead of teleporting points.
 */
class LocationPlugin : FlutterPlugin, EventChannel.StreamHandler,
    MethodChannel.MethodCallHandler {
    companion object {
        const val EVENT_CHANNEL = "com.example.fitlog_app/location"
        const val METHOD_CHANNEL = "location_plugin"

        /** Requested interval between fixes. */
        private const val MIN_TIME_MS = 1000L

        /** onListen argument key that enables satellite status events. */
        const val ARG_GNSS_STATUS = "gnssStatus"

        /** Converts a fix into the map sent over the event channel. */
        internal fun locationToMap(location: Location): Map<String, Any?> = mapOf(
            "type" to "location",
            "timestamp" to location.time,
            "latitude" to location.latitude,
            "longitude" to location.longitude,
            "altitude" to if (location.hasAltitude()) location.altitude else null,
            "accuracy" to if (location.hasAccuracy()) location.accuracy.toDouble() else null,
            "speed" to if (location.hasSpeed()) location.speed.toDouble() else null,
            "provider" to location.provider
        )

        /** Event reporting whether the GPS provider is switched on. */
        internal fun providerStateToMap(enabled: Boolean): Map<String, Any> = mapOf(
            "type" to "providerState",
            "enabled" to enabled
        )

        /** Event reporting whether the GNSS engine is running. */
        internal fun gnssEngineToMap(running: Boolean): Map<String, Any> = mapOf(
            "type" to "gnssEngine",
            "running" to running
        )

        /** Event reporting satellite visibility. */
        internal fun gnssSatellitesToMap(inView: Int, used: Int): Map<String, Any> = mapOf(
            "type" to "gnssSatellites",
            "satellitesInView" to inView,
            "satellitesUsed" to used
        )

        /** Builds the battery saver status map returned to Dart. */
        internal fun powerSaveStatusToMap(
            isPowerSaveMode: Boolean,
            locationPowerSaveMode: Int
        ): Map<String, Any> = mapOf(
            "isPowerSaveMode" to isPowerSaveMode,
            "locationPowerSaveMode" to locationPowerSaveMode
        )
    }

    private var eventChannel: EventChannel? = null
    private var methodChannel: MethodChannel? = null
    private var context: Context? = null

    private var locationManager: LocationManager? = null
    private var gnssListener: LocationListener? = null
    private var gnssStatusCallback: GnssStatus.Callback? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL).also {
            it.setStreamHandler(this)
        }
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        stopUpdates()
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        context = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPlatformVersion" -> result.success("Android " + Build.VERSION.RELEASE)
            "getLocationPowerSaveStatus" -> result.success(readPowerSaveStatus())
            else -> result.notImplemented()
        }
    }

    private fun readPowerSaveStatus(): Map<String, Any> {
        val powerManager = context?.getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return powerSaveStatusToMap(false, PowerManager.LOCATION_MODE_NO_CHANGE)
        // getLocationPowerSaveMode() reports how location behaves while
        // battery saver is on, and NO_CHANGE while it is off.
        val locationMode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            powerManager.locationPowerSaveMode
        } else {
            PowerManager.LOCATION_MODE_NO_CHANGE
        }
        return powerSaveStatusToMap(powerManager.isPowerSaveMode, locationMode)
    }

    @SuppressLint("MissingPermission")
    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        stopUpdates()

        val manager = context?.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (manager == null) {
            sink.error("UNAVAILABLE", "LocationManager is not available.", null)
            return
        }

        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                sink.success(locationToMap(location))
            }

            // Overridden explicitly: these are abstract before API 30, and a
            // missing implementation crashes when GPS is toggled.
            override fun onProviderEnabled(provider: String) {
                sink.success(providerStateToMap(true))
            }

            override fun onProviderDisabled(provider: String) {
                sink.success(providerStateToMap(false))
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }

        try {
            // Registered even if GPS is currently switched off: updates start
            // as soon as the user turns location back on.
            // The main looper is the platform thread, where EventSink must be
            // called. The foreground service keeps a partial wake lock and its
            // "location" type keeps GNSS running while the screen is off.
            manager.requestLocationUpdates(
                LocationManager.GPS_PROVIDER,
                MIN_TIME_MS,
                0f,
                listener,
                Looper.getMainLooper()
            )
        } catch (e: SecurityException) {
            sink.error("PERMISSION_DENIED", e.message, null)
            return
        } catch (e: IllegalArgumentException) {
            sink.error("NO_GPS_PROVIDER", e.message, null)
            return
        }

        locationManager = manager
        gnssListener = listener
        sink.success(providerStateToMap(manager.isProviderEnabled(LocationManager.GPS_PROVIDER)))

        val wantsGnssStatus = (arguments as? Map<*, *>)?.get(ARG_GNSS_STATUS) == true
        if (wantsGnssStatus) startGnssStatusUpdates(manager, sink)
    }

    /** Reports GNSS engine state and satellite counts, for diagnostics. */
    @SuppressLint("MissingPermission")
    private fun startGnssStatusUpdates(manager: LocationManager, sink: EventChannel.EventSink) {
        val callback = object : GnssStatus.Callback() {
            override fun onStarted() {
                sink.success(gnssEngineToMap(true))
            }

            override fun onStopped() {
                sink.success(gnssEngineToMap(false))
            }

            override fun onSatelliteStatusChanged(status: GnssStatus) {
                var used = 0
                for (i in 0 until status.satelliteCount) {
                    if (status.usedInFix(i)) used++
                }
                sink.success(gnssSatellitesToMap(status.satelliteCount, used))
            }
        }
        try {
            if (manager.registerGnssStatusCallback(callback, Handler(Looper.getMainLooper()))) {
                gnssStatusCallback = callback
            }
        } catch (e: SecurityException) {
            sink.error("PERMISSION_DENIED", "GNSS status: " + e.message, null)
        }
    }

    override fun onCancel(arguments: Any?) = stopUpdates()

    private fun stopUpdates() {
        gnssListener?.let { locationManager?.removeUpdates(it) }
        gnssListener = null
        gnssStatusCallback?.let { locationManager?.unregisterGnssStatusCallback(it) }
        gnssStatusCallback = null
        locationManager = null
    }
}
