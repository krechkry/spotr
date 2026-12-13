package cz.krechler.spotr.ui.add

import android.Manifest
import android.content.Context
import android.net.Uri
import android.os.Build
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Notes
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material.icons.filled.PhotoCamera
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.TextFields
import androidx.compose.material.icons.filled.ZoomIn
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SmallFloatingActionButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import cz.krechler.spotr.R
import cz.krechler.spotr.data.PublicPhotoUpload
import cz.krechler.spotr.data.Publishers
import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.photocheck.OnSiteCheck
import cz.krechler.spotr.photocheck.PhotoPrep
import cz.krechler.spotr.photocheck.PreparedPhoto
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/** Most photos per spot (iOS `PinPlacer` photo picker `maxSelectionCount`). */
private const val MAX_PHOTOS = 10
/** Starting zoom on the map center (about 400 m across, close enough to save). */
private const val START_ZOOM = 16.0
/** Zoom on the place of a photo or on my location. */
private const val PLACE_ZOOM = 18.0

/** Where the pin came from (to move it to a photo's place only once, and only if the rider did not move it). */
private enum class PinSource { START, PHOTO, MY_LOCATION }

/** State of one "add a spot" screen. Lives as long as the screen (the app closes adding on rotation anyway). */
private class AddSpotState(startLat: Double, startLon: Double, private val scope: CoroutineScope) {
    val start = CameraRequest(startLat, startLon, START_ZOOM)
    var photos by mutableStateOf(listOf<PreparedPhoto>())
    var processing by mutableIntStateOf(0)
    var loadFailed by mutableStateOf(false)
    var draft by mutableStateOf(SpotDraft())
    var center by mutableStateOf(PinCenter(startLat, startLon, 0.0))
    var camera by mutableStateOf<CameraRequest?>(null)
    var pinSource by mutableStateOf(PinSource.START)
    var keptUnsure by mutableStateOf(setOf<String>())
    var publishing by mutableStateOf(false)
    var uploadFailed by mutableStateOf(false)
    var published by mutableStateOf<PublicSpot?>(null)
    /** The public photos that went with [published] (kept on the phone for my card). */
    var publishedPhotos: List<PublicPhotoUpload> = emptyList()

    val verdicts get() = photos.map { it.id to it.verdict }
    val question: NotSpotQuestion? get() = if (processing > 0) null else NotSpotRule.question(verdicts, keptUnsure)
    val publishable: List<PreparedPhoto> get() = NotSpotRule.publishable(verdicts).let { ids -> photos.filter { it.id in ids } }
    val completeness: SpotCompleteness get() = draft.completeness(hasPhoto = publishable.isNotEmpty())
    val isCloseEnough: Boolean get() = center.latitudeSpan == 0.0 || SaveZoom.isCloseEnough(center.latitudeSpan)
    val canPublish: Boolean get() = completeness.isReady && isCloseEnough && processing == 0 && question == null && !publishing
    val isDirty: Boolean get() = photos.isNotEmpty() || draft.name.isNotBlank() || draft.type != null || draft.note.isNotBlank()
    val hasLocatedPhoto: Boolean get() = photos.any { it.location != null }

    fun addPhotos(context: Context, uris: List<Uri>, onNoLocation: () -> Unit) {
        val room = MAX_PHOTOS - photos.size
        val picked = uris.take(maxOf(0, room))
        if (picked.isEmpty()) return
        processing += picked.size
        scope.launch {
            for (uri in picked) {
                val prepared = PhotoPrep.prepare(context, uri)
                processing -= 1
                if (prepared == null) { loadFailed = true; continue }
                photos = photos + prepared
                movePinToPhoto(prepared)
            }
            if (!hasLocatedPhoto) onNoLocation()
        }
    }

    /** The first photo with GPS puts the pin there (iOS: the spot from a photo starts at the photo's place). */
    fun movePinToPhoto(photo: PreparedPhoto) {
        val location = photo.location ?: return
        if (pinSource != PinSource.START) return
        pinSource = PinSource.PHOTO
        camera = CameraRequest(location.first, location.second, PLACE_ZOOM)
    }

