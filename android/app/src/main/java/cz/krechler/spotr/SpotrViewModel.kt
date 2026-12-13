package cz.krechler.spotr

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import cz.krechler.spotr.data.FilterStore
import cz.krechler.spotr.data.MySpots
import cz.krechler.spotr.data.PublicPhotoUpload
import cz.krechler.spotr.data.Repositories
import cz.krechler.spotr.model.Geohash
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.model.SpotFilter
import cz.krechler.spotr.ui.map.MapBounds
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** Main screen state: public spots of the visible tiles, the filter and the open card. */
class SpotrViewModel(app: Application) : AndroidViewModel(app) {
    private val filterStore = FilterStore(app)
    private val mySpots = MySpots(app)

    data class State(
        /** All downloaded public spots, by id (tiles stay in memory while the app runs). */
        val spots: Map<String, PublicSpot> = emptyMap(),
        val filter: SpotFilter = SpotFilter(),
        val selectedID: String? = null,
        /** The view is too big to fetch (zoom in). */
        val tooFar: Boolean = false,
        val loading: Boolean = false,
        val error: String? = null,
        /** Spots I added on this phone (they wait for a moderator, others do not see them yet). */
        val myIDs: Set<String> = emptySet(),
    ) {
        val visible: List<PublicSpot> get() = spots.values.filter { filter.matches(it) }
        val selected: PublicSpot? get() = selectedID?.let { spots[it] }
    }

    private val _state = MutableStateFlow(
        mySpots.load().let { mine ->
            State(filter = filterStore.load(), spots = mine.associateBy { it.id }, myIDs = mine.map { it.id }.toSet())
        },
    )
    val state: StateFlow<State> = _state.asStateFlow()

    private val loadedTiles = mutableSetOf<String>()
    var lastBounds: MapBounds? = null
        private set

    fun onBoundsChanged(bounds: MapBounds) {
        lastBounds = bounds
        val tiles = Geohash.tiles(bounds.minLat, bounds.maxLat, bounds.minLon, bounds.maxLon)
        if (tiles == null) {
            _state.update { it.copy(tooFar = true) }
            return
        }
        _state.update { it.copy(tooFar = false) }
        val missing = tiles.filter { it !in loadedTiles }
        if (missing.isEmpty()) return
        loadedTiles.addAll(missing)
        _state.update { it.copy(loading = true) }
        viewModelScope.launch {
            runCatching { Repositories.spots.spotsInTiles(missing) }
                .onSuccess { found ->
                    _state.update { s -> s.copy(spots = s.spots + found.associateBy { it.id }, loading = false, error = null) }
                }
                .onFailure { e ->
                    loadedTiles.removeAll(missing.toSet())
                    _state.update { it.copy(loading = false, error = e.message) }
                }
        }
    }

    fun select(spot: PublicSpot?) = _state.update { it.copy(selectedID = spot?.id) }

    fun setFilter(filter: SpotFilter) {
        filterStore.save(filter)
        _state.update { it.copy(filter = filter) }
    }

    /** Opens a spot from a link: downloads it when it is not on the map yet. */
    fun open(id: String) {
        viewModelScope.launch {
            val spot = _state.value.spots[id] ?: Repositories.spots.spot(id) ?: return@launch
            _state.update { it.copy(spots = it.spots + (spot.id to spot), selectedID = spot.id) }
        }
    }

    /** A spot I just added shows on the map right away and after a restart (it waits for moderation for others). */
    fun added(spot: PublicSpot, photos: List<PublicPhotoUpload>) {
        mySpots.add(spot, photos)
        _state.update { it.copy(spots = it.spots + (spot.id to spot), myIDs = it.myIDs + spot.id, selectedID = spot.id) }
    }

    fun isMine(spot: PublicSpot): Boolean = spot.id in _state.value.myIDs

    /** Photos of my spot saved on this phone (the public, blurred versions). */
    fun myPhotos(spot: PublicSpot): List<PublicPhoto> = if (isMine(spot)) mySpots.photos(spot) else emptyList()
}
