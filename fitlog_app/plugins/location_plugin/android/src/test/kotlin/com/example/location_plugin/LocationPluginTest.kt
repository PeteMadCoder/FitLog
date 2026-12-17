package com.example.location_plugin

import android.location.Location
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.mockito.Mockito
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/*
 * Unit tests of the Kotlin portion of this plugin's implementation.
 *
 * Once you have built the plugin's example app, you can run these tests from the command
 * line by running `./gradlew testDebugUnitTest` in the `example/android/` directory, or
 * you can run them directly from IDEs that support JUnit such as Android Studio.
 */

internal class LocationPluginTest {
    @Test
    fun onMethodCall_getPlatformVersion_returnsExpectedValue() {
        val plugin = LocationPlugin()

        val call = MethodCall("getPlatformVersion", null)
        val mockResult: MethodChannel.Result = Mockito.mock(MethodChannel.Result::class.java)
        plugin.onMethodCall(call, mockResult)

        Mockito.verify(mockResult).success("Android " + android.os.Build.VERSION.RELEASE)
    }

    @Test
    fun onMethodCall_getLocationPowerSaveStatus_withoutContext_reportsNoRestriction() {
        val plugin = LocationPlugin()

        val call = MethodCall("getLocationPowerSaveStatus", null)
        val mockResult: MethodChannel.Result = Mockito.mock(MethodChannel.Result::class.java)
        plugin.onMethodCall(call, mockResult)

        Mockito.verify(mockResult).success(
            mapOf("isPowerSaveMode" to false, "locationPowerSaveMode" to 0)
        )
    }

    @Test
    fun onMethodCall_unknownMethod_isNotImplemented() {
        val plugin = LocationPlugin()

        val call = MethodCall("doesNotExist", null)
        val mockResult: MethodChannel.Result = Mockito.mock(MethodChannel.Result::class.java)
        plugin.onMethodCall(call, mockResult)

        Mockito.verify(mockResult).notImplemented()
    }

    @Test
    fun locationToMap_includesAllAvailableFields() {
        val location = Mockito.mock(Location::class.java)
        Mockito.`when`(location.time).thenReturn(1_700_000_000_000L)
        Mockito.`when`(location.latitude).thenReturn(41.28)
        Mockito.`when`(location.longitude).thenReturn(-8.62)
        Mockito.`when`(location.hasAltitude()).thenReturn(true)
        Mockito.`when`(location.altitude).thenReturn(172.3)
        Mockito.`when`(location.hasAccuracy()).thenReturn(true)
        Mockito.`when`(location.accuracy).thenReturn(4.5f)
        Mockito.`when`(location.hasSpeed()).thenReturn(true)
        Mockito.`when`(location.speed).thenReturn(1.25f)
        Mockito.`when`(location.provider).thenReturn("gps")

        val map = LocationPlugin.locationToMap(location)

        assertEquals("location", map["type"])
        assertEquals(1_700_000_000_000L, map["timestamp"])
        assertEquals(41.28, map["latitude"])
        assertEquals(-8.62, map["longitude"])
        assertEquals(172.3, map["altitude"])
        assertEquals(4.5, map["accuracy"])
        assertEquals(1.25, map["speed"])
        assertEquals("gps", map["provider"])
    }

    @Test
    fun locationToMap_sendsNullForMissingOptionalFields() {
        val location = Mockito.mock(Location::class.java)
        Mockito.`when`(location.hasAltitude()).thenReturn(false)
        Mockito.`when`(location.hasAccuracy()).thenReturn(false)
        Mockito.`when`(location.hasSpeed()).thenReturn(false)

        val map = LocationPlugin.locationToMap(location)

        assertNull(map["altitude"])
        assertNull(map["accuracy"])
        assertNull(map["speed"])
    }

    @Test
    fun statusEventMaps_carryTheirTypeAndValues() {
        assertEquals(
            mapOf("type" to "providerState", "enabled" to false),
            LocationPlugin.providerStateToMap(false)
        )
        assertEquals(
            mapOf("type" to "gnssEngine", "running" to true),
            LocationPlugin.gnssEngineToMap(true)
        )
        assertEquals(
            mapOf("type" to "gnssSatellites", "satellitesInView" to 14, "satellitesUsed" to 0),
            LocationPlugin.gnssSatellitesToMap(14, 0)
        )
    }
}
