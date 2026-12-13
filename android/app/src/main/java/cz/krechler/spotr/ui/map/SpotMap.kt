package cz.krechler.spotr.ui.map

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.model.PublicSpot

/** The visible map area (what [SpotMap] reports after the camera stops). */
data class MapBounds(val minLat: Double, val maxLat: Double, val minLon: Double, val maxLon: Double)

/**
 * The map with public spots. STUB: a plain list until session Android 03 puts MapLibre here
 * (clusters from far away, type pins closer, tap = [onSpotTap]).
 */
@Composable
fun SpotMap(
    spots: List<PublicSpot>,
    selectedID: String?,
    onSpotTap: (PublicSpot) -> Unit,
    onBoundsChanged: (MapBounds) -> Unit,
    modifier: Modifier = Modifier,
) {
    LaunchedEffect(Unit) { onBoundsChanged(MapBounds(49.9, 50.2, 14.2, 14.7)) }
    LazyColumn(modifier.fillMaxSize().padding(top = 96.dp)) {
        items(spots, key = { it.id }) { spot ->
            Text(
                "${spot.name} (${stringResource(spot.type.nameRes)})",
                Modifier.clickable { onSpotTap(spot) }.padding(16.dp),
            )
        }
    }
}
