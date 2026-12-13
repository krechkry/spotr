package cz.krechler.spotr.ui.map

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Looper
import android.util.DisplayMetrics
import cz.krechler.spotr.model.PublicSpot
import java.util.Locale
import cz.krechler.spotr.model.SpotCategory
import cz.krechler.spotr.model.SpotType
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.location.LocationComponentActivationOptions
import org.maplibre.android.location.modes.CameraMode
import org.maplibre.android.location.modes.RenderMode
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.expressions.Expression
import org.maplibre.android.style.expressions.Expression.all
import org.maplibre.android.style.expressions.Expression.coalesce
import org.maplibre.android.style.expressions.Expression.color
import org.maplibre.android.style.expressions.Expression.eq
import org.maplibre.android.style.expressions.Expression.get
import org.maplibre.android.style.expressions.Expression.gte
import org.maplibre.android.style.expressions.Expression.has
import org.maplibre.android.style.expressions.Expression.literal
import org.maplibre.android.style.expressions.Expression.not
import org.maplibre.android.style.expressions.Expression.product
import org.maplibre.android.style.expressions.Expression.step
import org.maplibre.android.style.expressions.Expression.stop
import org.maplibre.android.style.expressions.Expression.switchCase
import org.maplibre.android.style.layers.Property
import org.maplibre.android.style.layers.PropertyFactory.iconAllowOverlap
import org.maplibre.android.style.layers.PropertyFactory.iconAnchor
import org.maplibre.android.style.layers.PropertyFactory.iconIgnorePlacement
import org.maplibre.android.style.layers.PropertyFactory.iconImage
import org.maplibre.android.style.layers.PropertyFactory.iconSize
import org.maplibre.android.style.layers.PropertyFactory.symbolSortKey
import org.maplibre.android.style.layers.PropertyFactory.symbolZOrder
import org.maplibre.android.style.layers.PropertyFactory.textAllowOverlap
import org.maplibre.android.style.layers.PropertyFactory.textColor
import org.maplibre.android.style.layers.PropertyFactory.textField
import org.maplibre.android.style.layers.PropertyFactory.textFont
import org.maplibre.android.style.layers.PropertyFactory.textIgnorePlacement
import org.maplibre.android.style.layers.PropertyFactory.textSize
import org.maplibre.android.style.layers.SymbolLayer
import org.maplibre.android.style.sources.GeoJsonOptions
import org.maplibre.android.style.sources.GeoJsonSource
import org.maplibre.geojson.Feature
import org.maplibre.geojson.FeatureCollection
import org.maplibre.geojson.Point

