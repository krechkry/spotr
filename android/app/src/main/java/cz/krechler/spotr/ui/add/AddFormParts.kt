package cz.krechler.spotr.ui.add

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.krechler.spotr.R
import cz.krechler.spotr.model.BustLevel
import cz.krechler.spotr.model.SpotGroup
import cz.krechler.spotr.model.SpotType

/** Field title, optional ones with a grey "optional" after it (iOS `FieldTitle`). */
@Composable
fun FieldTitle(title: String, icon: ImageVector, optional: Boolean = false) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
        Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.ExtraBold)
        if (optional) {
            Text(
                stringResource(R.string.add_optional),
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

/** Type picker: street spots first (no title), then skatepark and pumptracks with a small title (iOS `pickerSections`). */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun TypePicker(selected: SpotType?, onPick: (SpotType) -> Unit) {
    val sections = listOf(
        null to SpotGroup.STREET.types,
        stringResource(R.string.add_type_parks) to (SpotGroup.SKATEPARK.types + SpotGroup.PUMPTRACK.types),
    )
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        sections.forEach { (title, types) ->
            if (title != null) {
                Text(
                    title,
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.ExtraBold,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(top = 4.dp),
                )
            }
            TypeGrid(types, selected, onPick)
        }
    }
}

private const val TYPE_COLUMNS = 5

@Composable
private fun TypeGrid(types: List<SpotType>, selected: SpotType?, onPick: (SpotType) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
        types.chunked(TYPE_COLUMNS).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                row.forEach { t -> TypeButton(t, t == selected, Modifier.weight(1f)) { onPick(t) } }
                repeat(TYPE_COLUMNS - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun TypeButton(type: SpotType, isSelected: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val color = Color(type.color)
    val shape = RoundedCornerShape(14.dp)
    Column(
        modifier
            .clip(shape)
            .background(if (isSelected) color.copy(alpha = 0.2f) else MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.6f))
            .border(2.dp, if (isSelected) color else Color.Transparent, shape)
            .clickable(onClick = onClick)
            .padding(vertical = 7.dp, horizontal = 2.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(3.dp),
    ) {
        Image(
            painterResource(type.pinRes),
            contentDescription = stringResource(type.nameRes),
            modifier = Modifier.size(width = if (isSelected) 31.dp else 28.dp, height = if (isSelected) 37.dp else 33.dp),
        )
        Text(
            stringResource(type.shortNameRes),
            fontSize = 11.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            color = if (isSelected) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

/** Extra types as chips with an icon (the main type is not offered). Tap turns on / off (iOS `ExtraTypesChips`). */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ExtraTypesChips(mainType: SpotType?, selection: List<SpotType>, onToggle: (SpotType) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        SpotGroup.extraChoices(mainType).forEach { type ->
            val isOn = type in selection
            val color = Color(type.color)
            Row(
                Modifier
                    .clip(CircleShape)
                    .background(if (isOn) color.copy(alpha = 0.2f) else MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.6f))
                    .border(2.dp, if (isOn) color else Color.Transparent, CircleShape)
                    .clickable { onToggle(type) }
                    .padding(start = 6.dp, end = 10.dp, top = 5.dp, bottom = 5.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                Image(painterResource(type.pinRes), contentDescription = null, modifier = Modifier.size(width = 18.dp, height = 21.dp))
                Text(
                    stringResource(type.shortNameRes),
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold,
                    color = if (isOn) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

/** Short bust names for the segmented picker (iOS `BustLevel.shortName`). */
private val BustLevel.shortRes: Int
    get() = when (this) {
        BustLevel.UNKNOWN -> R.string.add_bust_unknown
        BustLevel.CHILL -> R.string.add_bust_chill
        BustLevel.SOMETIMES -> R.string.add_bust_sometimes
        BustLevel.INSTANT -> R.string.add_bust_instant
    }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BustPicker(selected: BustLevel, onPick: (BustLevel) -> Unit) {
    val levels = BustLevel.entries
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        levels.forEachIndexed { i, level ->
            SegmentedButton(
                selected = level == selected,
                onClick = { onPick(level) },
                shape = SegmentedButtonDefaults.itemShape(i, levels.size),
                icon = {},
                label = { Text(stringResource(level.shortRes), maxLines = 1, fontSize = 12.sp) },
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun BestTimeChips(selected: Set<BestTimeTag>, onToggle: (BestTimeTag) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        BestTimeTag.entries.forEach { tag ->
            FilterChip(
                selected = tag in selected,
                onClick = { onToggle(tag) },
                label = { Text(stringResource(tag.nameRes)) },
            )
        }
    }
}

/** "2 of 3 filled in" with bars and what is missing (iOS `CompletenessMeter`). */
@Composable
fun CompletenessMeter(state: SpotCompleteness) {
    val accent = MaterialTheme.colorScheme.primary
    val empty = MaterialTheme.colorScheme.surfaceVariant
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            val title = when {
                !state.isReady -> stringResource(R.string.add_filled_count, state.requiredFilled, state.required.size)
                state.bonusFilled == 0 -> stringResource(R.string.add_ready)
                else -> stringResource(R.string.add_ready_bonus, state.bonusFilled, state.bonus.size)
            }
            Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
            if (state.isReady) Icon(Icons.Filled.Verified, contentDescription = null, tint = accent)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            state.required.forEach { item ->
                Box(Modifier.weight(1f).height(6.dp).clip(CircleShape).background(if (item.isFilled) accent else empty))
            }
            Spacer(Modifier.width(6.dp))
            state.bonus.forEach { item ->
                Box(Modifier.width(28.dp).height(6.dp).clip(CircleShape).background(if (item.isFilled) accent.copy(alpha = 0.55f) else empty))
            }
        }
        val missing = @Composable { fields: List<SpotCompleteness.Field> -> fields.map { stringResource(it.labelRes) }.joinToString(", ") }
        if (!state.isReady) {
            Text(
                stringResource(R.string.add_still_needed, missing(state.missingRequired)),
                style = MaterialTheme.typography.bodySmall,
                fontWeight = FontWeight.SemiBold,
                color = Color(0xFFE08A00),
            )
        } else if (state.missingBonus.isNotEmpty()) {
            Text(
                stringResource(R.string.add_bonus, missing(state.missingBonus)),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}