    /** After the rider allowed photo locations: read the GPS of the picked photos again. */
    fun reloadLocations(context: Context) {
        scope.launch {
            val updated = photos.map { p ->
                if (p.location != null) p else {
                    val loc = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) { PhotoPrep.location(context, p.source) }
                    if (loc == null) p else PreparedPhoto(p.id, p.source, loc, p.origin, p.verdict, p.fullJpeg, p.thumbJpeg, p.preview, p.blurredFaces)
                }
            }
            photos = updated
            updated.firstOrNull { it.location != null }?.let { movePinToPhoto(it) }
        }
    }

    fun remove(ids: Collection<String>) {
        photos = photos.filter { it.id !in ids }
        keptUnsure = keptUnsure - ids.toSet()
    }

    fun publish() {
        if (!canPublish) return
        publishing = true
        uploadFailed = false
        scope.launch {
            val ok = publishable
            val located = ok.map { it.location }
            val spot = NewSpot.make(
                draft = draft,
                photoIDs = ok.map { it.id },
                latitude = center.latitude,
                longitude = center.longitude,
                verified = OnSiteCheck.isVerified(located, center.latitude, center.longitude),
            )
            val uploads = ok.map { PublicPhotoUpload(it.id, it.fullJpeg, it.thumbJpeg) }
            val result = Publishers.spots.publish(spot, uploads)
            publishing = false
            result.onSuccess { publishedPhotos = uploads; published = it }.onFailure { uploadFailed = true }
        }
    }
}

/**
 * Adding a spot full screen: photos (checked on the phone, faces blurred), the pin on a small map, type, name,
 * note, bust and best time, then Save and share. The spot is public and waits for a moderator.
 * [onDone] gets the new spot and its public photos (null = cancelled). [startLat]/[startLon] is the map center.
 */
