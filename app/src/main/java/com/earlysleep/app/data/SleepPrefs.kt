package com.earlysleep.app.data

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.sleepDataStore: DataStore<Preferences> by preferencesDataStore(name = "sleep_prefs")

class SleepPrefs(context: Context) {

    private val dataStore = context.applicationContext.sleepDataStore

    val remindersEnabled: Flow<Boolean> = dataStore.data.map { prefs ->
        prefs[KEY_REMINDER_ENABLED] ?: true
    }

    val guardEnabled: Flow<Boolean> = dataStore.data.map { prefs ->
        prefs[KEY_GUARD_ENABLED] ?: true
    }

    suspend fun setRemindersEnabled(enabled: Boolean) {
        dataStore.edit { prefs -> prefs[KEY_REMINDER_ENABLED] = enabled }
    }

    suspend fun setGuardEnabled(enabled: Boolean) {
        dataStore.edit { prefs -> prefs[KEY_GUARD_ENABLED] = enabled }
    }

    private companion object {
        val KEY_REMINDER_ENABLED = booleanPreferencesKey("reminder_enabled")
        val KEY_GUARD_ENABLED = booleanPreferencesKey("guard_enabled")
    }
}
