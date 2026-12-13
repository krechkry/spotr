package cz.krechler.spotr.ui.card

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.filled.AccessTime
import androidx.compose.material.icons.filled.Directions
import androidx.compose.material.icons.filled.Block
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.HourglassTop
import androidx.compose.material.icons.filled.PanTool
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import cz.krechler.spotr.R
import cz.krechler.spotr.SpotLink
import cz.krechler.spotr.data.Repositories
import cz.krechler.spotr.model.BestTimeTag
import cz.krechler.spotr.model.BustLevel
import cz.krechler.spotr.model.PublicKnowledge
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.model.SpotType
import java.util.Locale

/**
 * Spot card as a bottom sheet, like the iPhone card (`Spotr/Spot/SpotCard.swift`) for a public spot:
 * photos, name, group and type, extra types, Directions / Share / Report, note, bust, best time, author
 * and street knowledge (not for parks).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SpotCard(
    spot: PublicSpot,
    onDismiss: () -> Unit,
    isMine: Boolean = false,
    localPhotos: (PublicSpot) -> List<PublicPhoto> = { emptyList() },
) {
    val context = LocalContext.current
    val sheetState = rememberModalBottomSheetState()
    var photos by remember(spot.id) { mutableStateOf<List<PublicPhoto>>(emptyList()) }
    var knowledge by remember(spot.id) { mutableStateOf<List<PublicKnowledge>>(emptyList()) }
    var reporting by remember(spot.id) { mutableStateOf(false) }

    LaunchedEffect(spot.id) {
        // My spot waiting for a moderator: the public database does not give its photos yet, the phone has them.
        val mine = if (isMine) localPhotos(spot) else emptyList()
        photos = mine.ifEmpty { runCatching { Repositories.spots.photos(spot) }.getOrDefault(emptyList()) }
    }
    LaunchedEffect(spot.id) {
        if (!spot.type.isPark) knowledge = runCatching { Repositories.spots.knowledge(spot) }.getOrDefault(emptyList())
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(
            Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 24.dp)
                .navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            PhotoPager(spot, photos)
            if (isMine) ReviewBadge(spot.review)
            Header(spot)
            Actions(
                onDirections = { openDirections(context, spot) },
                onShare = { share(context, spot) },
                // Nobody reports their own spot.
                onReport = if (isMine) null else ({ reporting = true }),
            )
            Details(spot)
            if (!spot.type.isPark && knowledge.isNotEmpty()) {
                HorizontalDivider()
                KnowledgeSection(knowledge, onOpen = { openUrl(context, it) })
            }
        }
    }

    if (reporting) ReportDialog(spot = spot, onDismiss = { reporting = false })
}

// Photos

@Composable
private fun PhotoPager(spot: PublicSpot, photos: List<PublicPhoto>) {
    val shape = RoundedCornerShape(18.dp)
    Box(
        Modifier
            .fillMaxWidth()
            .height(if (photos.isEmpty()) 128.dp else 240.dp)
            .clip(shape)
            .background(Color(spot.type.color).copy(alpha = 0.14f)),
    ) {
        if (photos.isEmpty()) {
            Column(
                Modifier.fillMaxSize(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                Image(
                    painterResource(spot.type.pinRes),
                    contentDescription = null,
                    modifier = Modifier.width(48.dp).height(56.dp),
                )
                Spacer(Modifier.height(8.dp))
                Text(
                    stringResource(R.string.card_no_photo),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        } else {
            val pager = rememberPagerState { photos.size }
            HorizontalPager(pager, Modifier.fillMaxSize()) { page ->
                val photo = photos[page]
                AsyncImage(
                    model = photo.fullUrl ?: photo.thumbUrl,
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
            }
            if (photos.size > 1) {
                Surface(
                    Modifier.align(Alignment.BottomEnd).padding(10.dp),
                    shape = CircleShape,
                    color = Color.Black.copy(alpha = 0.55f),
                    contentColor = Color.White,
                ) {
                    Text(
                        stringResource(R.string.card_photo_counter, pager.currentPage + 1, photos.size),
                        style = MaterialTheme.typography.labelMedium,
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 4.dp),
                    )
                }
            }
        }
    }
}

// My spot: waiting for a moderator or not approved (like the iPhone card's review label)

@Composable
private fun ReviewBadge(review: String?) {
    val (text, info, color) = when (review) {
        "pending" -> Triple(R.string.card_waiting, R.string.card_waiting_info, Color(0xFFF5A623))
        "rejected" -> Triple(R.string.card_not_approved, R.string.card_not_approved_info, Color(0xFFE5484D))
        else -> return
    }
    Surface(shape = RoundedCornerShape(14.dp), color = color.copy(alpha = 0.14f)) {
        Row(Modifier.fillMaxWidth().padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(
                if (review == "pending") Icons.Filled.HourglassTop else Icons.Filled.Block,
                contentDescription = null,
                tint = color,
            )
            Spacer(Modifier.width(10.dp))
            Column {
                Text(stringResource(text), style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
                Text(
                    stringResource(info),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

// Name, group, types

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Header(spot: PublicSpot) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(
            spot.name,
            style = MaterialTheme.typography.headlineSmall,
            fontWeight = FontWeight.ExtraBold,
            maxLines = 3,
            overflow = TextOverflow.Ellipsis,
        )
        Row(verticalAlignment = Alignment.CenterVertically) {
            Image(painterResource(spot.type.pinRes), contentDescription = null, modifier = Modifier.width(30.dp).height(35.dp))
            Spacer(Modifier.width(10.dp))
            Column {
                // Group above the type ("Street spot" / "Handrail"). A skatepark would say it twice.
                if (spot.type.group.types.size > 1) {
                    Text(
                        stringResource(spot.type.group.singularRes),
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                Text(
                    stringResource(spot.type.nameRes),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                    color = typeTextColor(spot.type),
                )
            }
        }
        val extras = spot.extraTypes.filter { it != spot.type }.distinct()
        if (extras.isNotEmpty()) {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                extras.forEach { TypeChip(it) }
            }
        }
    }
}

@Composable
private fun TypeChip(type: SpotType) {
    Surface(
        shape = CircleShape,
        color = Color(type.color).copy(alpha = 0.14f),
    ) {
        Row(Modifier.padding(start = 6.dp, end = 12.dp, top = 4.dp, bottom = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Image(painterResource(type.pinRes), contentDescription = null, modifier = Modifier.width(18.dp).height(21.dp))
            Spacer(Modifier.width(6.dp))
            Text(stringResource(type.nameRes), style = MaterialTheme.typography.labelLarge)
        }
    }
}

/** Type color as text: the yellow and light green ones are too light on white, they use the darker glyph color. */
@Composable
private fun typeTextColor(type: SpotType): Color {
    val glyph = type.category.glyphColor
    return if (glyph != 0xFFFFFFFF) Color(glyph) else Color(type.color)
}

