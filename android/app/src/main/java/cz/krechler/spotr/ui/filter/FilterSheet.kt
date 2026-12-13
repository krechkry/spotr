package cz.krechler.spotr.ui.filter

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.model.SpotFilter

/** Type and group filter. STUB until session Android 04. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FilterSheet(filter: SpotFilter, onChange: (SpotFilter) -> Unit, onDismiss: () -> Unit) {
    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(Modifier.padding(16.dp)) { Text("Filter") }
    }
}
