import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'ambient_background.dart';
import 'mood_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.vivek.auramusic.playback',
    androidNotificationChannelName: 'Aura Music',
    androidNotificationOngoing: true,
  );
  runApp(const AuraApp());
}

class AuraApp extends StatelessWidget {
  const AuraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aura Music',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9B8CFF),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF090A10),
        useMaterial3: true,
      ),
      home: const PlayerScreen(),
    );
  }
}

class MusicTrack {
  const MusicTrack({
    required this.path,
    required this.title,
    required this.artist,
    this.albumId,
  });

  factory MusicTrack.fromFile(PlatformFile file) {
    final name = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    final parts = name.split(' - ');
    final hasArtist = parts.length > 1;
    return MusicTrack(
      path: file.path!,
      title: hasArtist ? parts.skip(1).join(' - ').trim() : name.trim(),
      artist: hasArtist ? parts.first.trim() : 'Your local library',
    );
  }

  final String path;
  final String title;
  final String artist;
  final int? albumId;
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  static const _audioLibraryChannel = MethodChannel(
    'com.vivek.auramusic/audio_library',
  );

  final AudioPlayer _player = AudioPlayer();
  final List<MusicTrack> _tracks = [];
  final Set<String> _favorites = {};
  final Map<String, Set<String>> _playlists = {};
  final Map<int, Future<Uint8List?>> _artworkCache = {};
  late final StreamSubscription<int?> _indexSubscription;
  late final StreamSubscription<PlayerState> _playerStateSubscription;
  late final StreamSubscription<PlayerException> _errorSubscription;
  final ValueNotifier<Duration?> _sleepRemaining = ValueNotifier(null);
  Timer? _sleepTimer;
  DateTime? _sleepDeadline;

  int? _activeIndex;
  int _tabIndex = 0;
  bool _isPlaying = false;
  bool _isImporting = false;
  bool _isLoadingAudioLibrary = true;
  bool _autoMood = true;
  bool _shuffleEnabled = false;
  bool _showFavoritesOnly = false;
  String? _selectedPlaylist;
  String _searchQuery = '';
  MoodTheme _manualMood = MoodTheme.aurora;
  LoopMode _loopMode = LoopMode.off;
  double _volume = 0.8;

  MusicTrack? get _activeTrack {
    final index = _activeIndex;
    if (index == null || index < 0 || index >= _tracks.length) return null;
    return _tracks[index];
  }

  MoodTheme get _mood {
    if (!_autoMood) return _manualMood;
    final track = _activeTrack;
    return track == null
        ? _screenPalette
        : moodForTrack('${track.title} ${track.artist}');
  }

  MoodTheme get _screenPalette => switch (_tabIndex) {
    0 => MoodTheme.voyager,
    1 => MoodTheme.navigator,
    _ => MoodTheme.stargazer,
  };

