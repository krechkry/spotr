package cz.krechler.spotr.ui.map

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import cz.krechler.spotr.R
import cz.krechler.spotr.model.PublicSpot
import org.maplibre.android.MapLibre
import org.maplibre.android.maps.MapView

/** The visible map area (what [SpotMap] reports after the camera stops). */
data class MapBounds(val minLat: Double, val maxLat: Double, val minLon: Double, val maxLon: Double)

/**
 * The map with public spots (MapLibre with the OpenFreeMap base map, no key). From far away clusters with the
 * count, closer each spot as its type pin. Tap on a pin = [onSpotTap], tap on a cluster zooms in.
 * After the camera stops [onBoundsChanged] gets the visible area.
 *
 * Top left stays free for the filter button and bottom right for Add spot (`SpotrApp` draws them).
 * My location bottom left asks for the permission only on tap; the location never leaves the phone.
 */
@Composable
fun SpotMap(
    spots: List<PublicSpot>,
    selectedID: String?,
    onSpotTap: (PublicSpot) -> Unit,
    onBoundsChanged: (MapBounds) -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val currentSpots by rememberUpdatedState(spots)
    val currentTap by rememberUpdatedState(onSpotTap)
    val currentBounds by rememberUpdatedState(onBoundsChanged)

    val mapView = remember {
        MapLibre.getInstance(context.applicationContext)
        MapView(context).apply { onCreate(null) }
    }
    val controller = remember(mapView) {
        SpotMapController(
            context = context,
            mapView = mapView,
            onSpotTap = { id -> currentSpots.firstOrNull { it.id == id }?.let(currentTap) },
            onBoundsChanged = { currentBounds(it) },
        )
    }

    // The MapView follows the screen's lifecycle, and is destroyed when the map leaves the screen.
    DisposableEffect(lifecycle, mapView) {
        var started = false
        var resumed = false
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> if (!started) { mapView.onStart(); started = true }
                Lifecycle.Event.ON_RESUME -> if (!resumed) { mapView.onResume(); resumed = true }
                Lifecycle.Event.ON_PAUSE -> if (resumed) { mapView.onPause(); resumed = false }
                Lifecycle.Event.ON_STOP -> {
                    controller.stopLocation()
                    if (started) { mapView.onStop(); started = false }
                }
                else -> Unit
            }
        }
        lifecycle.addObserver(observer)
        onDispose {
            lifecycle.removeObserver(observer)
            controller.saveCamera()
            controller.stopLocation()
            if (resumed) mapView.onPause()
            if (started) mapView.onStop()
            mapView.onDestroy()
        }
    }

    LaunchedEffect(controller, spots) { controller.setSpots(spots) }
    LaunchedEffect(controller, selectedID) { controller.setSelected(selectedID, spots.firstOrNull { it.id == selectedID }) }

    val density = LocalDensity.current
    val statusBarTop = WindowInsets.statusBars.getTop(density)
    LaunchedEffect(controller, statusBarTop) { controller.setTopInset(statusBarTop) }

    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        if (result.values.any { it }) showMyLocation(context, controller) else locationOff(context)
    }

    Box(modifier) {
        AndroidView(factory = { mapView }, modifier = Modifier.fillMaxSize())

        FilledTonalIconButton(
            onClick = {
                if (hasLocationPermission(context)) {
                    showMyLocation(context, controller)
                } else {
                    permission.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
                }
            },
            modifier = Modifier
                .align(Alignment.BottomStart)
                .safeDrawingPadding()
                // Centered with Add spot (56 dp), the attribution fits below.
                .padding(start = 16.dp, bottom = 24.dp)
                .size(48.dp),
        ) {
            Icon(Icons.Filled.MyLocation, contentDescription = stringResource(R.string.map_my_location))
        }

        // OpenStreetMap and OpenFreeMap attribution, always visible (their license).
        Text(
            stringResource(R.string.map_attribution),
            fontSize = 9.sp,
            color = Color(0xFF333333),
            modifier = Modifier
                .align(Alignment.BottomStart)
                .navigationBarsPadding()
                .padding(start = 6.dp, bottom = 1.dp)
                .background(Color.White.copy(alpha = 0.7f), RoundedCornerShape(4.dp))
                .clickable {
                    runCatching {
                        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://www.openstreetmap.org/copyright")))
                    }
                }
                .padding(horizontal = 4.dp, vertical = 1.dp),
        )
    }
}

private fun hasLocationPermission(context: Context): Boolean =
    ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

private fun showMyLocation(context: Context, controller: SpotMapController) {
    val manager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    if (manager == null || !LocationManagerCompat.isLocationEnabled(manager)) {
        locationOff(context)
        return
    }
    controller.showMyLocation()
}

private fun locationOff(context: Context) {
    Toast.makeText(context, R.string.map_location_off, Toast.LENGTH_LONG).show()
}
