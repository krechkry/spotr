package cz.krechler.spotr.ui.filter

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FilterAlt
import androidx.compose.material.icons.outlined.FilterAlt
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.R
import cz.krechler.spotr.model.SpotFilter

/**
 * Round filter button (iOS `FilterButton`): blue when the filter is on, with a red badge showing how many
 * choices are on (a whole selected group counts as one).
 */
@Composable
fun FilterButton(filter: SpotFilter, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val label = if (filter.isActive) {
        stringResource(R.string.filter_button_on, filter.activeCount)
    } else {
        stringResource(R.string.filter_title)
    }
    BadgedBox(
        badge = { if (filter.isActive) Badge { Text("${filter.activeCount}") } },
        modifier = modifier.semantics { contentDescription = label },
    ) {
        if (filter.isActive) {
            FilledIconButton(onClick = onClick) { Icon(Icons.Filled.FilterAlt, contentDescription = null) }
        } else {
            FilledTonalIconButton(onClick = onClick) { Icon(Icons.Outlined.FilterAlt, contentDescription = null) }
        }
    }
}

/** Short text for the filter, like "2 types" (a whole group counts as one). Null when the filter is off. */
@Composable
fun filterSummary(filter: SpotFilter): String? =
    if (filter.isActive) pluralStringResource(R.plurals.filter_choices, filter.activeCount, filter.activeCount) else null

/**
 * Pill under the filter button when the filter is on (iOS `FilterSummary`): how many spots are shown and a
 * quick Clear filter.
 */
@Composable
fun FilterSummaryPill(shown: Int, total: Int, onClear: () -> Unit, modifier: Modifier = Modifier) {
    Surface(modifier, shape = RoundedCornerShape(50), tonalElevation = 4.dp, shadowElevation = 2.dp) {
        Row(Modifier.padding(start = 14.dp, end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.filter_showing, shown, total))
            TextButton(onClick = onClear) { Text(stringResource(R.string.filter_clear), fontWeight = FontWeight.Bold) }
        }
    }
}
