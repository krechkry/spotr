package cz.krechler.spotr.model

import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import cz.krechler.spotr.R

/**
 * Color group of a type, like iOS `SpotCategory` (`Spotr/Model/SpotType.swift`). Only a color on the map
 * (dots, cluster pie); the UI never talks about categories.
 */
enum class SpotCategory(val color: Long) {
    RAIL(0xFFE8413A),
    BOX(0xFF2F7DE1),
    DROP(0xFFF5C518),
    TRANS(0xFF9B4DDB),
    OTHER(0xFF4ADE80),
    SKATEPARK(0xFF5E6B7A),
    PUMPTRACK(0xFFA0622D);

    /** Symbol color on the full category color: dark on yellow and light green, white elsewhere. */
    val glyphColor: Long
        get() = when (this) {
            DROP -> 0xFF2A2100
            OTHER -> 0xFF0B3D1E
            else -> 0xFFFFFFFF
        }
}

/** Main category (filter, type picker), like iOS `SpotGroup`. */
enum class SpotGroup(@StringRes val nameRes: Int, @StringRes val singularRes: Int) {
    SKATEPARK(R.string.group_skateparks, R.string.type_skatepark),
    PUMPTRACK(R.string.group_pumptracks, R.string.group_pumptrack),
    STREET(R.string.group_street, R.string.group_street_spot);

    val types: List<SpotType> get() = SpotType.entries.filter { it.group == this }

    val iconType: SpotType
        get() = when (this) {
            SKATEPARK -> SpotType.SKATEPARK
            PUMPTRACK -> SpotType.PUMPTRACK_ASPHALT
            STREET -> SpotType.RAIL_DOWN
        }

    companion object {
        /** Extra types go only with types from the same group. */
        fun extraChoices(main: SpotType?): List<SpotType> =
            main?.let { m -> m.group.types.filter { it != m } } ?: STREET.types
    }
}

/**
 * A spot type with its own icon. [raw] is the same id as iOS and in CloudKit (`PublicSpot.type`) and the
 * icon file name in `design/icons/<raw>.svg` (here `res/drawable-nodpi/pin_<raw with _>.png`).
 */
enum class SpotType(
    val raw: String,
    @StringRes val nameRes: Int,
    @StringRes val shortNameRes: Int,
    val category: SpotCategory,
    val color: Long,
) {
    RAIL_FLAT("rail-flat", R.string.type_rail_flat, R.string.type_rail_flat, SpotCategory.RAIL, 0xFFE8413A),
    RAIL_DOWN("rail-down", R.string.type_rail_down, R.string.type_short_rail_down, SpotCategory.RAIL, 0xFFB3261E),
    BOX_FLAT("box-flat", R.string.type_box_flat, R.string.type_box_flat, SpotCategory.BOX, 0xFF2F7DE1),
    BOX_DOWN("box-down", R.string.type_box_down, R.string.type_short_box_down, SpotCategory.BOX, 0xFF1A4FA8),
    MANUAL_PAD("manual-pad", R.string.type_manual_pad, R.string.type_short_manual_pad, SpotCategory.BOX, 0xFF5B9DF0),
    STAIRS("stairs", R.string.type_stairs, R.string.type_stairs, SpotCategory.DROP, 0xFFF5C518),
    GAP("gap", R.string.type_gap, R.string.type_gap, SpotCategory.DROP, 0xFFE0A100),
    DROP("drop", R.string.type_drop, R.string.type_drop, SpotCategory.DROP, 0xFFFFD84A),
    QUARTER("quarter", R.string.type_quarter, R.string.type_quarter, SpotCategory.TRANS, 0xFF9B4DDB),
    BANK("bank", R.string.type_bank, R.string.type_bank, SpotCategory.TRANS, 0xFFA562E3),
    WALLRIDE("wallride", R.string.type_wallride, R.string.type_wallride, SpotCategory.TRANS, 0xFF6E2FB0),
    CURVED_WALLRIDE("curved-wallride", R.string.type_curved_wallride, R.string.type_short_curved_wallride, SpotCategory.TRANS, 0xFFC45BD9),
    OTHER("other", R.string.type_other, R.string.type_other, SpotCategory.OTHER, 0xFF4ADE80),
    SKATEPARK("skatepark", R.string.type_skatepark, R.string.type_skatepark, SpotCategory.SKATEPARK, 0xFF5E6B7A),
    PUMPTRACK_ASPHALT("pumptrack-asphalt", R.string.type_pumptrack_asphalt, R.string.type_short_pumptrack_asphalt, SpotCategory.PUMPTRACK, 0xFF8A5226),
    PUMPTRACK_DIRT("pumptrack-dirt", R.string.type_pumptrack_dirt, R.string.type_short_pumptrack_dirt, SpotCategory.PUMPTRACK, 0xFFB0703A),
    BIKEPARK("bikepark", R.string.type_bikepark, R.string.type_bikepark, SpotCategory.PUMPTRACK, 0xFF7A4A1F);

    val group: SpotGroup
        get() = when (this) {
            SKATEPARK -> SpotGroup.SKATEPARK
            PUMPTRACK_ASPHALT, PUMPTRACK_DIRT, BIKEPARK -> SpotGroup.PUMPTRACK
            else -> SpotGroup.STREET
        }

    /** Skatepark, pumptrack or bikepark: no bust level and no street knowledge. */
    val isPark: Boolean get() = group != SpotGroup.STREET

    /** Pin icon (72 x 84 like the iOS asset, tip at the bottom middle). */
    @get:DrawableRes
    val pinRes: Int
        get() = when (this) {
            RAIL_FLAT -> R.drawable.pin_rail_flat
            RAIL_DOWN -> R.drawable.pin_rail_down
            BOX_FLAT -> R.drawable.pin_box_flat
            BOX_DOWN -> R.drawable.pin_box_down
            MANUAL_PAD -> R.drawable.pin_manual_pad
            STAIRS -> R.drawable.pin_stairs
            GAP -> R.drawable.pin_gap
            DROP -> R.drawable.pin_drop
            QUARTER -> R.drawable.pin_quarter
            BANK -> R.drawable.pin_bank
            WALLRIDE -> R.drawable.pin_wallride
            CURVED_WALLRIDE -> R.drawable.pin_curved_wallride
            OTHER -> R.drawable.pin_other
            SKATEPARK -> R.drawable.pin_skatepark
            PUMPTRACK_ASPHALT -> R.drawable.pin_pumptrack_asphalt
            PUMPTRACK_DIRT -> R.drawable.pin_pumptrack_dirt
            BIKEPARK -> R.drawable.pin_bikepark
        }

    companion object {
        /** Unknown or empty type from someone else's record is a Random jib (like iOS). */
        fun fromRaw(raw: String?): SpotType = entries.firstOrNull { it.raw == raw } ?: OTHER
    }
}

/** How fast you get kicked out (iOS `BustLevel`), stored as text, empty = unknown. */
enum class BustLevel(val raw: String, @StringRes val nameRes: Int, val color: Long) {
    UNKNOWN("", R.string.bust_unknown, 0xFF8E8E93),
    CHILL("chill", R.string.bust_chill, 0xFF2EA44F),
    SOMETIMES("sometimes", R.string.bust_sometimes, 0xFFE08A00),
    INSTANT("instant", R.string.bust_instant, 0xFFE8413A);

    companion object {
        fun fromRaw(raw: String?): BustLevel = entries.firstOrNull { it.raw == raw } ?: UNKNOWN
    }
}
