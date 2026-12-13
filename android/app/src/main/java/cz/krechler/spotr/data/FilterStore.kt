package cz.krechler.spotr.data

import android.content.Context
import cz.krechler.spotr.model.SpotFilter

/**
 * Remembers the map filter between launches (iOS `SpotFilter.load` / `save` in UserDefaults).
 * The text format is [SpotFilter.encode]. An empty filter removes the key.
 */
class FilterStore(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun load(): SpotFilter = SpotFilter.decode(prefs.getString(KEY, null))

    fun save(filter: SpotFilter) {
        val edit = prefs.edit()
        if (filter.isActive) edit.putString(KEY, filter.encode()) else edit.remove(KEY)
        edit.apply()
    }

    private companion object {
        const val PREFS = "spotr_filter"
        const val KEY = "mapFilter"
    }
}
