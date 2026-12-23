import 'package:flutter/material.dart';
import 'package:flutter_pdf_export/flutter_pdf_export.dart';
import 'package:printing/printing.dart';
import 'package:youtube_player/youtube_player.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'data/song_database.dart';
import 'models/song.dart';

// Persist favourite song numbers locally so bookmarks work offline.
const String _bookmarkedSongNumbersKey = 'bookmarked_song_numbers';

void main() { WidgetsFlutterBinding.ensureInitialized(); runApp(const SongbookApp()); }

class SongbookApp extends StatefulWidget {
  const SongbookApp({super.key});
  @override State<SongbookApp> createState() => _SongbookAppState();
}
class _SongbookAppState extends State<SongbookApp> {
  ThemeMode _mode = ThemeMode.light;
  void _toggleTheme() => setState(() => _mode = _mode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light);
  @override Widget build(BuildContext context) {
    const seed = Color(0xFF315C4B);
    return MaterialApp(
      title: 'Song of Zion', debugShowCheckedModeBanner: false, themeMode: _mode,
      theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: seed), scaffoldBackgroundColor: const Color(0xFFF7F8F5)),
      darkTheme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark)),
      home: SongIndexPage(isDark: _mode == ThemeMode.dark, onToggleTheme: _toggleTheme),
    );
  }
}

class SongIndexPage extends StatefulWidget {
  const SongIndexPage({super.key, required this.isDark, required this.onToggleTheme});
  final bool isDark;
  final VoidCallback onToggleTheme;
  @override State<SongIndexPage> createState() => _SongIndexPageState();
}
class _SongIndexPageState extends State<SongIndexPage> {
  final _search = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechAvailable = false;
  bool _listening = false;
  String _sortBy = 'song_number';
  bool _descending = false;
  List<Song> _allSongs = <Song>[];
  List<Song> _visibleSongs = <Song>[];
  Set<int> _bookmarkedSongNumbers = <int>{};
  bool _showBookmarksOnly = false;
  bool _isLoadingSongs = true;
  String? _loadError;
  @override void initState() { super.initState(); _search.addListener(_handleSearchChanged); _loadSongs(); _loadBookmarks(); _initSpeech(); }