/** Everything MapLibre: style, spot source and layers, taps, camera memory and My location. */
internal class SpotMapController(
    private val context: Context,
    private val mapView: MapView,
    private val onSpotTap: (String) -> Unit,
    private val onBoundsChanged: (MapBounds) -> Unit,
) {
    private var map: MapLibreMap? = null
    private var source: GeoJsonSource? = null
    private var pinLayer: SymbolLayer? = null
    private var pendingSpots: List<PublicSpot> = emptyList()
    private var selectedID: String? = null
    private var pendingFocus: PublicSpot? = null
    private var topInset = 0
    private val density = context.resources.displayMetrics.density
    private val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    init {
        mapView.getMapAsync { m ->
            map = m
            m.uiSettings.isLogoEnabled = false
            // Attribution is shown as text by SpotMap (always visible, not hidden behind an (i) button).
            m.uiSettings.isAttributionEnabled = false
            m.uiSettings.isTiltGesturesEnabled = false
            applyCompassMargins()
            m.cameraPosition = savedCamera()
            m.setStyle(Style.Builder().fromUri(STYLE_URL)) { style -> setUp(m, style) }
            m.addOnCameraIdleListener {
                reportBounds()
                saveCamera()
            }
            m.addOnMapClickListener { point -> handleTap(m, point) }
        }
    }

    // Style, source and layers

    private fun setUp(m: MapLibreMap, style: Style) {
        localizeLabels(style)
        addPinImages(style)
        addBubbleImages(style)
        val options = GeoJsonOptions()
            .withCluster(true)
            .withClusterMaxZoom(CLUSTER_MAX_ZOOM)
            .withClusterRadius(CLUSTER_RADIUS)
        // How many spots of each color category a cluster has (for the ring in the most common color).
        for (category in SpotCategory.entries) {
            options.withClusterProperty(
                countKey(category),
                literal("+"),
                switchCase(eq(get(KEY_CATEGORY), literal(category.name)), literal(1), literal(0)),
            )
        }
        val src = GeoJsonSource(SOURCE_ID, FeatureCollection.fromFeatures(emptyList()), options)
        style.addSource(src)
        source = src

        // Cluster: white bubble with a ring in the most common color and the count. A symbol (not a circle
        // layer), so map labels move out of its way instead of running through it.
        style.addLayer(
            SymbolLayer(CLUSTER_LAYER, SOURCE_ID)
                .withFilter(has("point_count"))
                .withProperties(
                    iconImage(dominantBubble()),
                    iconSize(step(get("point_count"), literal(0.68f), stop(10, 0.78f), stop(50, 0.88f), stop(200, 1f))),
                    iconAllowOverlap(true),
                    iconIgnorePlacement(false),
                    textField(Expression.toString(get("point_count"))),
                    textFont(arrayOf("Noto Sans Bold")),
                    textSize(step(get("point_count"), literal(14f), stop(100, 13f))),
                    textColor(color(0xFF1C1C1E.toInt())),
                    textAllowOverlap(true),
                    textIgnorePlacement(true),
                ),
        )
        val pins = SymbolLayer(PIN_LAYER, SOURCE_ID)
            .withFilter(not(has("point_count")))
            .withProperties(
                iconImage(get(KEY_ICON)),
                iconAnchor(Property.ICON_ANCHOR_BOTTOM),
                iconAllowOverlap(true),
                iconIgnorePlacement(false),
                symbolZOrder(Property.SYMBOL_Z_ORDER_AUTO),
            )
        style.addLayer(pins)
        pinLayer = pins
        applySelection()
        setSpots(pendingSpots)
        mapView.post {
            reportBounds()
            focusPending()
        }
    }

    /** Place names in the phone's language when the map has them ("Praha" in Czech), else the local name. */
    private fun localizeLabels(style: Style) {
        val language = Locale.getDefault().language
        val name = coalesce(get("name:$language"), get("name"))
        for (layer in style.layers) {
            if (layer !is SymbolLayer) continue
            val field = layer.textField
            val text = field.expression?.toString() ?: field.value?.toString() ?: continue
            if ("name" in text && "ref" !in text) layer.setProperties(textField(name))
        }
    }

    /** All 17 pins as style images, about [PIN_WIDTH_DP] wide at icon size 1 (the PNG is 144 x 168 px). */
    private fun addPinImages(style: Style) {
        val images = HashMap<String, Bitmap>()
        for (type in SpotType.entries) {
            val bitmap = BitmapFactory.decodeResource(context.resources, type.pinRes) ?: continue
            // MapLibre takes the bitmap's density as the pixel ratio: 144 px wide = PIN_WIDTH_DP.
            bitmap.density = (bitmap.width / PIN_WIDTH_DP * DisplayMetrics.DENSITY_DEFAULT).toInt()
            images[iconName(type)] = bitmap
        }
        style.addImages(images)
    }

    /** Cluster bubbles, one per ring color, [BUBBLE_DP] wide at icon size 1. */
    private fun addBubbleImages(style: Style) {
        val metrics = context.resources.displayMetrics
        val size = (BUBBLE_DP * density).toInt()
        val ring = 4.5f * density
        val images = HashMap<String, Bitmap>()
        for (category in SpotCategory.entries) {
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val c = size / 2f
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            // Soft shadow, so the bubble stands out on light map areas.
            paint.color = 0x33000000
            canvas.drawCircle(c, c + density, c - density, paint)
            paint.color = 0xFFFFFFFF.toInt()
            canvas.drawCircle(c, c, c - 1.5f * density, paint)
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = ring
            paint.color = category.color.toInt()
            canvas.drawCircle(c, c, c - 1.5f * density - ring / 2, paint)
            bitmap.density = metrics.densityDpi
            images[bubbleName(category)] = bitmap
        }
        style.addImages(images)
    }

    /** Bubble of a cluster: ring in the category with the most spots (ties: the first in [SpotCategory] order). */
    private fun dominantBubble(): Expression {
        val categories = SpotCategory.entries
        val args = mutableListOf<Expression>()
        for (category in categories) {
            val beatsOthers = categories.filter { it != category }
                .map { gte(get(countKey(category)), get(countKey(it))) }
            args += all(*beatsOthers.toTypedArray())
            args += literal(bubbleName(category))
        }
        args += literal(bubbleName(SpotCategory.OTHER))
        return switchCase(*args.toTypedArray())
    }

    // Data

    fun setSpots(spots: List<PublicSpot>) {
        pendingSpots = spots
        val src = source ?: return
        src.setGeoJson(FeatureCollection.fromFeatures(spots.map(::feature)))
    }

    private fun feature(spot: PublicSpot): Feature {
        val feature = Feature.fromGeometry(Point.fromLngLat(spot.longitude, spot.latitude))
        feature.addStringProperty(KEY_ID, spot.id)
        feature.addStringProperty(KEY_ICON, iconName(spot.type))
        feature.addStringProperty(KEY_CATEGORY, spot.type.category.name)
        feature.addNumberProperty(KEY_LAT, spot.latitude)
        return feature
    }

    /**
     * The selected pin is 1.3x bigger and on top. When the spot is off screen (opened from a link) or low where
     * the card covers it, the map moves so the pin sits above the card.
     */
    fun setSelected(id: String?, spot: PublicSpot?) {
        val changed = id != selectedID
        selectedID = id
        applySelection()
        if (!changed) return
        pendingFocus = spot
        focusPending()
    }

    /** Moves to the selected spot once the map is ready (a link can open the app before the map loads). */
    private fun focusPending() {
        val spot = pendingFocus ?: return
        val m = map ?: return
        if (source == null || mapView.height == 0) return
        pendingFocus = null
        val target = LatLng(spot.latitude, spot.longitude)
        // From far away the spot can hide in a cluster: then zoom in to its pin.
        val clustered = m.cameraPosition.zoom < CLUSTER_MAX_ZOOM + 1
        val onScreen = m.projection.visibleRegion.latLngBounds.contains(target)
        val screenY = if (onScreen) m.projection.toScreenLocation(target).y else null
        if (!clustered && !MapMath.needsMove(screenY, mapView.height.toFloat())) return
        val zoom = if (onScreen && !clustered) m.cameraPosition.zoom else maxOf(m.cameraPosition.zoom, CLUSTER_MAX_ZOOM + 2.0)
        // Pin at about a quarter of the map height, the card takes the lower half.
        val offsetDp = mapView.height / density * 0.25
        val center = LatLng(MapMath.centerLatitudeBelow(spot.latitude, zoom, offsetDp), spot.longitude)
        m.animateCamera(CameraUpdateFactory.newLatLngZoom(center, zoom), 600)
    }

    private fun applySelection() {
        val layer = pinLayer ?: return
        val isSelected = eq(get(KEY_ID), literal(selectedID ?: ""))
        layer.setProperties(
            iconSize(switchCase(isSelected, literal(SELECTED_SCALE), literal(1f))),
            // Higher key is drawn later (on top): the selected pin, else pins further south in front.
            symbolSortKey(switchCase(isSelected, literal(1000f), product(literal(-1f), get(KEY_LAT)))),
        )
    }

    // Taps

    private fun handleTap(m: MapLibreMap, point: LatLng): Boolean {
        val screen = m.projection.toScreenLocation(point)
        val r = TAP_RADIUS_DP * density
        val box = RectF(screen.x - r, screen.y - r, screen.x + r, screen.y + r)
        val pins = m.queryRenderedFeatures(box, PIN_LAYER)
        if (pins.isNotEmpty()) {
            // The pin closest to the finger (its tip is at the bottom, so compare with the icon middle).
            val pinHeight = PIN_WIDTH_DP * 168f / 144f * density
            val best = pins.minByOrNull { f ->
                val p = (f.geometry() as? Point) ?: return@minByOrNull Float.MAX_VALUE
                val s = m.projection.toScreenLocation(LatLng(p.latitude(), p.longitude()))
                val dx = s.x - screen.x
                val dy = s.y - pinHeight / 2 - screen.y
                dx * dx + dy * dy
            }
            best?.getStringProperty(KEY_ID)?.let { onSpotTap(it); return true }
        }
        val clusters = m.queryRenderedFeatures(box, CLUSTER_LAYER)
        val cluster = clusters.firstOrNull() ?: return false
        val src = source ?: return false
        val center = (cluster.geometry() as? Point) ?: return false
        val zoom = runCatching { src.getClusterExpansionZoom(cluster).toDouble() }
            .getOrDefault(m.cameraPosition.zoom + 2)
        m.animateCamera(CameraUpdateFactory.newLatLngZoom(LatLng(center.latitude(), center.longitude()), zoom + 0.5), 500)
        return true
    }

    // Camera

    private fun reportBounds() {
        val m = map ?: return
        val b = m.projection.visibleRegion.latLngBounds
        onBoundsChanged(MapBounds(b.latitudeSouth, b.latitudeNorth, b.longitudeWest, b.longitudeEast))
    }

    private fun savedCamera(): CameraPosition {
        val lat = prefs.getFloat("lat", Float.NaN)
        val lon = prefs.getFloat("lon", Float.NaN)
        val zoom = prefs.getFloat("zoom", Float.NaN)
        val ok = !lat.isNaN() && !lon.isNaN() && !zoom.isNaN()
        return CameraPosition.Builder()
            .target(if (ok) LatLng(lat.toDouble(), lon.toDouble()) else LatLng(START_LAT, START_LON))
            .zoom(if (ok) zoom.toDouble() else START_ZOOM)
            .build()
    }

    /** Last camera (only the map view, never the rider's location) for the next start. */
    fun saveCamera() {
        val m = map ?: return
        val c = m.cameraPosition
        val target = c.target ?: return
        prefs.edit()
            .putFloat("lat", target.latitude.toFloat())
            .putFloat("lon", target.longitude.toFloat())
            .putFloat("zoom", c.zoom.toFloat())
            .apply()
    }

    fun setTopInset(px: Int) {
        topInset = px
        applyCompassMargins()
    }

    private fun applyCompassMargins() {
        val m = map ?: return
        val margin = (12 * density).toInt()
        m.uiSettings.setCompassMargins(0, topInset + margin, margin, 0)
    }

    // My location

    private val locationManager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    private val locationListener = LocationListener { onRiderLocation(it, fresh = true) }
    private var listening = false
    private var centeredOnRider = false
    private var riderLocation: Location? = null

    /**
     * Blue dot and the camera on the rider. Only after the permission. The location stays in memory while the map is
     * on screen, it is never stored or sent. Plain Android providers (GPS and network), so it works without Google
     * Play services too.
     */
    @SuppressLint("MissingPermission")
    fun showMyLocation() {
        val m = map ?: return
        val style = m.style ?: return
        val manager = locationManager ?: return
        val component = m.locationComponent
        if (!component.isLocationComponentActivated) {
            component.activateLocationComponent(
                LocationComponentActivationOptions.Builder(context, style).useDefaultLocationEngine(false).build(),
            )
        }
        component.isLocationComponentEnabled = true
        component.renderMode = RenderMode.NORMAL
        component.cameraMode = CameraMode.NONE
        centeredOnRider = false
        val providers = runCatching { manager.getProviders(true) }.getOrDefault(emptyList())
            .filter { it != LocationManager.PASSIVE_PROVIDER }
        val known = riderLocation ?: providers
            .mapNotNull { runCatching { manager.getLastKnownLocation(it) }.getOrNull() }
            .filter { System.currentTimeMillis() - it.time < RECENT_MS }
            .maxByOrNull { it.time }
        known?.let { onRiderLocation(it, fresh = false) }
        if (!listening) {
            providers.forEach { provider ->
                runCatching { manager.requestLocationUpdates(provider, 2000L, 0f, locationListener, Looper.getMainLooper()) }
            }
            listening = providers.isNotEmpty()
        }
    }

    /** First fresh fix after the tap moves the camera; an older known one moves it right away and the fresh one corrects. */
    private fun onRiderLocation(location: Location, fresh: Boolean) {
        val m = map ?: return
        riderLocation = location
        if (m.locationComponent.isLocationComponentActivated) m.locationComponent.forceLocationUpdate(location)
        if (centeredOnRider) return
        if (fresh) centeredOnRider = true
        val zoom = maxOf(m.cameraPosition.zoom, 15.0)
        m.animateCamera(CameraUpdateFactory.newLatLngZoom(LatLng(location.latitude, location.longitude), zoom), 750)
    }

    /** Stops listening (the map left the screen). The dot stays where it was, a tap on My location starts again. */
    fun stopLocation() {
        if (!listening) return
        runCatching { locationManager?.removeUpdates(locationListener) }
        listening = false
        riderLocation = null
    }

    companion object {
        const val STYLE_URL = "https://tiles.openfreemap.org/styles/liberty"
        const val START_LAT = 50.0755
        const val START_LON = 14.4378
        const val START_ZOOM = 12.0
        const val PIN_WIDTH_DP = 34f
        const val SELECTED_SCALE = 1.3f
        /** Above this zoom no clusters, every spot is its pin. */
        const val CLUSTER_MAX_ZOOM = 13
        const val CLUSTER_RADIUS = 45
        const val BUBBLE_DP = 54f
        const val TAP_RADIUS_DP = 14f
        /** A last known location this old is still good for the first camera move. */
        const val RECENT_MS = 2 * 60 * 1000L

        private const val PREFS = "spotr.map"
        private const val SOURCE_ID = "spots"
        private const val CLUSTER_LAYER = "spot-clusters"
        private const val PIN_LAYER = "spot-pins"
        private const val KEY_ID = "id"
        private const val KEY_ICON = "icon"
        private const val KEY_CATEGORY = "cat"
        private const val KEY_LAT = "lat"

        private fun iconName(type: SpotType) = "pin-${type.raw}"
        private fun bubbleName(category: SpotCategory) = "cluster-${category.name}"
        private fun countKey(category: SpotCategory) = "n_${category.name}"
    }
}
