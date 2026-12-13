package cz.krechler.spotr.ui.card

import android.widget.Toast
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.R
import cz.krechler.spotr.data.SpotReporters
import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.model.ReportReason
import kotlinx.coroutines.launch

/** Same limit as iOS `TextKind.reportNote`. */
private const val NOTE_LIMIT = 300

/**
 * Report a spot: a reason is required (Other needs a few words), then Send. Like iOS `ReportSheet`.
 * After sending a short "Thanks. Reported." confirmation.
 */
@Composable
fun ReportDialog(spot: PublicSpot, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reason by remember { mutableStateOf<ReportReason?>(null) }
    var note by remember { mutableStateOf("") }
    var sending by remember { mutableStateOf(false) }
    val noteFocus = remember { FocusRequester() }
    val canSend = reason?.let { !it.needsNote || note.isNotBlank() } == true && !sending

    AlertDialog(
        onDismissRequest = { if (!sending) onDismiss() },
        title = { Text(stringResource(R.string.card_report_title)) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Text(
                    stringResource(R.string.card_report_why),
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                ReportReason.choices.forEach { item ->
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .selectable(selected = reason == item, role = Role.RadioButton, enabled = !sending) { reason = item }
                            .padding(vertical = 2.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        RadioButton(selected = reason == item, onClick = null)
                        Text(stringResource(item.nameRes), Modifier.padding(start = 10.dp))
                    }
                }
                if (reason?.needsNote == true) {
                    LaunchedEffect(Unit) { runCatching { noteFocus.requestFocus() } }
                    OutlinedTextField(
                        value = note,
                        onValueChange = { note = it.take(NOTE_LIMIT) },
                        placeholder = { Text(stringResource(R.string.card_report_note_hint)) },
                        minLines = 2,
                        maxLines = 4,
                        enabled = !sending,
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
                        modifier = Modifier.fillMaxWidth().padding(top = 6.dp).focusRequester(noteFocus),
                    )
                }
                Spacer(Modifier.height(10.dp))
                Text(
                    stringResource(R.string.card_report_footer),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        },
        confirmButton = {
            TextButton(
                enabled = canSend,
                onClick = {
                    val chosen = reason ?: return@TextButton
                    sending = true
                    scope.launch {
                        val result = runCatching {
                            SpotReporters.current.report(spot, chosen, if (chosen.needsNote) note.trim() else "")
                        }
                        sending = false
                        if (result.isSuccess) {
                            Toast.makeText(context, R.string.card_report_thanks, Toast.LENGTH_SHORT).show()
                            onDismiss()
                        } else {
                            Toast.makeText(context, R.string.card_report_failed, Toast.LENGTH_LONG).show()
                        }
                    }
                },
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (sending) CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp)
                    Text(stringResource(R.string.card_report_send))
                }
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss, enabled = !sending) { Text(stringResource(R.string.card_report_cancel)) }
        },
    )
}