  Future<void> _loadBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_bookmarkedSongNumbersKey) ?? <String>[];
    if (!mounted) return;
    setState(() {
      _bookmarkedSongNumbers = saved.map(int.tryParse).whereType<int>().toSet();
      _applyFilter();
    });
  }

  Future<void> _toggleBookmark(int songNumber) async {
    final updated = Set<int>.of(_bookmarkedSongNumbers);
    if (!updated.add(songNumber)) updated.remove(songNumber);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarkedSongNumbersKey, updated.map((n) => n.toString()).toList());
    if (!mounted) return;
    setState(() {
      _bookmarkedSongNumbers = updated;
      _applyFilter();
    });
  }

  void _handleSearchChanged() {
    if (!mounted) return;
    setState(() { _applyFilter(); });
  }
  Future<void> _initSpeech() async { _speechAvailable = await _speech.initialize(); if (mounted) setState(() {}); }
  Future<void> _toggleVoiceSearch() async {
    if (!_speechAvailable) await _initSpeech();
    if (!_speechAvailable) return;
    if (_listening) { await _speech.stop(); setState(() => _listening = false); return; }
    setState(() => _listening = true);
    await _speech.listen(onResult: (result) { _search.text = result.recognizedWords; _refresh(); if (result.finalResult && mounted) setState(() => _listening = false); }, localeId: 'hi_IN');
  }
  Future<void> _loadSongs() async {
    try {
      final songs = await SongDatabase.instance.searchSongs(sortBy: _sortBy, descending: _descending);
      if (!mounted) return;
      setState(() {
        _allSongs = songs;
        _isLoadingSongs = false;
        _loadError = null;
        _applyFilter();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _isLoadingSongs = false; _loadError = error.toString(); });
    }
  }

  void _applyFilter() {
    final term = _search.text.trim().toLowerCase();
    if (term.isEmpty) {
      _visibleSongs = _showBookmarksOnly
          ? _allSongs.where((song) => _bookmarkedSongNumbers.contains(song.songNumber)).toList(growable: false)
          : List<Song>.of(_allSongs);
      return;
    }
    _visibleSongs = _allSongs.where((song) =>
      (!_showBookmarksOnly || _bookmarkedSongNumbers.contains(song.songNumber)) &&
      (song.songNumber.toString().contains(term) ||
      song.title.toLowerCase().contains(term) ||
      song.lyrics.toLowerCase().contains(term) ||
      song.searchTerms.toLowerCase().contains(term))
    ).toList(growable: false);
  }

  void _refresh([String? query]) {
    if (query != null && query != _search.text) {
      _search.value = TextEditingValue(text: query, selection: TextSelection.collapsed(offset: query.length));
    }
    setState(_applyFilter);
  }

  void _changeSort(String sortBy) {
    setState(() => _sortBy = sortBy);
    _loadSongs();
  }
  @override void dispose() { _speech.stop(); _search.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('गीत संग्रह', style: TextStyle(fontWeight: FontWeight.w700)),
          Text('Song of Zion', style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          IconButton(tooltip: widget.isDark ? 'Light mode' : 'Dark mode', onPressed: widget.onToggleTheme, icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode)),
          IconButton(tooltip: 'About Song of Zion', onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AboutPage())), icon: const Icon(Icons.info_outline)),
          IconButton(tooltip: 'Sort order', onPressed: () { setState(() => _descending = !_descending); _loadSongs(); }, icon: const Icon(Icons.swap_vert)),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
        child: Column(children: [
          TextField(
            controller: _search, textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'गीत नंबर, नाम, lyrics या विषय खोजें',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: _listening ? 'Stop voice search' : 'Voice search', onPressed: _toggleVoiceSearch, icon: Icon(_listening ? Icons.mic : Icons.mic_none)),
                IconButton(tooltip: 'Clear search', onPressed: () { _search.clear(); _refresh(); }, icon: const Icon(Icons.close)),
              ]),
              
              filled: true, fillColor: colors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Padding(
                  padding: EdgeInsets.only(right: 7),
                  child: Text('Find Song', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('By Number', style: TextStyle(fontSize: 12)),
                  selected: _sortBy == 'song_number',
                  onSelected: (_) => _changeSort('song_number'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('By Title', style: TextStyle(fontSize: 12)),
                  selected: _sortBy == 'title',
                  onSelected: (_) => _changeSort('title'),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.bookmarks_outlined, size: 16),
                  label: const Text('Bookmarks', style: TextStyle(fontSize: 12)),
                  selected: _showBookmarksOnly,
                  onSelected: (value) => setState(() { _showBookmarksOnly = value; _applyFilter(); }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: _isLoadingSongs
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
                  ? Center(child: Text('गीत लोड नहीं हो सके: $_loadError'))
                  : _visibleSongs.isEmpty
                      ? const _EmptyLibrary()
                      : ListView.separated(
                          itemCount: _visibleSongs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 7),
                          itemBuilder: (context, index) {
                            final song = _visibleSongs[index];
                            return Card(
                              margin: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                minLeadingWidth: 0,
                                title: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 48,
                                      child: Text('${song.songNumber}.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: colors.onSurfaceVariant)),
                                    ),
                                    Expanded(
                                      child: Text(
                                        song.title,
                                        softWrap: true,
                                        style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 13.5, height: 1.25),
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: IconButton(
                                  tooltip: _bookmarkedSongNumbers.contains(song.songNumber) ? 'Remove bookmark' : 'Bookmark song',
                                  onPressed: () => _toggleBookmark(song.songNumber),
                                  icon: Icon(
                                    _bookmarkedSongNumbers.contains(song.songNumber) ? Icons.bookmark : Icons.bookmark_border,
                                    color: _bookmarkedSongNumbers.contains(song.songNumber) ? colors.primary : colors.onSurfaceVariant,
                                  ),
                                ),
                                onTap: () async {
                                  final start = _allSongs.indexWhere((item) => item.songNumber == song.songNumber);
                                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SongReaderPage(song: song, songs: _allSongs, currentIndex: start < 0 ? 0 : start)));
                                  _loadBookmarks();
                                },
                              ),
                            );
                          },
                        )),

        ]),
      ),
    );
  }
}

