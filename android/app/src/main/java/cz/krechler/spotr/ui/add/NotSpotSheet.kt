package cz.krechler.spotr.ui.add

import android.graphics.Bitmap
import androidx.annotation.StringRes
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Button
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import cz.krechler.spotr.R
import cz.krechler.spotr.photocheck.PhotoBlockReason
import cz.krechler.spotr.photocheck.PhotoVerdict

/**
 * The question right after picking photos: "This doesn't look like a spot" (iOS `NotSpotSheet`).
 * Android spots are always public, so there is no "Add just for me": a blocked photo can only be removed,
 * an unsure one can be kept (a moderator looks at it, every Android spot waits for moderation anyway).
 */
data class NotSpotQuestion(
    val photoIDs: List<String>,
    val reason: PhotoBlockReason,
    /** Blocked (only Remove) or unsure (Remove or Keep). */
    val blocked: Boolean,
    /** All photos of the spot are affected: "Choose another photo" instead of "Remove". */
    val isAll: Boolean,
) {
    val count: Int get() = photoIDs.size

    /** The "why" line. Unsure "screenshot" means no camera data (iOS `noCamera`), not a real screenshot. */
    @get:StringRes
    val whyRes: Int
        get() = if (!blocked && reason == PhotoBlockReason.SCREENSHOT) R.string.photo_why_no_camera else reason.whyRes

    /** Blocked photos add "Only photos of spots go public." (a screenshot says it already), unsure ones the moderator line. */
    @get:StringRes
    val tailRes: Int?
        get() = when {
            !blocked -> R.string.photo_unsure_text
            reason == PhotoBlockReason.SCREENSHOT -> null
            else -> R.string.photo_only_spots
        }
}

object NotSpotRule {
    /**
     * What to ask about the picked photos (id to verdict, in order). Blocked ones first (they must go),
     * then unsure ones the rider has not decided to keep yet. Null = nothing to ask.
     */
    fun question(photos: List<Pair<String, PhotoVerdict>>, keptUnsure: Set<String>): NotSpotQuestion? {
        val blocked = photos.filter { it.second is PhotoVerdict.Blocked }
        if (blocked.isNotEmpty()) {
            return NotSpotQuestion(
                photoIDs = blocked.map { it.first },
                reason = (blocked.first().second as PhotoVerdict.Blocked).reason,
                blocked = true,
                isAll = blocked.size == photos.size,
            )
        }
        val unsure = photos.filter { it.second is PhotoVerdict.Unsure && it.first !in keptUnsure }
        if (unsure.isNotEmpty()) {
            return NotSpotQuestion(
                photoIDs = unsure.map { it.first },
                reason = (unsure.first().second as PhotoVerdict.Unsure).reason,
                blocked = false,
                isAll = unsure.size == photos.size,
            )
        }
        return null
    }

    /** Photos that may go public: everything except blocked ones (unsure go to the moderator). */
    fun publishable(photos: List<Pair<String, PhotoVerdict>>): List<String> =
        photos.filter { it.second !is PhotoVerdict.Blocked }.map { it.first }
}

@Composable
fun NotSpotSheet(
    question: NotSpotQuestion,
    thumbnails: List<Bitmap>,
    onRemove: () -> Unit,
    onChooseAnother: () -> Unit,
    onKeep: () -> Unit,
) {
    Dialog(
        onDismissRequest = {},
        properties = DialogProperties(dismissOnBackPress = false, dismissOnClickOutside = false, usePlatformDefaultWidth = false),
    ) {
        Surface(
            Modifier.fillMaxWidth().padding(12.dp),
            shape = RoundedCornerShape(26.dp),
            tonalElevation = 6.dp,
        ) {
            Column(Modifier.padding(horizontal = 20.dp, vertical = 24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Thumbnails(thumbnails)
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        val title = when {
                            question.count > 1 && !question.isAll -> stringResource(
                                R.string.photo_not_spot_many,
                                pluralStringResource(R.plurals.photo_count, question.count, question.count),
                            )
                            question.blocked -> stringResource(R.string.photo_not_spot)
                            else -> stringResource(R.string.photo_maybe_not_spot)
                        }
                        Text(title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.ExtraBold)
                        val why = stringResource(question.whyRes)
                        val tail = question.tailRes?.let { stringResource(it) }
                        Text(
                            listOfNotNull(why, tail).joinToString(" "),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
                val removeText = when {
                    question.isAll && question.blocked -> R.string.photo_choose_another
                    question.count == 1 -> R.string.photo_remove_one
                    else -> R.string.photo_remove_many
                }
                Button(
                    onClick = if (question.isAll && question.blocked) onChooseAnother else onRemove,
                    modifier = Modifier.fillMaxWidth().height(50.dp),
                ) { Text(stringResource(removeText), fontWeight = FontWeight.Bold) }
                if (!question.blocked) {
                    FilledTonalButton(onClick = onKeep, modifier = Modifier.fillMaxWidth().height(50.dp)) {
                        Text(stringResource(R.string.photo_keep), fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

/** Up to three previews over each other with an orange warning badge (iOS `NotSpotSheet.thumbnails`). */
@Composable
private fun Thumbnails(thumbnails: List<Bitmap>) {
    Box(Modifier.size(84.dp)) {
        thumbnails.take(3).withIndex().reversed().forEach { (i, bitmap) ->
            Image(
                bitmap.asImageBitmap(),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier
                    .size(76.dp)
                    .offset(x = (-4 * i).dp)
                    .rotate(-6f * i)
                    .clip(RoundedCornerShape(16.dp))
                    .border(2.dp, MaterialTheme.colorScheme.surface, RoundedCornerShape(16.dp)),
            )
        }
        Box(
            Modifier.align(Alignment.BottomEnd).size(28.dp).clip(CircleShape).background(Color(0xFFFF9500)),
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Filled.Warning, contentDescription = null, tint = Color.White, modifier = Modifier.size(16.dp)) }
    }
}
