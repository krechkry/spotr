package cz.krechler.spotr.model

/**
 * Which spots the map shows (iOS `SpotFilter`, only the type part: no sources, lists, crews or private spots).
 * Empty [types] = all types. A spot passes when its main type or one of its extra types is selected, so
 * "Stairs" also shows a rail that has stairs as an extra type.
 */
data class SpotFilter(val types: Set<SpotType> = emptySet()) {
    val isActive: Boolean get() = types.isNotEmpty()

    fun matches(spot: PublicSpot): Boolean = matches(spot.type, spot.extraTypes)

    /** Same as [matches] for a spot, without the record (tests). */
    fun matches(type: SpotType, extraTypes: List<SpotType> = emptyList()): Boolean =
        types.isEmpty() || type in types || extraTypes.any { it in types }

    /** Tap on a type: adds it, or removes it. */
    fun toggle(type: SpotType): SpotFilter =
        SpotFilter(if (type in types) types - type else types + type)

    /**
     * Tap on a main group (Skateparks, Pumptracks, Street spots): when the whole group is selected it is
     * removed, otherwise all its types get selected.
     */
    fun toggle(group: SpotGroup): SpotFilter {
        val all = group.types.toSet()
        return SpotFilter(if (types.containsAll(all)) types - all else types + all)
    }

    /** Check of a main group: whole group blue, part of it a blue dash, nothing selected anywhere matte grey. */
    fun state(of: SpotGroup): CheckState {
        val picked = of.types.count { it in types }
        return when {
            picked == of.types.size -> CheckState.SELECTED
            picked > 0 -> CheckState.PARTIAL
            types.isEmpty() -> CheckState.ALL_BY_DEFAULT
            else -> CheckState.OFF
        }
    }

    /** Check of a single type. */
    fun state(of: SpotType): CheckState = CheckState.of(isSelected = of in types, noneSelected = types.isEmpty())

    /**
     * How many choices are on (number on the filter button, like iOS `activeCount`): every type counts
     * on its own, a whole selected group with more than one type (all Street spots) counts as one.
     */
    val activeCount: Int
        get() = SpotGroup.entries.sumOf { group ->
            val picked = group.types.count { it in types }
            if (picked == group.types.size && picked > 1) 1 else picked
        }

    /** Text for SharedPreferences: raw type ids (same as iOS and CloudKit), sorted, separated by commas. */
    fun encode(): String = types.map { it.raw }.sorted().joinToString(",")

    companion object {
        /** Saved filter back. Unknown ids (a type that no longer exists) are skipped, nothing saved = all. */
        fun decode(text: String?): SpotFilter {
            if (text.isNullOrBlank()) return SpotFilter()
            val types = text.split(",")
                .map { it.trim() }
                .mapNotNull { raw -> SpotType.entries.firstOrNull { it.raw == raw } }
                .toSet()
            return SpotFilter(types)
        }
    }
}

/**
 * Check next to a type or group (iOS `CheckState`). Only the look: nothing selected = everything shown, so
 * all checks are on but matte grey. When something is selected it has a blue check and the rest an empty circle.
 */
enum class CheckState {
    /** Selected by the rider: blue check. */
    SELECTED,

    /** Nothing selected, so everything is shown: matte grey check. */
    ALL_BY_DEFAULT,

    /** Something else is selected and this is not: empty circle. */
    OFF,

    /** Main group with only some of its types selected: blue dash. */
    PARTIAL;

    companion object {
        fun of(isSelected: Boolean, noneSelected: Boolean): CheckState =
            if (isSelected) SELECTED else if (noneSelected) ALL_BY_DEFAULT else OFF
    }
}