String? _youtubeVideoId(String? rawUrl) {
  if (rawUrl == null || rawUrl.trim().isEmpty) return null;
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null) return null;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (host == 'youtu.be') {
    return uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
  }
  if (host != 'youtube.com' && host != 'm.youtube.com' && host != 'music.youtube.com') return null;
  final queryId = uri.queryParameters['v'];
  if (queryId != null && queryId.isNotEmpty) return queryId;
  final segments = uri.pathSegments;
  for (var i = 0; i < segments.length - 1; i++) {
    if (segments[i] == 'embed' || segments[i] == 'shorts' || segments[i] == 'live') return segments[i + 1];
  }
  return null;
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary();
  @override Widget build(BuildContext context) => const Center(child: Padding(
    padding: EdgeInsets.all(28),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.library_music_outlined, size: 52), SizedBox(height: 12),
      Text('कोई गीत नहीं मिला', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      SizedBox(height: 6), Text('दूसरा गीत नंबर, नाम, lyrics या विषय खोजें।', textAlign: TextAlign.center),
    ]),
  ));
}

class SongReaderPage extends StatefulWidget {
  const SongReaderPage({super.key, required this.song, required this.songs, required this.currentIndex});
  final Song song;
  final List<Song> songs;
  final int currentIndex;
  @override State<SongReaderPage> createState() => _SongReaderPageState();
}
class _SongReaderPageState extends State<SongReaderPage> {
  late int _currentIndex;
  bool _isBookmarked = false;
  double _fontSize = 14;
  double _scaleStartFontSize = 14;
  bool _keepAwake = false;
  YoutubePlayerController? _youtubeController;
  bool _showVideo = false;
  bool _youtubeLoadFailed = false;
  @override void initState() { super.initState(); _currentIndex = widget.currentIndex; _loadFontSize(); _loadBookmark(); }
  Future<void> _loadBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_bookmarkedSongNumbersKey) ?? <String>[];
    if (!mounted) return;
    setState(() => _isBookmarked = saved.contains(_currentSong.songNumber.toString()));
  }
  Future<void> _toggleBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = (prefs.getStringList(_bookmarkedSongNumbersKey) ?? <String>[]).toSet();
    final number = _currentSong.songNumber.toString();
    if (!saved.add(number)) saved.remove(number);
    await prefs.setStringList(_bookmarkedSongNumbersKey, saved.toList());
    if (mounted) setState(() => _isBookmarked = saved.contains(number));
  }
  static const String _fontSizePreferenceKey = 'song_font_size';
  Future<void> _loadFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_fontSizePreferenceKey);
    if (!mounted || saved == null) return;
    setState(() => _fontSize = saved.clamp(12.0, 32.0));
  }
  Future<void> _saveFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizePreferenceKey, _fontSize);
  }
  void _changeFontSize(double delta) {
    setState(() => _fontSize = (_fontSize + delta).clamp(12.0, 32.0));
    _saveFontSize();
  }
  void _goToSong(int index) {
    if (index < 0 || index >= widget.songs.length || index == _currentIndex) return;
    final oldController = _youtubeController;
    _youtubeController = null;
    if (oldController != null) unawaited(oldController.close());
    setState(() { _currentIndex = index; _isBookmarked = false; _showVideo = false; _youtubeLoadFailed = false; });
    _loadBookmark();
  }

  void _moveSong(int delta) => _goToSong(_currentIndex + delta);
  Song get _currentSong => widget.songs[_currentIndex];
  void _scaleStart(ScaleStartDetails details) { _scaleStartFontSize = _fontSize; }
  void _scaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount >= 2) setState(() => _fontSize = (_scaleStartFontSize * details.scale).clamp(12.0, 32.0));
  }
  void _scaleEnd(ScaleEndDetails details) { _saveFontSize(); }
  Future<void> _toggleKeepAwake() async {
    setState(() => _keepAwake = !_keepAwake);
    if (_keepAwake) { await WakelockPlus.enable(); } else { await WakelockPlus.disable(); }
  }
  Future<void> _exportCurrentSongPdf() async {
    final song = _currentSong;
    try {
      final markdown = '# ${song.songNumber}. ${song.title}\n\n${song.lyrics.trim()}';
      final file = await markdown.toPdfFile(
        title: 'Song ${song.songNumber} - ${song.title}',
        style: PdfStyle.minimal.copyWith(
          bodyFontSize: 13,
          bodyLineHeight: 1.45,
          horizontalMargin: 42,
          verticalMargin: 42,
          showPageNumbers: false,
          showHeaderBar: false,
          showHeaderTitle: false,
        ),
      );
      await Printing.sharePdf(
        bytes: await file.readAsBytes(),
        filename: 'song-${song.songNumber}.pdf',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF export failed: $error')),
      );
    }
  }
  Future<void> _openSongOnYouTube() async {
    final rawUrl = _currentSong.youtubeUrl;
    if (rawUrl == null || rawUrl.trim().isEmpty) return;
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || !uri.host.contains('youtube')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid YouTube link for this song.')),
        );
      }
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open YouTube. Please check the link.')),
      );
    }
  }
  void _toggleSongVideo() {
    final videoId = _youtubeVideoId(_currentSong.youtubeUrl);
    if (videoId == null) return;
    if (_showVideo) {
      _youtubeController?.close();
      setState(() {
        _youtubeController = null;
        _showVideo = false;
        _youtubeLoadFailed = false;
      });
      return;
    }
    final controller = YoutubePlayerController.fromVideoId(
      videoId: videoId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        mute: false,
      ),
      onLoadError: (error) {
        if (mounted) setState(() => _youtubeLoadFailed = true);
      },
    );
    setState(() {
      _youtubeController = controller;
      _showVideo = true;
      _youtubeLoadFailed = false;
    });
  }

  Widget _youtubeUnavailableCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.ondemand_video_outlined, size: 34),
            const SizedBox(height: 8),
            const Text(
              'This video is not available for playback inside the app.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _openSongOnYouTube,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Watch on YouTube'),
            ),
          ],
        ),
      ),
    );
  }
  @override void dispose() {
    if (_keepAwake) WakelockPlus.disable();
    final controller = _youtubeController;
    if (controller != null) unawaited(controller.close());
    super.dispose();
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('गीत नंबर ${_currentSong.songNumber}'), actions: [
      IconButton(tooltip: 'Export song as PDF', onPressed: _exportCurrentSongPdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
      IconButton(tooltip: _isBookmarked ? 'Remove bookmark' : 'Bookmark song', onPressed: _toggleBookmark, icon: Icon(_isBookmarked ? Icons.bookmark : Icons.bookmark_border)),
      IconButton(tooltip: 'Decrease font size', onPressed: () => _changeFontSize(-1), icon: const Icon(Icons.text_decrease)),
      IconButton(tooltip: 'Increase font size', onPressed: () => _changeFontSize(1), icon: const Icon(Icons.text_increase)),
      IconButton(tooltip: _keepAwake ? 'Allow screen to sleep' : 'Keep screen awake', onPressed: _toggleKeepAwake, icon: Icon(_keepAwake ? Icons.screen_lock_portrait : Icons.screen_lock_landscape)),
    ]),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_currentSong.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: _fontSize + 5, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        if (_youtubeVideoId(_currentSong.youtubeUrl) != null) ...[
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: _toggleSongVideo,
              icon: Icon(_showVideo ? Icons.stop_circle_outlined : Icons.play_circle_outline),
              label: Text(_showVideo ? 'Hide song video' : 'Play song video'),
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: _openSongOnYouTube,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open in YouTube'),
            ),
          ),
          if (_showVideo && _youtubeController != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _youtubeLoadFailed
                  ? _youtubeUnavailableCard()
                  : StreamBuilder<YoutubePlayerValue>(
                      stream: _youtubeController!.stream,
                      initialData: _youtubeController!.value,
                      builder: (context, snapshot) {
                        final value = snapshot.data ?? _youtubeController!.value;
                        if (value.error != YoutubeError.none) {
                          return _youtubeUnavailableCard();
                        }
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: YoutubePlayer(
                            controller: _youtubeController!,
                            aspectRatio: 16 / 9,
                          ),
                        );
                      },
                    ),
            ),
        ],
        Expanded(child: GestureDetector(
          onScaleStart: _scaleStart,
          onScaleUpdate: _scaleUpdate,
          onScaleEnd: _scaleEnd,
          child: SingleChildScrollView(child: _SongLyrics(song: _currentSong, fontSize: _fontSize)),
        )),
      ]),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                'गीत ${_currentSong.songNumber}  •  ${_currentIndex + 1} / ${widget.songs.length}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _currentIndex > 0 ? () => _goToSong(0) : null,
                    icon: const Icon(Icons.first_page, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('First', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _currentIndex > 0 ? () => _moveSong(-1) : null,
                    icon: const Icon(Icons.chevron_left, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Previous', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _currentIndex < widget.songs.length - 1
                        ? () => _moveSong(1)
                        : null,
                    icon: const Icon(Icons.chevron_right, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Next', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _currentIndex < widget.songs.length - 1
                        ? () => _goToSong(widget.songs.length - 1)
                        : null,
                    icon: const Icon(Icons.last_page, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Last', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _SongLyrics extends StatelessWidget {
  const _SongLyrics({required this.song, required this.fontSize});
  final Song song;
  final double fontSize;
  @override Widget build(BuildContext context) {
    final blocks = song.lyrics.trim().split(RegExp(r'\n\s*\n')).where((b) => b.trim().isNotEmpty).toList();
    final is258 = song.songNumber == 258;
    final style = TextStyle(fontSize: fontSize, height: 1.22);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var index = 0; index < blocks.length; index++) ...[
        if (index > 0) const SizedBox(height: 13),
        if (is258 && index < 2)
          SelectableText(blocks[index].trim(), textAlign: TextAlign.center, style: style.copyWith(fontSize: fontSize - 1.5, fontWeight: FontWeight.w600))
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 34,
                  child: Text(
                    '${is258 ? index - 1 : index + 1}.',
                    textAlign: TextAlign.left,
                    style: style,
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    blocks[index].trim(),
                    textAlign: TextAlign.left,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
      ],
      const SizedBox(height: 20),
    ]);
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('About Song of Zion')),
    body: ListView(padding: const EdgeInsets.all(20), children: const [
      Text('About Song of Zion', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
      SizedBox(height: 8), Text('Sing together, anytime, anywhere.', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      SizedBox(height: 10),
      Text('Song of Zion makes it simple to find, sing, and share Christian hymns and worship songs right from your phone. Whether you are leading Sunday worship, practicing at home, or singing in a small fellowship group, your favorite lyrics are always in your pocket.'),
      SizedBox(height: 20), Text('Why We Built It', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)), SizedBox(height: 6),
      Text('Paper hymnals get worn out, left behind, or hard to read in dim rooms. We created Song of Zion so churches, worship leaders, and everyday believers can have a clean, reliable songbook that works smoothly on mobile devices—even when your internet connection is spotty.'),
      SizedBox(height: 20), Text('What You Can Do', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)), SizedBox(height: 6),
      Text('• Search fast: Find songs by title, number, lyrics, or theme in seconds.\n• Read comfortably: Adjust font size, switch to dark mode, and keep the screen awake while you sing.\n• Stay ready for service: Save setlists or favorite songs for quick access on Sundays and midweek meetings.'),
      SizedBox(height: 20), Text('Our Heart', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)), SizedBox(height: 6),
      Text('Music helps us lift our voices, remember Scripture, and worship side by side. Our goal is to keep the focus on the songs and the community singing them—without clutter, confusion, or distractions.'),
      SizedBox(height: 20), Text('Get in Touch', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)), SizedBox(height: 6),
      Text('Spot a typo, have a song request, or want to share feedback? We’d love to hear from you at samm777@gmail.com or bethelnagpur.in.'),
    ]),
  );
}