// Buttons

@Composable
private fun Actions(onDirections: () -> Unit, onShare: () -> Unit, onReport: (() -> Unit)?) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
        ActionTile(Icons.Filled.Directions, stringResource(R.string.card_directions), prominent = true, onClick = onDirections, modifier = Modifier.weight(1f))
        ActionTile(Icons.Filled.Share, stringResource(R.string.card_share), prominent = false, onClick = onShare, modifier = Modifier.weight(1f))
        if (onReport != null) {
            ActionTile(Icons.Filled.Flag, stringResource(R.string.card_report), prominent = false, onClick = onReport, modifier = Modifier.weight(1f))
        }
    }
}

/** Icon above the title, like the iPhone card's `ActionLabel`. Directions is the main one (filled). */
@Composable
private fun ActionTile(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    prominent: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(14.dp),
        color = if (prominent) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant,
        contentColor = if (prominent) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.primary,
        modifier = modifier.height(64.dp),
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(22.dp))
            Spacer(Modifier.height(4.dp))
            Text(title, style = MaterialTheme.typography.labelLarge, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

// Note, bust, best time, author

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Details(spot: PublicSpot) {
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        if (spot.note.isNotBlank()) {
            Text(spot.note.trim(), style = MaterialTheme.typography.bodyLarge)
        }
        if (!spot.type.isPark) {
            InfoRow(Icons.Filled.PanTool, stringResource(R.string.card_bust), Color(spot.bust.color)) {
                Text(
                    stringResource(spot.bust.nameRes),
                    color = if (spot.bust == BustLevel.UNKNOWN) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface,
                )
            }
        }
        val tags = BestTimeTag.list(spot.bestTimeTags)
        InfoRow(Icons.Filled.AccessTime, stringResource(R.string.card_best_time), MaterialTheme.colorScheme.onSurfaceVariant) {
            if (tags.isEmpty() && spot.bestTime.isBlank()) {
                Text(stringResource(R.string.card_unknown), color = MaterialTheme.colorScheme.onSurfaceVariant)
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (tags.isNotEmpty()) {
                        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            tags.forEach { tag ->
                                Surface(shape = CircleShape, color = MaterialTheme.colorScheme.primary.copy(alpha = 0.12f)) {
                                    Text(
                                        stringResource(tag.nameRes),
                                        style = MaterialTheme.typography.labelLarge,
                                        color = MaterialTheme.colorScheme.primary,
                                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 5.dp),
                                    )
                                }
                            }
                        }
                    }
                    if (spot.bestTime.isNotBlank()) Text(spot.bestTime.trim())
                }
            }
        }
        InfoRow(Icons.Filled.Person, stringResource(R.string.card_added_by), MaterialTheme.colorScheme.onSurfaceVariant) {
            // The name the author shared the spot under, without one anonymous.
            if (spot.authorName.isBlank()) {
                Text(stringResource(R.string.card_anonymous), color = MaterialTheme.colorScheme.onSurfaceVariant)
            } else {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(spot.authorName)
                    if (spot.verified) {
                        Spacer(Modifier.width(4.dp))
                        Icon(Icons.Filled.Verified, contentDescription = null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(16.dp))
                    }
                }
            }
        }
    }
}

