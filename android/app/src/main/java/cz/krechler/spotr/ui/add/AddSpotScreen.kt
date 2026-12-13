package cz.krechler.spotr.ui.add

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import cz.krechler.spotr.model.PublicSpot

/**
 * Adding a spot full screen: photo, pin, type, name, note, photo check and face blur. STUB until session
 * Android 05. [onDone] gets the new spot (null = cancelled). [startLat]/[startLon] is the map center.
 */
@Composable
fun AddSpotScreen(startLat: Double, startLon: Double, onDone: (PublicSpot?) -> Unit) {
    Surface(Modifier.fillMaxSize()) {
        Box(contentAlignment = Alignment.Center) {
            TextButton(onClick = { onDone(null) }) { Text("Add spot (coming)") }
        }
    }
}
