package com.vivek.auramusic.aura_music

import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import org.json.JSONArray
import org.json.JSONObject
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val audioLibraryChannel = "com.vivek.auramusic/audio_library"
    private val audioPermissionRequestCode = 4107
    private var pendingAudioPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            audioLibraryChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestAudioAccess" -> requestAudioAccess(result)
                "getFavorites" -> {
                    val favorites = getSharedPreferences(
                        "aura_music",
                        MODE_PRIVATE,
                    ).getStringSet("favorite_audio_uris", emptySet()).orEmpty()
                    result.success(favorites.toList())
                }
                "saveFavorites" -> {
                    val uris = call.argument<List<String>>("uris")
                    if (uris == null) {
                        result.error(
                            "invalid_favorites",
                            "A list of saved audio URIs is required.",
                            null,
                        )
                    } else {
                        getSharedPreferences("aura_music", MODE_PRIVATE)
                            .edit()
                            .putStringSet("favorite_audio_uris", uris.toSet())
                            .apply()
                        result.success(true)
                    }
                }
                "getPlaylists" -> {
                    val stored = getSharedPreferences("aura_music", MODE_PRIVATE)
                        .getString("music_playlists", "{}")
                    try {
                        val json = JSONObject(stored ?: "{}")
                        val playlists = mutableMapOf<String, List<String>>()
                        val names = json.keys()
                        while (names.hasNext()) {
                            val name = names.next()
                            val songs = json.optJSONArray(name) ?: JSONArray()
                            playlists[name] = (0 until songs.length())
                                .mapNotNull { index -> songs.optString(index).takeIf(String::isNotBlank) }
                        }
                        result.success(playlists)
                    } catch (error: Exception) {
                        result.error("invalid_playlists", error.message, null)
                    }
                }
                "savePlaylists" -> {
                    val playlists = call.argument<Map<String, List<String>>>("playlists")
                    if (playlists == null) {
                        result.error(
                            "invalid_playlists",
                            "A playlist map is required.",
                            null,
                        )
                    } else {
                        val json = JSONObject()
                        playlists.forEach { (name, songs) ->
                            if (name.isNotBlank()) json.put(name, JSONArray(songs))
                        }
                        getSharedPreferences("aura_music", MODE_PRIVATE)
                            .edit()
                            .putString("music_playlists", json.toString())
                            .apply()
                        result.success(true)
                    }
                }
                "loadAlbumArtwork" -> {
                    val albumId = call.argument<Number>("albumId")?.toLong()
                    if (albumId == null || albumId <= 0) {
                        result.error("invalid_album", "A valid album ID is required.", null)
                    } else {
                        try {
                            val artworkUri = Uri.parse(
                                "content://media/external/audio/albumart/$albumId",
                            )
                            val bytes = contentResolver.openInputStream(artworkUri)
                                ?.use { stream -> stream.readBytes() }
                            result.success(bytes)
                        } catch (_: Exception) {
                            result.success(null)
                        }
                    }
                }
                "listAudioFiles" -> {
                    if (!hasAudioAccess()) {
                        result.error(
                            "audio_permission_denied",
                            "Audio library permission has not been granted.",
                            null,
                        )
                    } else {
                        try {
                            result.success(queryAudioFiles())
                        } catch (error: SecurityException) {
                            result.error(
                                "audio_library_unavailable",
                                error.message,
                                null,
                            )
                        } catch (error: IllegalStateException) {
                            result.error(
                                "audio_library_unavailable",
                                error.message,
                                null,
                            )
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun audioPermission(): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
    }

    private fun hasAudioAccess(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(audioPermission()) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestAudioAccess(result: MethodChannel.Result) {
        if (hasAudioAccess()) {
            result.success(true)
            return
        }
        if (pendingAudioPermissionResult != null) {
            result.error(
                "permission_request_in_progress",
                "An audio permission request is already in progress.",
                null,
            )
            return
        }
        pendingAudioPermissionResult = result
        requestPermissions(arrayOf(audioPermission()), audioPermissionRequestCode)
    }

    @Suppress("DEPRECATION")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != audioPermissionRequestCode) return

        val result = pendingAudioPermissionResult
        pendingAudioPermissionResult = null
        result?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    private fun queryAudioFiles(): List<Map<String, String>> {
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.ALBUM_ID,
        )
        val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        val audioFiles = mutableListOf<Map<String, String>>()

        val cursor = contentResolver.query(collection, projection, null, null, sortOrder)
            ?: throw IllegalStateException("The device audio library is unavailable.")
        cursor.use {
            val idColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val nameColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
            val albumColumn = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idColumn)
                val displayName = cursor.getString(nameColumn).orEmpty()
                val albumId = cursor.getLong(albumColumn).toString()
                val title = cursor.getString(titleColumn)
                    .takeUnless { it.isNullOrBlank() }
                    ?: displayName.substringBeforeLast('.', displayName)
                val artist = cursor.getString(artistColumn)
                    .takeUnless { it.isNullOrBlank() || it == "<unknown>" }
                    ?: "Unknown artist"
                audioFiles.add(
                    mapOf(
                        "uri" to ContentUris.withAppendedId(collection, id).toString(),
                        "title" to title,
                        "artist" to artist,
                        "albumId" to albumId,
                    ),
                )
            }
        }
        return audioFiles
    }
}
