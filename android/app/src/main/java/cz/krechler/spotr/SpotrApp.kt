package cz.krechler.spotr

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.FilterAlt
import androidx.compose.material.icons.outlined.FilterAlt
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import cz.krechler.spotr.ui.add.AddSpotScreen
import cz.krechler.spotr.ui.card.SpotCard
import cz.krechler.spotr.ui.filter.FilterButton
import cz.krechler.spotr.ui.filter.FilterSheet
import cz.krechler.spotr.ui.filter.FilterSummaryPill
import cz.krechler.spotr.model.SpotFilter
import cz.krechler.spotr.ui.map.SpotMap

/** Main screen: the map full screen, filter button at the top, Add spot at the bottom, card as a sheet. */
@Composable
fun SpotrApp(vm: SpotrViewModel) {
    val state by vm.state.collectAsStateWithLifecycle()
    var showFilter by remember { mutableStateOf(false) }
    var adding by remember { mutableStateOf(false) }

    if (adding) {
        val b = vm.lastBounds
        AddSpotScreen(
            startLat = b?.let { (it.minLat + it.maxLat) / 2 } ?: 50.0755,
            startLon = b?.let { (it.minLon + it.maxLon) / 2 } ?: 14.4378,
            onDone = { spot, photos -> adding = false; spot?.let { vm.added(it, photos) } },
        )
        return
    }

    Box(Modifier.fillMaxSize()) {
        SpotMap(
            spots = state.visible,
            selectedID = state.selectedID,
            onSpotTap = vm::select,
            onBoundsChanged = vm::onBoundsChanged,
            modifier = Modifier.fillMaxSize(),
        )
        Row(
            Modifier.align(Alignment.TopStart).safeDrawingPadding().padding(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            FilterButton(filter = state.filter, onClick = { showFilter = true })
            if (state.loading) CircularProgressIndicator(Modifier.padding(start = 12.dp).padding(4.dp), strokeWidth = 2.dp)
        }
        if (state.filter.isActive) {
            FilterSummaryPill(
                shown = state.visible.size,
                total = state.spots.size,
                onClear = { vm.setFilter(SpotFilter()) },
                modifier = Modifier.align(Alignment.TopCenter).safeDrawingPadding().padding(top = 64.dp),
            )
        }
        if (state.tooFar) {
            Surface(
                Modifier.align(Alignment.TopCenter).safeDrawingPadding().padding(top = if (state.filter.isActive) 120.dp else 64.dp),
                shape = androidx.compose.foundation.shape.RoundedCornerShape(50),
                tonalElevation = 4.dp,
            ) { Text(stringResource(R.string.zoom_in_for_spots), Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) }
        }
        ExtendedFloatingActionButton(
            onClick = { adding = true },
            icon = { Icon(Icons.Filled.Add, contentDescription = null) },
            text = { Text(stringResource(R.string.add_spot)) },
            modifier = Modifier.align(Alignment.BottomEnd).safeDrawingPadding().padding(16.dp),
        )
    }

    state.selected?.let { spot ->
        SpotCard(
            spot = spot,
            isMine = spot.id in state.myIDs,
            localPhotos = { vm.myPhotos(it) },
            onDismiss = { vm.select(null) },
        )
    }
    if (showFilter) FilterSheet(filter = state.filter, onChange = vm::setFilter, onDismiss = { showFilter = false })
}
