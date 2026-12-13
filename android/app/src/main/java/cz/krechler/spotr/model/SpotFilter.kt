package cz.krechler.spotr.model

/**
 * Which spots the map shows (iOS `SpotFilter`, only the type part: no sources, crews or private spots).
 * Empty [types] = all types.
 * TODO(Android 04 filter): groups toggle, CheckState, tests.
 */
data class SpotFilter(val types: Set<SpotType> = emptySet()) {
    val isActive: Boolean get() = types.isNotEmpty()

    fun matches(spot: PublicSpot): Boolean =
        types.isEmpty() || spot.type in types || spot.extraTypes.any { it in types }
}