@Composable
fun AddSpotScreen(startLat: Double, startLon: Double, onDone: (PublicSpot?, List<PublicPhotoUpload>) -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val state = remember { AddSpotState(startLat, startLon, scope) }
    val focus = LocalFocusManager.current
    var showNoLocation by remember { mutableStateOf(false) }
    var confirmDiscard by remember { mutableStateOf(false) }
    var locationDialog by remember { mutableStateOf<Int?>(null) }
    var locating by remember { mutableStateOf(false) }
    var cameraUri by remember { mutableStateOf<Uri?>(null) }

    // No GPS in the photos (the Android photo picker hides it): a short hint, the pin starts at the map center.
    // Not asking for access to all photos just for the location (decision 2026-12-13).
    val onNoLocation: () -> Unit = { showNoLocation = true }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(MAX_PHOTOS)) { uris ->
        state.addPhotos(context, uris, onNoLocation)
    }
    val pickPhotos: () -> Unit = { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { saved ->
        val uri = cameraUri ?: return@rememberLauncherForActivityResult
        cameraUri = null
        if (saved) state.addPhotos(context, listOf(uri), onNoLocation) else CameraPhoto.discard(context, uri)
    }
    val takePhoto: () -> Unit = {
        CameraPhoto.newUri(context)?.let { uri ->
            cameraUri = uri
            runCatching { camera.launch(uri) }.onFailure { CameraPhoto.discard(context, uri); cameraUri = null }
        }
    }
    val goToMyLocation: () -> Unit = {
        if (!MyLocation.isOn(context)) {
            locationDialog = R.string.add_location_off
        } else {
            locating = true
            scope.launch {
                val loc = MyLocation.current(context)
                locating = false
                if (loc != null) {
                    state.pinSource = PinSource.MY_LOCATION
                    state.camera = CameraRequest(loc.latitude, loc.longitude, PLACE_ZOOM)
                }
            }
        }
    }
    val locationPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
        if (result.values.any { it }) {
            goToMyLocation()
        } else {
            locationDialog = R.string.add_location_denied
        }
    }
    val close: () -> Unit = {
        if (state.isDirty && state.published == null) {
            confirmDiscard = true
        } else {
            onDone(null, emptyList())
        }
    }

    // Adding starts with picking photos (like iOS from the + button). Cancelling leaves the empty form.
    LaunchedEffect(Unit) { pickPhotos() }
    BackHandler(enabled = !state.publishing) { close() }

    Surface(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = close, enabled = !state.publishing) {
                    Icon(Icons.Filled.Close, contentDescription = stringResource(R.string.add_close))
                }
                Text(stringResource(R.string.add_title), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.ExtraBold)
            }
            // While typing the map gets small, so the form has room above the keyboard.
            @OptIn(ExperimentalLayoutApi::class)
            val typing = WindowInsets.isImeVisible
            val mapHeight by animateDpAsState(if (typing) 96.dp else 240.dp, label = "mapHeight")
            Box(Modifier.fillMaxWidth().height(mapHeight)) {
                PinMap(
                    start = state.start,
                    request = state.camera,
                    pinType = state.draft.type,
                    onCenter = { state.center = it },
                    modifier = Modifier.fillMaxSize(),
                )
                if (!typing) Surface(
                    Modifier.align(Alignment.TopCenter).padding(8.dp),
                    shape = RoundedCornerShape(50),
                    color = MaterialTheme.colorScheme.surface.copy(alpha = 0.92f),
                    tonalElevation = 2.dp,
                ) {
                    Text(
                        stringResource(R.string.add_pin_hint),
                        style = MaterialTheme.typography.labelMedium,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp),
                    )
                }
                if (!typing) SmallFloatingActionButton(
                    onClick = {
                        if (MyLocation.isAllowed(context)) goToMyLocation() else locationPermission.launch(MyLocation.permissions)
                    },
                    modifier = Modifier.align(Alignment.BottomEnd).padding(10.dp),
                ) {
                    if (locating) CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                    else Icon(Icons.Filled.MyLocation, contentDescription = stringResource(R.string.add_my_location))
                }
            }
            HorizontalDivider()
            Column(
                Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(18.dp),
            ) {
                PhotosSection(
                    state = state,
                    showNoLocation = showNoLocation,
                    onPick = pickPhotos,
                    onTake = if (CameraPhoto.isSupported) takePhoto else null,
                )
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    FieldTitle(stringResource(R.string.add_name), Icons.Filled.TextFields)
                    OutlinedTextField(
                        value = state.draft.name,
                        onValueChange = { new ->
                            val edit = TextLimits.edit(state.draft.name, new, TextKind.SPOT_NAME)
                            state.draft = state.draft.copy(name = edit.text)
                            if (edit.submitted) focus.clearFocus()
                        },
                        placeholder = { Text(stringResource(R.string.add_name)) },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences, imeAction = ImeAction.Done),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    FieldTitle(stringResource(R.string.add_type), Icons.Filled.Place)
                    TypePicker(state.draft.type) { state.draft = state.draft.withType(it) }
                }
                if (cz.krechler.spotr.model.SpotGroup.extraChoices(state.draft.type).isNotEmpty()) {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        FieldTitle(stringResource(R.string.add_more_types), Icons.Filled.GridView)
                        ExtraTypesChips(state.draft.type, state.draft.extraTypes) { state.draft = state.draft.toggleExtra(it) }
                    }
                }
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    FieldTitle(stringResource(R.string.add_description), Icons.AutoMirrored.Filled.Notes, optional = true)
                    val count = TextLimits.count(state.draft.note)
                    OutlinedTextField(
                        value = state.draft.note,
                        onValueChange = { new ->
                            val edit = TextLimits.edit(state.draft.note, new, TextKind.SPOT_NOTE)
                            state.draft = state.draft.copy(note = edit.text)
                            if (edit.submitted) focus.clearFocus()
                        },
                        placeholder = { Text(stringResource(R.string.add_description_hint)) },
                        minLines = 2,
                        maxLines = 6,
                        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
                        supportingText = if (TextLimits.showsCounter(count, TextKind.SPOT_NOTE)) {
                            { Text("$count / ${TextKind.SPOT_NOTE.limit}") }
                        } else null,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                if (!state.draft.isPark) {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        FieldTitle(stringResource(R.string.add_bust), Icons.Filled.Security)
                        BustPicker(state.draft.bust) { state.draft = state.draft.copy(bust = it) }
                    }
                }
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    FieldTitle(stringResource(R.string.add_best_time), Icons.Filled.Schedule, optional = true)
                    BestTimeChips(state.draft.bestTime) { state.draft = state.draft.toggleBestTime(it) }
                }
                Spacer(Modifier.height(4.dp))
            }
            // The bottom bar comes back when the keyboard goes away (Done or the back gesture).
            if (!typing) HorizontalDivider()
            if (!typing) Column(Modifier.padding(horizontal = 16.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                CompletenessMeter(state.completeness)
                PublishButton(state, onZoomIn = {
                    state.camera = CameraRequest(state.center.latitude, state.center.longitude, SaveZoom.TARGET_ZOOM)
                })
                Text(
                    stringResource(R.string.add_shared_anonymously),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.align(Alignment.CenterHorizontally),
                )
            }
        }
    }

    state.question?.let { q ->
        NotSpotSheet(
            question = q,
            thumbnails = state.photos.filter { it.id in q.photoIDs }.map { it.preview },
            onRemove = { state.remove(q.photoIDs) },
            onChooseAnother = { state.remove(q.photoIDs); pickPhotos() },
            onKeep = { state.keptUnsure = state.keptUnsure + q.photoIDs },
        )
    }
    if (state.loadFailed) {
        AlertDialog(
            onDismissRequest = { state.loadFailed = false },
            confirmButton = { TextButton(onClick = { state.loadFailed = false }) { Text(stringResource(R.string.add_ok)) } },
            text = { Text(stringResource(R.string.add_photo_load_failed)) },
        )
    }
    if (state.uploadFailed) {
        AlertDialog(
            onDismissRequest = { state.uploadFailed = false },
            confirmButton = { TextButton(onClick = { state.uploadFailed = false }) { Text(stringResource(R.string.add_ok)) } },
            text = { Text(stringResource(R.string.add_upload_failed)) },
        )
    }
    locationDialog?.let { message ->
        AlertDialog(
            onDismissRequest = { locationDialog = null },
            confirmButton = {
                TextButton(onClick = { locationDialog = null; MyLocation.openAppSettings(context) }) {
                    Text(stringResource(R.string.add_settings))
                }
            },
            dismissButton = { TextButton(onClick = { locationDialog = null }) { Text(stringResource(R.string.add_close)) } },
            text = { Text(stringResource(message)) },
        )
    }
    if (confirmDiscard) {
        AlertDialog(
            onDismissRequest = { confirmDiscard = false },
            title = { Text(stringResource(R.string.add_discard_title)) },
            confirmButton = { TextButton(onClick = { confirmDiscard = false; onDone(null, emptyList()) }) { Text(stringResource(R.string.add_discard)) } },
            dismissButton = { TextButton(onClick = { confirmDiscard = false }) { Text(stringResource(R.string.add_keep_editing)) } },
        )
    }
    state.published?.let { spot ->
        // The spot is uploaded: say it waits for a moderator, then back to the map (it shows there for me).
        AlertDialog(
            onDismissRequest = { onDone(spot, state.publishedPhotos) },
            title = { Text(stringResource(R.string.add_waiting_title)) },
            text = { Text(stringResource(R.string.add_waiting_text)) },
            confirmButton = { TextButton(onClick = { onDone(spot, state.publishedPhotos) }) { Text(stringResource(R.string.add_ok)) } },
        )
    }
}

