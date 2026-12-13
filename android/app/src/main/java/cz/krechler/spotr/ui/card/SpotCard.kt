package cz.krechler.spotr.ui.card

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.model.PublicSpot

/**
 * Spot card as a bottom sheet. STUB until session Android 03 (photos, types, note, best time,
 * street knowledge, Navigate, Share, Report).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SpotCard(spot: PublicSpot, onDismiss: () -> Unit) {
    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(Modifier.padding(16.dp)) {
            Text(spot.name)
            Text(stringResource(spot.type.nameRes))
            Text(spot.note)
        }
    }
}
