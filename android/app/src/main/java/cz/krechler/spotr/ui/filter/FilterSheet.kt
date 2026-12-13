package cz.krechler.spotr.ui.filter

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.RemoveCircle
import androidx.compose.material.icons.outlined.Circle
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.R
import cz.krechler.spotr.model.CheckState
import cz.krechler.spotr.model.SpotFilter
import cz.krechler.spotr.model.SpotGroup
import cz.krechler.spotr.model.SpotType
import kotlinx.coroutines.launch

/**
 * The filter (iOS `FilterSheet`, only the type part): main groups (Skateparks, Pumptracks, Street spots)
 * and under each group its types in two columns. Tap on a group selects or removes the whole group.
 * Nothing selected = all spots, all checks matte grey; selected ones are blue. Map colors
 * (`SpotCategory`) are not shown here.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FilterSheet(filter: SpotFilter, onChange: (SpotFilter) -> Unit, onDismiss: () -> Unit) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            TextButton(onClick = { onChange(SpotFilter()) }, enabled = filter.isActive) {
                Text(stringResource(R.string.filter_clear))
            }
            Text(
                stringResource(R.string.filter_title),
                Modifier.weight(1f),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
            )
            TextButton(onClick = {
                scope.launch { sheetState.hide() }.invokeOnCompletion { onDismiss() }
            }) {
                Text(stringResource(R.string.filter_done), fontWeight = FontWeight.SemiBold)
            }
        }
        LazyColumn(Modifier.fillMaxWidth().navigationBarsPadding()) {
            item {
                Text(
                    stringResource(R.string.filter_spots).uppercase(),
                    Modifier.padding(start = 20.dp, top = 8.dp, bottom = 4.dp),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            items(SpotGroup.entries, key = { it.name }) { group ->
                GroupSection(group, filter, onChange)
            }
            item {
                Text(
                    stringResource(R.string.filter_footer),
                    Modifier.padding(start = 20.dp, end = 20.dp, top = 4.dp, bottom = 24.dp),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

/** One main group: a bigger row with icon, name and tri-state check, under it its types (Skatepark has none). */
@Composable
private fun GroupSection(group: SpotGroup, filter: SpotFilter, onChange: (SpotFilter) -> Unit) {
    val mark = filter.state(of = group)
    val stateText = mark.description()
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(role = Role.Checkbox) { onChange(filter.toggle(group)) }
            .semantics { stateDescription = stateText }
            .padding(horizontal = 20.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        PinIcon(group.iconType, 30.dp)
        Spacer(Modifier.width(12.dp))
        Text(
            stringResource(group.nameRes),
            Modifier.weight(1f),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.ExtraBold,
        )
        CheckMark(mark, 26.dp)
    }
    val types = group.types
    if (types.size > 1) {
        types.chunked(2).forEach { pair ->
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 3.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                pair.forEach { type ->
                    TypeCell(type, filter.state(of = type), Modifier.weight(1f)) { onChange(filter.toggle(type)) }
                }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
        }
        Spacer(Modifier.height(6.dp))
    }
    HorizontalDivider(Modifier.padding(top = 4.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f))
}

/**
 * One type in a compact cell: small pin icon, name and check. Selected = background and border in the type
 * color with a blue check (iOS `TypeRow`).
 */
@Composable
private fun TypeCell(type: SpotType, mark: CheckState, modifier: Modifier, onClick: () -> Unit) {
    val isOn = mark == CheckState.SELECTED
    val typeColor = Color(type.color)
    val shape = RoundedCornerShape(10.dp)
    val stateText = mark.description()
    Row(
        modifier
            .clip(shape)
            .background(if (isOn) typeColor.copy(alpha = 0.18f) else MaterialTheme.colorScheme.surfaceContainerHighest)
            .then(if (isOn) Modifier.border(BorderStroke(1.5.dp, typeColor), shape) else Modifier)
            .clickable(role = Role.Checkbox, onClick = onClick)
            .semantics { stateDescription = stateText }
            .padding(horizontal = 8.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        PinIcon(type, 22.dp)
        Spacer(Modifier.width(6.dp))
        Text(
            stringResource(type.nameRes),
            Modifier.weight(1f),
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = FontWeight.SemiBold,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
        )
        Spacer(Modifier.width(4.dp))
        CheckMark(mark, 20.dp)
    }
}

/** Pin icon cropped to its body (the top square of the 144 x 168 PNG, without the tip). */
@Composable
private fun PinIcon(type: SpotType, size: Dp) {
    Image(
        painterResource(type.pinRes),
        contentDescription = null,
        modifier = Modifier.size(size),
        contentScale = ContentScale.Crop,
        alignment = Alignment.TopCenter,
    )
}

/** The check symbol by state: blue check, matte grey check, empty circle, or blue dash. */
@Composable
private fun CheckMark(state: CheckState, size: Dp) {
    val blue = MaterialTheme.colorScheme.primary
    val (icon, tint) = when (state) {
        CheckState.SELECTED -> Icons.Filled.CheckCircle to blue
        CheckState.ALL_BY_DEFAULT -> Icons.Filled.CheckCircle to
            MaterialTheme.colorScheme.outline.copy(alpha = 0.45f)
        CheckState.OFF -> Icons.Outlined.Circle to
            MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f)
        CheckState.PARTIAL -> Icons.Filled.RemoveCircle to blue
    }
    Box(Modifier.size(size), contentAlignment = Alignment.Center) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(size))
    }
}

/** What TalkBack says about a check. */
@Composable
private fun CheckState.description(): String = when (this) {
    CheckState.SELECTED -> stringResource(R.string.filter_check_selected)
    CheckState.ALL_BY_DEFAULT -> stringResource(R.string.filter_check_all)
    CheckState.OFF -> stringResource(R.string.filter_check_off)
    CheckState.PARTIAL -> stringResource(R.string.filter_check_partial)
}