@Composable
private fun PhotosSection(state: AddSpotState, showNoLocation: Boolean, onPick: () -> Unit, onTake: (() -> Unit)?) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        FieldTitle(stringResource(R.string.add_photos), Icons.Filled.PhotoLibrary)
        if (state.photos.isNotEmpty() || state.processing > 0) {
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                itemsIndexed(state.photos, key = { _, p -> p.id }) { i, photo ->
                    Box(Modifier.size(96.dp)) {
                        Image(
                            photo.preview.asImageBitmap(),
                            contentDescription = null,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize().clip(RoundedCornerShape(14.dp)),
                        )
                        if (i == 0) {
                            Text(
                                stringResource(R.string.add_photo_cover),
                                style = MaterialTheme.typography.labelSmall,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                                modifier = Modifier.align(Alignment.BottomStart).padding(6.dp)
                                    .background(Color.Black.copy(alpha = 0.55f), RoundedCornerShape(50))
                                    .padding(horizontal = 6.dp, vertical = 2.dp),
                            )
                        }
                        Box(
                            Modifier.align(Alignment.TopEnd).padding(4.dp).size(26.dp).clip(CircleShape)
                                .background(Color.Black.copy(alpha = 0.55f)),
                            contentAlignment = Alignment.Center,
                        ) {
                            IconButton(onClick = { state.remove(listOf(photo.id)) }, modifier = Modifier.size(26.dp)) {
                                Icon(
                                    Icons.Filled.Close,
                                    contentDescription = stringResource(R.string.add_photo_remove),
                                    tint = Color.White,
                                    modifier = Modifier.size(16.dp),
                                )
                            }
                        }
                    }
                }
                if (state.processing > 0) {
                    item {
                        Box(
                            Modifier.size(96.dp).clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.surfaceVariant),
                            contentAlignment = Alignment.Center,
                        ) { CircularProgressIndicator(Modifier.size(28.dp), strokeWidth = 3.dp) }
                    }
                }
            }
        }
        if (state.processing > 0) {
            Text(stringResource(R.string.add_photos_checking), style = MaterialTheme.typography.bodySmall)
        } else if (state.photos.isNotEmpty()) {
            val hint = when {
                state.hasLocatedPhoto -> R.string.add_photo_located
                showNoLocation -> R.string.add_photo_no_location
                else -> null
            }
            hint?.let {
                // With a located photo also say the location is only used for the pin (iOS wording).
                val text = if (it == R.string.add_photo_located) {
                    stringResource(it) + ". " + stringResource(R.string.add_photo_location_privacy)
                } else {
                    stringResource(it)
                }
                Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilledTonalButton(
                onClick = onPick,
                enabled = state.photos.size < MAX_PHOTOS && state.processing == 0,
                modifier = Modifier.weight(1f).height(44.dp),
            ) {
                Icon(Icons.Filled.Add, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(if (state.photos.isEmpty()) R.string.add_photos_add else R.string.add_photos_more), fontWeight = FontWeight.Bold)
            }
            if (onTake != null) {
                FilledTonalButton(
                    onClick = onTake,
                    enabled = state.photos.size < MAX_PHOTOS && state.processing == 0,
                    modifier = Modifier.height(44.dp),
                ) {
                    Icon(Icons.Filled.PhotoCamera, contentDescription = stringResource(R.string.add_photo_take), modifier = Modifier.size(18.dp))
                }
            }
        }
        Text(
            stringResource(R.string.add_photos_note),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun PublishButton(state: AddSpotState, onZoomIn: () -> Unit) {
    val ready = state.completeness.isReady
    when {
        state.publishing -> Button(onClick = {}, enabled = false, modifier = Modifier.fillMaxWidth().height(52.dp)) {
            CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
            Spacer(Modifier.width(10.dp))
            Text(stringResource(R.string.add_uploading), fontWeight = FontWeight.ExtraBold)
        }
        !state.isCloseEnough -> FilledTonalButton(onClick = onZoomIn, modifier = Modifier.fillMaxWidth().height(52.dp)) {
            Icon(Icons.Filled.ZoomIn, contentDescription = null)
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.add_zoom_in), fontWeight = FontWeight.ExtraBold)
        }
        else -> Button(onClick = state::publish, enabled = state.canPublish, modifier = Modifier.fillMaxWidth().height(52.dp)) {
            Text(stringResource(if (ready) R.string.add_save_share else R.string.add_fill_rest), fontWeight = FontWeight.ExtraBold)
        }
    }
}
