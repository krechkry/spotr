package cz.krechler.spotr.ui.add

import android.os.Bundle
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import cz.krechler.spotr.model.SpotType
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapView

/** Where the map should go (a new [nonce] = move again, even to the same place). */
data class CameraRequest(val latitude: Double, val longitude: Double, val zoom: Double, val nonce: Long = System.nanoTime())

/** The map center under the pin and how much of the map is visible (latitude degrees). */
data class PinCenter(val latitude: Double, val longitude: Double, val latitudeSpan: Double)

const val PIN_MAP_STYLE = "https://tiles.openfreemap.org/styles/liberty"

/**
 * Small MapLibre map with a pin fixed in the middle: the rider drags the map under the pin (iOS `PinPlacer`).
 * Reports the center whenever the map stops ([onCenter]).
 */
@Composable
fun PinMap(
    start: CameraRequest,
    request: CameraRequest?,
    pinType: SpotType?,
    onCenter: (PinCenter) -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val currentOnCenter by rememberUpdatedState(onCenter)
    var map by remember { mutableStateOf<MapLibreMap?>(null) }
    val mapView = remember {
        MapLibre.getInstance(context)
        MapView(context).apply {
            onCreate(Bundle())
            getMapAsync { m ->
                m.setStyle(PIN_MAP_STYLE)
                m.uiSettings.isRotateGesturesEnabled = false
                m.uiSettings.isTiltGesturesEnabled = false
                m.uiSettings.isAttributionEnabled = true
                m.uiSettings.isLogoEnabled = false
                m.cameraPosition = CameraPosition.Builder()
                    .target(LatLng(start.latitude, start.longitude))
                    .zoom(start.zoom)
                    .build()
                m.addOnCameraIdleListener {
                    val target = m.cameraPosition.target ?: return@addOnCameraIdleListener
                    val span = m.projection.visibleRegion.latLngBounds.latitudeSpan
                    currentOnCenter(PinCenter(target.latitude, target.longitude, span))
                }
                map = m
            }
        }
    }
    DisposableEffect(lifecycle, mapView) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> mapView.onStart()
                Lifecycle.Event.ON_RESUME -> mapView.onResume()
                Lifecycle.Event.ON_PAUSE -> mapView.onPause()
                Lifecycle.Event.ON_STOP -> mapView.onStop()
                else -> Unit
            }
        }
        // The screen may open while the activity is already resumed: catch up.
        if (lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)) mapView.onStart()
        if (lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) mapView.onResume()
        lifecycle.addObserver(observer)
        onDispose {
            lifecycle.removeObserver(observer)
            mapView.onPause()
            mapView.onStop()
            mapView.onDestroy()
        }
    }
    LaunchedEffect(request, map) {
        val m = map ?: return@LaunchedEffect
        val r = request ?: return@LaunchedEffect
        m.animateCamera(CameraUpdateFactory.newLatLngZoom(LatLng(r.latitude, r.longitude), r.zoom), 700)
    }
    Box(modifier) {
        AndroidView(factory = { mapView }, modifier = Modifier.matchParentSize())
        // Pin fixed in the middle, its tip on the center (72 x 84 asset, tip at the bottom middle).
        Image(
            painter = painterResource((pinType ?: SpotType.OTHER).pinRes),
            contentDescription = null,
            modifier = Modifier.align(Alignment.Center).size(width = 43.dp, height = 50.dp).offset(y = (-25).dp),
        )
    }
}