@Composable
private fun InfoRow(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    tint: Color,
    content: @Composable () -> Unit,
) {
    Row(verticalAlignment = Alignment.Top) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.padding(top = 2.dp).size(20.dp))
        Spacer(Modifier.width(12.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            content()
        }
    }
}

// Street knowledge

@Composable
private fun KnowledgeSection(items: List<PublicKnowledge>, onOpen: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Column {
            Text(stringResource(R.string.card_street_knowledge), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            Text(
                stringResource(R.string.card_street_knowledge_info),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        // ABD first, then video parts (like iOS `KnowledgeOrder`).
        items.sortedBy { if (it.kind == "abd") 0 else 1 }.forEach { item -> KnowledgeRow(item, onOpen) }
    }
}

@Composable
private fun KnowledgeRow(item: PublicKnowledge, onOpen: (String) -> Unit) {
    val isAbd = item.kind != "video"
    val link = if (isAbd) null else VideoLink.parse(item.url)
    val url = link?.url(item.seconds ?: 0)
    val detail = knowledgeDetail(item, link)
    val orange = Color(0xFFFF9500)
    val red = Color(0xFFE8413A)
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(10.dp))
            .then(if (url != null) Modifier.clickable { onOpen(url) } else Modifier)
            .padding(vertical = 4.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Icon(
            if (isAbd) Icons.Filled.Verified else Icons.Filled.PlayCircle,
            contentDescription = null,
            tint = if (isAbd) orange else red,
            modifier = Modifier.padding(top = 1.dp).size(22.dp),
        )
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (isAbd) {
                    Surface(shape = CircleShape, color = orange, contentColor = Color.White) {
                        Text(
                            stringResource(R.string.card_abd),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Black,
                            modifier = Modifier.padding(horizontal = 6.dp, vertical = 1.dp),
                        )
                    }
                    Spacer(Modifier.width(6.dp))
                }
                Text(
                    item.title.ifBlank { stringResource(R.string.card_video_part) },
                    style = MaterialTheme.typography.bodyLarge,
                    fontWeight = FontWeight.SemiBold,
                )
            }
            if (detail.isNotEmpty()) {
                Text(detail, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        if (url != null) {
            Icon(
                Icons.AutoMirrored.Filled.OpenInNew,
                contentDescription = stringResource(R.string.card_open_video),
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(start = 8.dp, top = 2.dp).size(18.dp),
            )
        }
    }
}

/** Second line: "Honza, 2019" for ABD, "YouTube, from 1:23, Honza" for a video, plus who added it. */
@Composable
private fun knowledgeDetail(item: PublicKnowledge, link: VideoLink?): String {
    val parts = mutableListOf<String>()
    if (item.kind == "video") {
        link?.let { parts += it.site.label }
        val seconds = item.seconds ?: 0
        if (seconds > 0) parts += stringResource(R.string.card_video_from, VideoLink.formatTime(seconds))
    }
    if (item.rider.isNotBlank()) parts += item.rider.trim()
    if (item.`when`.isNotBlank()) parts += item.`when`.trim()
    if (item.authorName.isNotBlank()) parts += stringResource(R.string.card_knowledge_added_by, item.authorName.trim())
    return parts.joinToString(", ")
}

// Intents

/** Maps app via `geo:` with the spot's coordinates, without one Google Maps in the browser. */
private fun openDirections(context: Context, spot: PublicSpot) {
    val ll = String.format(Locale.ROOT, "%.6f,%.6f", spot.latitude, spot.longitude)
    val label = Uri.encode(spot.name.ifBlank { "Spotr" })
    val geo = Intent(Intent.ACTION_VIEW, Uri.parse("geo:$ll?q=$ll($label)"))
    try {
        context.startActivity(geo)
    } catch (_: ActivityNotFoundException) {
        openUrl(context, "https://www.google.com/maps/search/?api=1&query=$ll")
    }
}

/** Android share sheet with "Name (Type)" and the spot's short link, like iOS `Navigation.shareText`. */
private fun share(context: Context, spot: PublicSpot) {
    val link = SpotLink.url(spot.id) ?: return
    val typeName = context.getString(spot.type.nameRes)
    val title = if (spot.name.isBlank()) typeName else "${spot.name} ($typeName)"
    val send = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_TEXT, "$title\n$link")
        putExtra(Intent.EXTRA_TITLE, title)
    }
    context.startActivity(Intent.createChooser(send, null))
}

private fun openUrl(context: Context, url: String) {
    try {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
    } catch (_: ActivityNotFoundException) {
    }
}