  @override
  void initState() {
    super.initState();
    _indexSubscription = _player.currentIndexStream.listen((index) {
      if (!mounted) return;
      setState(() => _activeIndex = index);
    });
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() => _isPlaying = state.playing);
    });
    _errorSubscription = _player.errorStream.listen((error) {
      _showMessage('Playback error: ${error.message}');
    });
    unawaited(_player.setVolume(_volume));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initializeAudioLibrary());
    });
  }

  @override
  void dispose() {
    unawaited(_indexSubscription.cancel());
    unawaited(_playerStateSubscription.cancel());
    unawaited(_errorSubscription.cancel());
    _sleepTimer?.cancel();
    _sleepRemaining.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _initializeAudioLibrary() async {
    await _loadSavedFavorites();
    await _loadSavedPlaylists();
    if (!mounted) return;
    await _requestAudioLibraryAccess();
  }

  Future<void> _loadSavedPlaylists() async {
    try {
      final saved = await _audioLibraryChannel
          .invokeMapMethod<dynamic, dynamic>('getPlaylists');
      if (!mounted || saved == null) return;
      final restored = <String, Set<String>>{};
      for (final entry in saved.entries) {
        if (entry.key is String && entry.value is List) {
          restored[entry.key as String] = (entry.value as List)
              .whereType<String>()
              .toSet();
        }
      }
      setState(
        () => _playlists
          ..clear()
          ..addAll(restored),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(
          'Could not load playlists: ${error.message ?? error.code}',
        );
      }
    }
  }

  Future<void> _loadSavedFavorites() async {
    try {
      final savedUris =
          await _audioLibraryChannel.invokeListMethod<dynamic>(
            'getFavorites',
          ) ??
          const [];
      if (!mounted) return;
      setState(() => _favorites.addAll(savedUris.whereType<String>()));
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(
          'Could not load saved tracks: ${error.message ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted) _showMessage('Could not load saved tracks: $error');
    }
  }

  Future<void> _requestAudioLibraryAccess() async {
    try {
      final granted =
          await _audioLibraryChannel.invokeMethod<bool>('requestAudioAccess') ??
          false;
      if (!mounted) return;
      if (!granted) {
        setState(() => _isLoadingAudioLibrary = false);
        _showMessage('Allow audio access to show music stored on this device.');
        return;
      }

      final entries =
          await _audioLibraryChannel.invokeListMethod<dynamic>(
            'listAudioFiles',
          ) ??
          const [];
      final discoveredTracks = <MusicTrack>[];
      for (final entry in entries) {
        if (entry is! Map) continue;
        final item = Map<Object?, Object?>.from(entry);
        final uri = item['uri'];
        if (uri is! String || uri.isEmpty) continue;
        discoveredTracks.add(
          MusicTrack(
            path: uri,
            title: item['title'] as String? ?? 'Unknown track',
            artist: item['artist'] as String? ?? 'Unknown artist',
            albumId: int.tryParse(item['albumId'] as String? ?? ''),
          ),
        );
      }
      if (!mounted) return;

      final existingPaths = _tracks.map((track) => track.path).toSet();
      final newTracks = discoveredTracks
          .where((track) => existingPaths.add(track.path))
          .toList();
      setState(() {
        _tracks.addAll(newTracks);
        _activeIndex ??= _tracks.isEmpty ? null : 0;
        _isLoadingAudioLibrary = false;
      });
      if (_tracks.isNotEmpty && _player.audioSource == null) {
        await _loadPlaylist(autoPlay: false);
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingAudioLibrary = false);
      _showMessage(
        'Could not read the audio library: ${error.message ?? error.code}',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoadingAudioLibrary = false);
      _showMessage('Could not read the audio library: $error');
    }
  }

  Future<Uint8List?>? _artworkFor(int? albumId) {
    if (albumId == null || albumId <= 0) return null;
    final cached = _artworkCache.remove(albumId);
    if (cached != null) {
      _artworkCache[albumId] = cached;
      return cached;
    }

    final artwork = _loadAlbumArtwork(albumId);
    _artworkCache[albumId] = artwork;
    if (_artworkCache.length > 32) {
      _artworkCache.remove(_artworkCache.keys.first);
    }
    return artwork;
  }

  Future<Uint8List?> _loadAlbumArtwork(int albumId) async {
    try {
      return await _audioLibraryChannel.invokeMethod<Uint8List>(
        'loadAlbumArtwork',
        {'albumId': albumId},
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _importTracks() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      final result = await FilePicker.pickFiles(type: FileType.audio);
      if (result.isEmpty || !mounted) return;

      final existingPaths = _tracks.map((track) => track.path).toSet();
      final addedTracks = result
          .where(
            (file) => file.path != null && !existingPaths.contains(file.path),
          )
          .map(MusicTrack.fromFile)
          .toList();

      if (addedTracks.isEmpty) {
        _showMessage('Those tracks are already in your library.');
        return;
      }

      final startIndex = _tracks.length;
      setState(() {
        _tracks.addAll(addedTracks);
        _activeIndex ??= 0;
      });
      await _loadPlaylist(initialIndex: startIndex);
      if (!mounted) return;
      _setPage(0);
      _showMessage(
        '${addedTracks.length} ${addedTracks.length == 1 ? 'track' : 'tracks'} added to your library.',
      );
    } on PlatformException catch (error) {
      _showMessage(
        'Could not open your music picker: ${error.message ?? error.code}',
      );
    } catch (error) {
      _showMessage('Could not add these tracks: $error');
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _loadPlaylist({
    int initialIndex = 0,
    bool autoPlay = true,
  }) async {
    final sources = _tracks.map((track) {
      return AudioSource.uri(
        track.path.startsWith('content://')
            ? Uri.parse(track.path)
            : Uri.file(track.path),
        tag: MediaItem(
          id: track.path,
          title: track.title,
          artist: track.artist,
          album: 'Aura Music',
        ),
      );
    }).toList();
    await _player.setAudioSources(sources, initialIndex: initialIndex);
    await _player.setShuffleModeEnabled(_shuffleEnabled);
    await _player.setLoopMode(_loopMode);
    if (autoPlay) unawaited(_player.play());
  }

  Future<void> _playTrack(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    try {
      if (_player.audioSource == null) {
        await _loadPlaylist(initialIndex: index);
      } else {
        await _player.seek(Duration.zero, index: index);
        unawaited(_player.play());
      }
    } catch (error) {
      _showMessage('Could not play this track: $error');
    }
  }

  Future<void> _togglePlayback() async {
    if (_tracks.isEmpty) {
      await _importTracks();
      return;
    }
    if (_player.playing) {
      await _player.pause();
      return;
    }
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero, index: _activeIndex ?? 0);
    }
    unawaited(_player.play());
  }

  Future<void> _skipNext() async {
    if (_tracks.isEmpty) return;
    final index = _activeIndex ?? 0;
    if (index < _tracks.length - 1 || _loopMode == LoopMode.all) {
      await _player.seekToNext();
    } else {
      await _player.seek(Duration.zero, index: 0);
    }
  }

  Future<void> _skipPrevious() async {
    if (_tracks.isEmpty) return;
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
    } else if ((_activeIndex ?? 0) > 0 || _loopMode == LoopMode.all) {
      await _player.seekToPrevious();
    } else {
      await _player.seek(Duration.zero);
    }
  }

  Future<void> _playNextInQueue(int index) async {
    if (index < 0 || index >= _tracks.length || _tracks.length < 2) return;
    final currentIndex = _activeIndex ?? 0;
    if (index == currentIndex) {
      _showMessage('That track is already playing.');
      return;
    }

    final position = _player.position;
    final wasPlaying = _isPlaying;
    final track = _tracks.removeAt(index);
    final preservedIndex = currentIndex - (index < currentIndex ? 1 : 0);
    final nextIndex = preservedIndex + 1;
    _tracks.insert(nextIndex, track);
    if (_shuffleEnabled) {
      setState(() => _shuffleEnabled = false);
    } else {
      setState(() {});
    }
    try {
      await _loadPlaylist(initialIndex: preservedIndex, autoPlay: false);
      await _player.seek(position, index: preservedIndex);
      if (wasPlaying) unawaited(_player.play());
      _showMessage('Added “${track.title}” to play next.');
    } catch (error) {
      _showMessage('Could not update the queue: $error');
    }
  }

  Future<void> _toggleShuffle() async {
    final nextValue = !_shuffleEnabled;
    setState(() => _shuffleEnabled = nextValue);
    if (_tracks.isNotEmpty) await _player.setShuffleModeEnabled(nextValue);
  }

  Future<void> _cycleRepeat() async {
    final nextMode = switch (_loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    setState(() => _loopMode = nextMode);
    if (_tracks.isNotEmpty) await _player.setLoopMode(nextMode);
  }

  Future<void> _changeVolume(double value) async {
    setState(() => _volume = value);
    await _player.setVolume(value);
  }

  void _selectMood(MoodTheme mood) {
    setState(() {
      _autoMood = false;
      _manualMood = mood;
    });
  }

  void _setPage(int index) {
    if (_tabIndex == index) {
      if (index == 1 && _showFavoritesOnly) {
        setState(() => _showFavoritesOnly = false);
      }
      return;
    }
    setState(() {
      _tabIndex = index;
      _showFavoritesOnly = false;
      _selectedPlaylist = null;
      _searchQuery = '';
    });
  }

  void _toggleFavorite(MusicTrack track) {
    setState(() {
      if (!_favorites.add(track.path)) _favorites.remove(track.path);
    });
    unawaited(_persistFavorites());
  }

  Future<void> _persistFavorites() async {
    final uris = _favorites.toList();
    try {
      final saved = await _audioLibraryChannel.invokeMethod<bool>(
        'saveFavorites',
        {'uris': uris},
      );
      if (saved != true) {
        throw StateError('The saved-track list was not stored.');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(
          'Could not save your tracks: ${error.message ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save your tracks: $error');
    }
  }

  Future<void> _showCreatePlaylist() async {
    if (_tracks.isEmpty) {
      _showMessage('Add music before creating a playlist.');
      return;
    }
    final nameController = TextEditingController();
    final selectedPaths = <String>{};
    final created = await showModalBottomSheet<MapEntry<String, Set<String>>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF15161E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              22,
              20,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create a playlist',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Playlist name',
                      filled: true,
                      fillColor: Color(0xFF20212B),
                      border: OutlineInputBorder(borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Choose songs  ·  ${selectedPaths.length} selected',
                    style: const TextStyle(
                      color: Color(0xFF9B9DA8),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _tracks.length,
                      itemBuilder: (context, index) {
                        final track = _tracks[index];
                        return CheckboxListTile(
                          value: selectedPaths.contains(track.path),
                          onChanged: (checked) => setSheetState(() {
                            if (checked == true) {
                              selectedPaths.add(track.path);
                            } else {
                              selectedPaths.remove(track.path);
                            }
                          }),
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        final name = nameController.text.trim();
                        if (name.isEmpty || selectedPaths.isEmpty) return;
                        Navigator.pop(
                          sheetContext,
                          MapEntry(name, selectedPaths.toSet()),
                        );
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Create playlist'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameController.dispose();
    if (created == null || !mounted) return;
    final normalized = created.key.trim();
    if (normalized.isEmpty) return;
    if (_playlists.keys.any(
      (name) => name.toLowerCase() == normalized.toLowerCase(),
    )) {
      _showMessage('A playlist with that name already exists.');
      return;
    }
    setState(() {
      _playlists[normalized] = created.value;
      _selectedPlaylist = normalized;
      _showFavoritesOnly = false;
    });
    await _persistPlaylists();
    _showMessage('“$normalized” is ready with ${created.value.length} songs.');
  }

  Future<void> _removePlaylist(String name) async {
    setState(() {
      _playlists.remove(name);
      if (_selectedPlaylist == name) _selectedPlaylist = null;
    });
    await _persistPlaylists();
  }

  Future<void> _persistPlaylists() async {
    try {
      final saved = await _audioLibraryChannel.invokeMethod<bool>(
        'savePlaylists',
        {
          'playlists': _playlists.map(
            (name, paths) => MapEntry(name, paths.toList()),
          ),
        },
      );
      if (saved != true) throw StateError('Playlists were not stored.');
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(
          'Could not save playlists: ${error.message ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save playlists: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF242630),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final mood = _mood;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFF0B0B11),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF090A10),
        extendBody: true,
        body: Stack(
          children: [
            Positioned.fill(
              child: AmbientBackground(
                mood: _screenPalette,
                screenIndex: _tabIndex,
              ),
            ),
            SafeArea(
              bottom: false,
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 560),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final easedAnimation = CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    );
                    return ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.985,
                        end: 1,
                      ).animate(easedAnimation),
                      child: FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: Offset(_tabIndex == 0 ? -0.035 : 0.035, 0),
                            end: Offset.zero,
                          ).animate(easedAnimation),
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(_tabIndex),
                    child: switch (_tabIndex) {
                      0 => _buildDiscover(mood),
                      1 => _buildLibrary(mood),
                      _ => _buildLibrary(mood, savedOnly: true),
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _buildBottomBar(mood),
      ),
    );
  }

  Widget _buildDiscover(MoodTheme mood) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 112),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _buildHeader(mood),
              const SizedBox(height: 32),
              Text(
                'YOUR SPACE. YOUR SOUND.',
                style: TextStyle(
                  color: mood.primary.withValues(alpha: 0.9),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.4,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Find your\nfrequency.',
                style: const TextStyle(
                  fontSize: 37,
                  fontWeight: FontWeight.w700,
                  height: 1.02,
                  letterSpacing: -1.6,
                ),
              ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.08),
              const SizedBox(height: 25),
              _buildMoodSection(mood),
              const SizedBox(height: 24),
              _buildHeroCard(mood),
              const SizedBox(height: 20),
              _buildTransport(mood),
              const SizedBox(height: 28),
              _buildSectionHeader(
                title: 'Your rotation',
                subtitle: _tracks.isEmpty
                    ? 'A space for the songs you love'
                    : '${_tracks.length} ${_tracks.length == 1 ? 'track' : 'tracks'} in your library',
                action: _tracks.isEmpty ? null : 'VIEW ALL',
                onAction: () => _setPage(1),
                mood: mood,
              ),
              const SizedBox(height: 14),
              if (_tracks.isEmpty)
                _buildEmptyLibrary(
                  mood,
                  message: _isLoadingAudioLibrary
                      ? 'Checking for audio files on this device...'
                      : 'Bring the songs you love into your own little universe.',
                )
              else
                ..._tracks.take(3).toList().asMap().entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _buildTrackRow(
                      track: entry.value,
                      index: entry.key,
                      mood: mood,
                    ),
                  );
                }),
              if (_tracks.length > 3) ...[
                const SizedBox(height: 4),
                _buildSectionHeader(
                  title: 'Made for this moment',
                  subtitle: 'A new color for every kind of day',
                  action: 'EXPLORE MOODS',
                  onAction: () => _showMoodDetails(mood),
                  mood: mood,
                ),
              ],
              const SizedBox(height: 18),
              _buildNowPlayingHint(mood),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildLibrary(MoodTheme mood, {bool savedOnly = false}) {
    final showFavoritesOnly = savedOnly || _showFavoritesOnly;
    final searchQuery = _searchQuery.toLowerCase();
    final filteredTracks = _tracks.where((track) {
      final matchesSearch = '${track.title} ${track.artist}'
          .toLowerCase()
          .contains(searchQuery);
      return matchesSearch &&
          (!showFavoritesOnly || _favorites.contains(track.path)) &&
          (_selectedPlaylist == null ||
              _playlists[_selectedPlaylist]?.contains(track.path) == true);
    }).toList();
    final trackIndexes = <String, int>{
      for (var index = 0; index < _tracks.length; index++)
        _tracks[index].path: index,
    };
    final emptyMessage = _tracks.isEmpty
        ? _isLoadingAudioLibrary
              ? 'Checking for audio files on this device...'
              : 'Choose music from your phone to start your collection.'
        : showFavoritesOnly
        ? 'Save a track with the heart to find it here.'
        : 'No tracks match that search. Try another title.';
    final header = <Widget>[
      _buildHeader(mood),
      const SizedBox(height: 34),
      Text(
        savedOnly ? 'YOUR SAVED MUSIC' : 'THE COLLECTION',
        style: TextStyle(
          color: mood.primary.withValues(alpha: 0.9),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.4,
        ),
      ),
      const SizedBox(height: 9),
      Text(
        savedOnly ? 'Saved for you.' : 'Your library.',
        style: const TextStyle(
          fontSize: 37,
          fontWeight: FontWeight.w700,
          height: 1.05,
          letterSpacing: -1.5,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        savedOnly
            ? '${filteredTracks.length} saved songs in your orbit.'
            : '${_tracks.length} songs, all in your orbit.',
        style: const TextStyle(color: Color(0xFF9698A5), fontSize: 14),
      ),
      const SizedBox(height: 24),
      _buildSearchBar(mood),
      const SizedBox(height: 13),
      if (!savedOnly)
        Row(
          children: [
            _FilterChip(
              label: 'All tracks',
              selected: !_showFavoritesOnly && _selectedPlaylist == null,
              accent: mood.primary,
              onTap: () => setState(() {
                _showFavoritesOnly = false;
                _selectedPlaylist = null;
              }),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'Favorites',
              selected: _showFavoritesOnly,
              accent: mood.primary,
              icon: Icons.favorite_rounded,
              onTap: () => setState(() => _showFavoritesOnly = true),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Create playlist',
              onPressed: _showCreatePlaylist,
              icon: Icon(Icons.playlist_add_rounded, color: mood.secondary),
            ),
            IconButton(
              tooltip: 'Add music',
              onPressed: _isImporting ? null : _importTracks,
              icon: Icon(Icons.add_circle_outline, color: mood.primary),
            ),
          ],
        )
      else
        Row(
          children: [
            Icon(Icons.favorite_rounded, color: mood.primary, size: 17),
            const SizedBox(width: 8),
            Text(
              '${filteredTracks.length} SAVED TRACKS',
              style: TextStyle(
                color: mood.primary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => _setPage(1),
              child: const Text('LIBRARY'),
            ),
          ],
        ),
      if (!savedOnly && _playlists.isNotEmpty) ...[
        const SizedBox(height: 8),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: _playlists.keys
                .map(
                  (name) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      label: Text(name),
                      selected: _selectedPlaylist == name,
                      onSelected: (selected) => setState(() {
                        _selectedPlaylist = selected ? name : null;
                        _showFavoritesOnly = false;
                      }),
                      onDeleted: () => _removePlaylist(name),
                      deleteIconColor: const Color(0xFF8E90A0),
                      selectedColor: mood.primary.withValues(alpha: 0.24),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      labelStyle: TextStyle(
                        color: _selectedPlaylist == name
                            ? mood.secondary
                            : const Color(0xFFB8B9C3),
                        fontSize: 11,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
      const SizedBox(height: 11),
      if (filteredTracks.isEmpty)
        _buildEmptyLibrary(mood, message: emptyMessage),
      const SizedBox(height: 16),
    ];

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 112),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index < header.length) return header[index];
                final trackIndex = index - header.length;
                if (trackIndex < filteredTracks.length) {
                  final track = filteredTracks[trackIndex];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _buildTrackRow(
                      track: track,
                      index: trackIndexes[track.path]!,
                      mood: mood,
                      expanded: true,
                    ),
                  );
                }
                return _buildNowPlayingHint(mood);
              },
              childCount: header.length + filteredTracks.length + 1,
              addAutomaticKeepAlives: false,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(MoodTheme mood) {
    return Row(
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: LinearGradient(
              colors: [mood.primary, mood.secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(
            Icons.graphic_eq_rounded,
            color: Colors.white,
            size: 23,
          ),
        ),
        const SizedBox(width: 11),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AURA',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 3.3,
              ),
            ),
            Text(
              'MUSIC IN MOTION',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.48),
                fontSize: 8,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const Spacer(),
        _IconButton(
          icon: _isImporting ? Icons.hourglass_top_rounded : Icons.add_rounded,
          label: 'Import music',
          accent: mood.primary,
          onTap: _isImporting ? null : _importTracks,
        ),
        const SizedBox(width: 8),
        _IconButton(
          icon: Icons.tune_rounded,
          label: 'Mood settings',
          accent: mood.primary,
          onTap: () => _showMoodDetails(mood),
        ),
      ],
    );
  }

  Widget _buildMoodSection(MoodTheme mood) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'COLOR YOUR MOMENT',
              style: TextStyle(
                color: Color(0xFFACADB7),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
            const Spacer(),
            Icon(Icons.auto_awesome_rounded, size: 13, color: mood.primary),
            const SizedBox(width: 5),
            Text(
              _autoMood ? 'AUTO' : 'YOUR MOOD',
              style: TextStyle(
                color: mood.primary,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            children: [
              _MoodChip(
                label: 'Auto',
                icon: Icons.auto_awesome_rounded,
                selected: _autoMood,
                mood: MoodTheme.aurora,
                onTap: () => setState(() => _autoMood = true),
              ),
              const SizedBox(width: 8),
              for (final option in MoodTheme.presets) ...[
                _MoodChip(
                  label: option.label,
                  icon: option.icon,
                  selected: !_autoMood && _manualMood == option,
                  mood: option,
                  onTap: () => _selectMood(option),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard(MoodTheme mood) {
    final track = _activeTrack;
    return _GlassBlur(
      borderRadius: BorderRadius.circular(30),
      sigma: 14,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOutCubic,
        height: 281,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            colors: [
              mood.primary.withValues(alpha: 0.47),
              const Color(0xFF171721),
              const Color(0xFF101118),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0, 0.46, 1],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          boxShadow: [
            BoxShadow(
              color: mood.primary.withValues(alpha: 0.12),
              blurRadius: 35,
              offset: const Offset(0, 15),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -39,
              top: -34,
              child: _ArtworkOrbit(
                mood: mood,
                isPlaying: _isPlaying,
                artwork: _artworkFor(track?.albumId),
              ),
            ),
            Positioned(
              left: -44,
              bottom: -88,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 950),
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: mood.secondary.withValues(alpha: 0.08),
                  boxShadow: [
                    BoxShadow(
                      color: mood.secondary.withValues(alpha: 0.2),
                      blurRadius: 90,
                      spreadRadius: 22,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _isPlaying ? mood.secondary : mood.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: mood.secondary.withValues(alpha: 0.75),
                              blurRadius: 9,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isPlaying
                            ? 'NOW RESONATING'
                            : 'YOUR SOUND, YOUR WORLD',
                        style: const TextStyle(
                          color: Color(0xFFD8D8E1),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.7,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 222,
                    child: Text(
                      track?.title ?? 'Let the room\nfind your rhythm.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 27,
                        height: 1.08,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    track?.artist ?? 'A little music changes everything.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFBCBCC8),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _WaveBars(color: mood.secondary, active: _isPlaying),
                      const SizedBox(width: 9),
                      Text(
                        mood.label.toUpperCase(),
                        style: TextStyle(
                          color: mood.secondary,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const Spacer(),
                      if (track == null)
                        _SmallActionPill(
                          label: 'ADD MUSIC',
                          icon: Icons.add_rounded,
                          mood: mood,
                          onTap: _isImporting ? null : _importTracks,
                        )
                      else
                        _SmallActionPill(
                          label: 'PLAY NOW',
                          icon: _isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          mood: mood,
                          onTap: _togglePlayback,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 650.ms).slideY(begin: 0.04);
  }

  Widget _buildTransport(MoodTheme mood) {
    return _GlassBlur(
      borderRadius: BorderRadius.circular(24),
      sigma: 12,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF15161E).withValues(alpha: 0.66),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Column(
          children: [
            StreamBuilder<Duration?>(
              stream: _player.durationStream,
              builder: (context, durationSnapshot) {
                final duration = durationSnapshot.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: _player.positionStream,
                  initialData: Duration.zero,
                  builder: (context, positionSnapshot) {
                    final position = positionSnapshot.data ?? Duration.zero;
                    final max = math
                        .max(duration.inMilliseconds.toDouble(), 1)
                        .toDouble();
                    final value = position.inMilliseconds
                        .toDouble()
                        .clamp(0, max)
                        .toDouble();
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                            activeTrackColor: mood.primary,
                            inactiveTrackColor: Colors.white.withValues(
                              alpha: 0.13,
                            ),
                            thumbColor: Colors.white,
                          ),
                          child: Slider(
                            min: 0,
                            max: max,
                            value: value,
                            onChanged: _activeTrack == null
                                ? null
                                : (milliseconds) {
                                    unawaited(
                                      _player.seek(
                                        Duration(
                                          milliseconds: milliseconds.round(),
                                        ),
                                      ),
                                    );
                                  },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Row(
                            children: [
                              Text(
                                _formatDuration(position),
                                style: const TextStyle(
                                  color: Color(0xFF9A9BA7),
                                  fontSize: 10,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatDuration(duration),
                                style: const TextStyle(
                                  color: Color(0xFF9A9BA7),
                                  fontSize: 10,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 2),
            ValueListenableBuilder<Duration?>(
              valueListenable: _sleepRemaining,
              builder: (context, remaining, child) => Row(
                children: [
                  Icon(Icons.bedtime_outlined, size: 15, color: mood.secondary),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      remaining == null
                          ? 'Sleep timer'
                          : 'Pauses in ${_formatDuration(remaining)}',
                      style: const TextStyle(
                        color: Color(0xFFB5B6C1),
                        fontSize: 11,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _showSleepTimer,
                    child: Text(remaining == null ? 'SET' : 'CHANGE'),
                  ),
                  if (remaining != null)
                    IconButton(
                      tooltip: 'Cancel sleep timer',
                      visualDensity: VisualDensity.compact,
                      onPressed: _cancelSleepTimer,
                      icon: const Icon(Icons.close_rounded, size: 17),
                    ),
                ],
              ),
            ),
            Row(
              children: [
                _ControlIcon(
                  icon: Icons.shuffle_rounded,
                  active: _shuffleEnabled,
                  accent: mood.secondary,
                  onTap: _toggleShuffle,
                ),
                const Spacer(),
                _ControlIcon(
                  icon: Icons.skip_previous_rounded,
                  size: 29,
                  onTap: _tracks.isEmpty ? null : _skipPrevious,
                ),
                const SizedBox(width: 17),
                _MainPlayButton(
                  mood: mood,
                  playing: _isPlaying,
                  busy: _isImporting,
                  onTap: _togglePlayback,
                ),
                const SizedBox(width: 17),
                _ControlIcon(
                  icon: Icons.skip_next_rounded,
                  size: 29,
                  onTap: _tracks.isEmpty ? null : _skipNext,
                ),
                const Spacer(),
                _ControlIcon(
                  icon: _loopMode == LoopMode.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  active: _loopMode != LoopMode.off,
                  accent: mood.secondary,
                  onTap: _cycleRepeat,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.volume_down_rounded,
                  size: 17,
                  color: const Color(0xFF9A9BA7),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 2,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 4,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 10,
                      ),
                      activeTrackColor: mood.secondary.withValues(alpha: 0.85),
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      min: 0,
                      max: 1,
                      value: _volume,
                      onChanged: _changeVolume,
                    ),
                  ),
                ),
                Icon(Icons.volume_up_rounded, size: 17, color: mood.secondary),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required MoodTheme mood,
    String? action,
    VoidCallback? onAction,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF989AA6), fontSize: 11),
              ),
            ],
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.only(left: 8, right: 0),
              foregroundColor: mood.secondary,
              textStyle: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            child: Text(action),
          ),
      ],
    );
  }

  Widget _buildEmptyLibrary(MoodTheme mood, {String? message}) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          Container(
            width: 47,
            height: 47,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: mood.primary.withValues(alpha: 0.13),
            ),
            child: Icon(
              Icons.library_music_outlined,
              color: mood.secondary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              message ??
                  'Bring the songs you love into your own little universe.',
              style: const TextStyle(
                color: Color(0xFFB4B5BF),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Icon(Icons.arrow_forward_rounded, color: mood.secondary, size: 19),
        ],
      ),
    );
  }

  Widget _buildTrackRow({
    required MusicTrack track,
    required int index,
    required MoodTheme mood,
    bool expanded = false,
  }) {
    final isCurrent = index == _activeIndex;
    final isFavorite = _favorites.contains(track.path);
    return Material(
      color: isCurrent
          ? mood.primary.withValues(alpha: 0.12)
          : const Color(0xFF14151C).withValues(alpha: 0.82),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _playTrack(index),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isCurrent
                  ? mood.primary.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.045),
            ),
          ),
          child: Row(
            children: [
              _TrackArtwork(
                mood: mood,
                index: index,
                selected: isCurrent,
                artwork: _artworkFor(track.albumId),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isCurrent
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isCurrent
                            ? Colors.white
                            : const Color(0xFFE6E6EB),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF989AA6),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              if (expanded) ...[
                IconButton(
                  tooltip: 'Play next',
                  onPressed: () => _playNextInQueue(index),
                  icon: const Icon(
                    Icons.queue_music_rounded,
                    color: Color(0xFF858692),
                    size: 19,
                  ),
                ),
                IconButton(
                  tooltip: isFavorite ? 'Remove favorite' : 'Add to favorites',
                  onPressed: () => _toggleFavorite(track),
                  icon: Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite
                        ? mood.secondary
                        : const Color(0xFF858692),
                    size: 19,
                  ),
                ),
              ] else
                Icon(
                  isCurrent && _isPlaying
                      ? Icons.graphic_eq_rounded
                      : Icons.play_arrow_rounded,
                  color: mood.secondary.withValues(alpha: 0.9),
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(MoodTheme mood) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF171820),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: TextField(
        onChanged: (value) => setState(() => _searchQuery = value),
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search your music',
          hintStyle: const TextStyle(color: Color(0xFF777985), fontSize: 12),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: mood.secondary,
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
    );
  }

  Widget _buildNowPlayingHint(MoodTheme mood) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            mood.primary.withValues(alpha: 0.12),
            mood.secondary.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.headphones_rounded, color: mood.secondary, size: 18),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Your music, even when your screen is away.',
              style: TextStyle(color: Color(0xFFB8B8C3), fontSize: 10),
            ),
          ),
          Icon(Icons.lock_outline_rounded, color: mood.primary, size: 16),
        ],
      ),
    );
  }

  Widget _buildBottomBar(MoodTheme mood) {
    return SafeArea(
      top: false,
      child: _GlassBlur(
        borderRadius: BorderRadius.circular(24),
        sigma: 16,
        child: Container(
          margin: const EdgeInsets.fromLTRB(22, 5, 22, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF171820).withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.34),
                blurRadius: 25,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _NavItem(
                  icon: Icons.sensors_rounded,
                  label: 'Listen',
                  selected: _tabIndex == 0,
                  accent: mood.secondary,
                  onTap: () => _setPage(0),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.album_rounded,
                  label: 'Library',
                  selected: _tabIndex == 1,
                  accent: mood.secondary,
                  onTap: () => _setPage(1),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.favorite_border_rounded,
                  label: 'Saved',
                  selected: _tabIndex == 2,
                  accent: mood.secondary,
                  onTap: () => _setPage(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoodDetails(MoodTheme mood) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF15161E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Set the atmosphere.',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 7),
              const Text(
                'Auto mode follows the track name. Or choose a color story of your own.',
                style: TextStyle(
                  color: Color(0xFF9B9DA8),
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 21),
              Wrap(
                spacing: 9,
                runSpacing: 10,
                children: [
                  _MoodChip(
                    label: 'Auto',
                    icon: Icons.auto_awesome_rounded,
                    selected: _autoMood,
                    mood: MoodTheme.aurora,
                    onTap: () {
                      setState(() => _autoMood = true);
                      Navigator.pop(context);
                    },
                  ),
                  for (final option in MoodTheme.presets)
                    _MoodChip(
                      label: option.label,
                      icon: option.icon,
                      selected: !_autoMood && mood == option,
                      mood: option,
                      onTap: () {
                        _selectMood(option);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSleepTimer() async {
    final minutes = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF15161E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sleep timer',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pause playback automatically after:',
                style: TextStyle(color: Color(0xFF9B9DA8)),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [15, 30, 45, 60, 90]
                    .map(
                      (value) => ActionChip(
                        label: Text('$value min'),
                        onPressed: () => Navigator.pop(sheetContext, value),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
    if (minutes == null || !mounted) return;
    _sleepTimer?.cancel();
    final deadline = DateTime.now().add(Duration(minutes: minutes));
    _sleepDeadline = deadline;
    _sleepRemaining.value = deadline.difference(DateTime.now());
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_sleepDeadline != deadline) {
        timer.cancel();
        return;
      }
      final remaining = deadline.difference(DateTime.now());
      if (remaining > Duration.zero) {
        _sleepRemaining.value = remaining;
        return;
      }
      timer.cancel();
      _sleepDeadline = null;
      _sleepRemaining.value = null;
      unawaited(
        _player.pause().then<void>(
          (_) => _showMessage('Sleep timer paused your music.'),
          onError: (Object error, StackTrace stackTrace) =>
              _showMessage('Sleep timer could not pause playback: $error'),
        ),
      );
    });
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepDeadline = null;
    _sleepRemaining.value = null;
  }
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (duration.inHours > 0) {
    return '${duration.inHours}:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}

class _ArtworkOrbit extends StatefulWidget {
  const _ArtworkOrbit({
    required this.mood,
    required this.isPlaying,
    required this.artwork,
  });

  final MoodTheme mood;
  final bool isPlaying;
  final Future<Uint8List?>? artwork;

  @override
  State<_ArtworkOrbit> createState() => _ArtworkOrbitState();
}

class _ArtworkOrbitState extends State<_ArtworkOrbit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    );
    if (widget.isPlaying) _rotationController.repeat();
  }

  @override
  void didUpdateWidget(covariant _ArtworkOrbit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying == widget.isPlaying) return;
    if (widget.isPlaying) {
      _rotationController.repeat();
    } else {
      _rotationController.stop();
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mood = widget.mood;
    return RotationTransition(
      turns: _rotationController,
      child: SizedBox(
        width: 260,
        height: 260,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 1000),
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: mood.secondary.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            ),
            Container(
              width: 186,
              height: 186,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: mood.primary.withValues(alpha: 0.26),
                  width: 1,
                ),
              ),
            ),
            Container(
              width: 146,
              height: 146,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    mood.secondary.withValues(alpha: 0.36),
                    mood.primary.withValues(alpha: 0.18),
                    mood.primary.withValues(alpha: 0.015),
                  ],
                  stops: const [0, 0.55, 1],
                ),
                boxShadow: [
                  BoxShadow(
                    color: mood.primary.withValues(alpha: 0.28),
                    blurRadius: 42,
                    spreadRadius: 6,
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: FutureBuilder<Uint8List?>(
                future: widget.artwork,
                builder: (context, snapshot) {
                  final bytes = snapshot.data;
                  if (bytes != null) {
                    return Image.memory(
                      bytes,
                      width: 146,
                      height: 146,
                      cacheWidth: 292,
                      cacheHeight: 292,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        widget.isPlaying ? Icons.graphic_eq_rounded : mood.icon,
                        color: Colors.white.withValues(alpha: 0.78),
                        size: 52,
                      ),
                    );
                  }
                  return Icon(
                    widget.isPlaying ? Icons.graphic_eq_rounded : mood.icon,
                    color: Colors.white.withValues(alpha: 0.78),
                    size: 52,
                  );
                },
              ),
            ),
            Positioned(
              top: 31,
              right: 54,
              child: _OrbitDot(color: mood.secondary, size: 11),
            ),
            Positioned(
              bottom: 50,
              left: 36,
              child: _OrbitDot(color: mood.primary, size: 8),
            ),
            Positioned(
              top: 111,
              left: 16,
              child: _OrbitDot(color: Colors.white, size: 5),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitDot extends StatelessWidget {
  const _OrbitDot({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 12),
        ],
      ),
    );
  }
}

class _WaveBars extends StatefulWidget {
  const _WaveBars({required this.color, required this.active});

  final Color color;
  final bool active;

  @override
  State<_WaveBars> createState() => _WaveBarsState();
}

class _WaveBarsState extends State<_WaveBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _WaveBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SizedBox(
          width: 24,
          height: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(4, (index) {
              final wave = math.sin(_controller.value * math.pi + index * 1.2);
              final height = widget.active ? 4.0 + (wave.abs() * 11.0) : 3.0;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 3,
                height: height,
                decoration: BoxDecoration(
                  color: widget.color.withValues(
                    alpha: widget.active ? 0.95 : 0.55,
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({
    required this.mood,
    required this.index,
    required this.selected,
    required this.artwork,
  });

  final MoodTheme mood;
  final int index;
  final bool selected;
  final Future<Uint8List?>? artwork;

  @override
  Widget build(BuildContext context) {
    final colors = [
      [mood.primary, mood.secondary],
      [mood.secondary, const Color(0xFF3D354F)],
      [const Color(0xFF342C46), mood.primary],
    ][index % 3];
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: LinearGradient(
          colors: colors.map((color) => color.withValues(alpha: 0.75)).toList(),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: FutureBuilder<Uint8List?>(
        future: artwork,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes != null) {
            return Image.memory(
              bytes,
              cacheWidth: 88,
              cacheHeight: 88,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _fallbackIcon(),
            );
          }
          return _fallbackIcon();
        },
      ),
    );
  }

  Widget _fallbackIcon() => Icon(
    selected ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
    color: Colors.white.withValues(alpha: 0.92),
    size: 20,
  );
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.055),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: label,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: accent, size: 20),
          ),
        ),
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.mood,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final MoodTheme mood;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        color: selected
            ? mood.primary.withValues(alpha: 0.21)
            : Colors.white.withValues(alpha: 0.04),
        border: Border.all(
          color: selected
              ? mood.primary.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: selected ? mood.secondary : const Color(0xFF9B9DA8),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFACADB7),
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallActionPill extends StatelessWidget {
  const _SmallActionPill({
    required this.label,
    required this.icon,
    required this.mood,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final MoodTheme mood;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: mood.primary.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlIcon extends StatelessWidget {
  const _ControlIcon({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.accent = Colors.white,
    this.size = 20,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool active;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      splashRadius: 22,
      tooltip: active ? 'On' : null,
      icon: Icon(
        icon,
        size: size,
        color: active ? accent : const Color(0xFFB9BAC3),
      ),
    );
  }
}

class _MainPlayButton extends StatelessWidget {
  const _MainPlayButton({
    required this.mood,
    required this.playing,
    required this.busy,
    required this.onTap,
  });

  final MoodTheme mood;
  final bool playing;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: playing ? 1.055 : 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [mood.primary, mood.secondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: mood.primary.withValues(alpha: 0.32),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: IconButton(
          tooltip: playing ? 'Pause' : 'Play',
          onPressed: onTap,
          icon: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => RotationTransition(
                    turns: Tween<double>(begin: 0.9, end: 1).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    key: ValueKey(playing),
                    color: Colors.white,
                    size: 29,
                  ),
                ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.17)
          : Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.07),
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: selected ? accent : const Color(0xFF9B9DA8),
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF9B9DA8),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? accent.withValues(alpha: 0.11) : Colors.transparent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: Icon(
                icon,
                color: selected ? accent : const Color(0xFF777985),
                size: 19,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF858692),
                fontSize: 9,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassBlur extends StatelessWidget {
  const _GlassBlur({
    required this.child,
    required this.borderRadius,
    this.sigma = 12,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double sigma;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      ),
    );
  }
}
