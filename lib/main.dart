import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'data/song_database.dart';
import 'models/song.dart';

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
  bool _isLoadingSongs = true;
  String? _loadError;
  @override void initState() { super.initState(); _search.addListener(_handleSearchChanged); _loadSongs(); _initSpeech(); }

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
      _visibleSongs = List<Song>.of(_allSongs);
      return;
    }
    _visibleSongs = _allSongs.where((song) =>
      song.songNumber.toString().contains(term) ||
      song.title.toLowerCase().contains(term) ||
      song.lyrics.toLowerCase().contains(term) ||
      song.searchTerms.toLowerCase().contains(term)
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
          Row(children: [
            const Text('Find Song', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('By Number', style: TextStyle(fontSize: 12)), selected: _sortBy == 'song_number', onSelected: (_) => _changeSort('song_number')),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('By Title', style: TextStyle(fontSize: 12)), selected: _sortBy == 'title', onSelected: (_) => _changeSort('title')),
          ]),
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
                            return Card(margin: EdgeInsets.zero, child: ListTile(
                              leading: CircleAvatar(radius: 19, child: Text('${index + 1}', style: const TextStyle(fontSize: 14))),
                              title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                              subtitle: Text('गीत नंबर ${song.songNumber}', style: const TextStyle(fontSize: 12)),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                final start = _allSongs.indexWhere((item) => item.songNumber == song.songNumber);
                                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SongReaderPage(song: song, songs: _allSongs, currentIndex: start < 0 ? 0 : start)));
                              },
                            ));
                          },
                        )),

        ]),
      ),
    );
  }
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
  double _fontSize = 14;
  double _scaleStartFontSize = 14;
  bool _keepAwake = false;
  @override void initState() { super.initState(); _currentIndex = widget.currentIndex; _loadFontSize(); }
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
  void _moveSong(int delta) { final next = _currentIndex + delta; if (next < 0 || next >= widget.songs.length) return; setState(() => _currentIndex = next); }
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
  @override void dispose() { if (_keepAwake) WakelockPlus.disable(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('गीत नंबर ${_currentSong.songNumber}'), actions: [
      IconButton(tooltip: 'Decrease font size', onPressed: () => _changeFontSize(-1), icon: const Icon(Icons.text_decrease)),
      IconButton(tooltip: 'Increase font size', onPressed: () => _changeFontSize(1), icon: const Icon(Icons.text_increase)),
      IconButton(tooltip: _keepAwake ? 'Allow screen to sleep' : 'Keep screen awake', onPressed: _toggleKeepAwake, icon: Icon(_keepAwake ? Icons.screen_lock_portrait : Icons.screen_lock_landscape)),
    ]),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 8),
        Expanded(child: GestureDetector(
          onScaleStart: _scaleStart,
          onScaleUpdate: _scaleUpdate,
          onScaleEnd: _scaleEnd,
          child: SingleChildScrollView(child: _SongLyrics(song: _currentSong, fontSize: _fontSize)),
        )),
      ]),
    ),
    bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      FilledButton.icon(onPressed: _currentIndex > 0 ? () => _moveSong(-1) : null, icon: const Icon(Icons.chevron_left), label: const Text('पिछला गीत')),
      Text('${_currentIndex + 1} / ${widget.songs.length}'),
      FilledButton.icon(onPressed: _currentIndex < widget.songs.length - 1 ? () => _moveSong(1) : null, icon: const Icon(Icons.chevron_right), label: const Text('अगला गीत')),
    ]))),
  );
}

class _SongLyrics extends StatelessWidget {
  const _SongLyrics({required this.song, required this.fontSize});
  final Song song;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final blocks = song.lyrics
        .trim()
        .split(RegExp(r'\n\s*\n'))
        .where((block) => block.trim().isNotEmpty)
        .toList(growable: false);
    final lyricStyle = TextStyle(fontSize: fontSize, height: 1.30);
    final stanzaStyle = lyricStyle.copyWith(fontWeight: FontWeight.normal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (song.pageHeading.isNotEmpty) ...[
          Center(child: Text(song.pageHeading, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
          const SizedBox(height: 3),
          const Center(child: Text('भजन संहिता - आराधना', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          const SizedBox(height: 7),
        ] else ...[
          const Align(alignment: Alignment.centerLeft, child: Text('भजन संहिता - आराधना', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
        ],
        if (song.tuneReference.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '${song.songNumber}',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Text(song.tuneReference, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ],
        if (song.scripture.isNotEmpty) ...[
          const SizedBox(height: 8),
          Center(
            child: Text(
              '(${song.scripture})',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 15),
        ],
        for (var index = 0; index < blocks.length; index++) ...[
          if (index > 0) SizedBox(height: index == 1 ? 19 : 15),
          _SongTextBlock(
            text: blocks[index].trim(),
            style: stanzaStyle,
            numberStyle: stanzaStyle,
          ),
        ],
        const SizedBox(height: 20),
      ],
    );
  }
}

class _SongTextBlock extends StatelessWidget {
  const _SongTextBlock({
    required this.text,
    required this.style,
    required this.numberStyle,
  });
  final String text;
  final TextStyle style;
  final TextStyle numberStyle;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final stanzaMatch = RegExp(r'^(\d+)\.\s*').firstMatch(lines.first);
    final stanzaNumber = stanzaMatch?.group(1);
    if (stanzaMatch != null) {
      lines[0] = lines[0].substring(stanzaMatch.end);
    }

    final marker = RegExp(r'\s+\[दायाँ: (.*?)\]$');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 31,
            child: stanzaNumber == null
                ? const SizedBox.shrink()
                : Text('$stanzaNumber.', style: numberStyle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in lines)
                  Builder(builder: (context) {
                    final match = marker.firstMatch(line);
                    final mainText = match == null
                        ? line
                        : line.substring(0, match.start).trimRight();
                    final rightText = match?.group(1);
                    if (rightText == null) {
                      return SelectableText(
                        mainText,
                        textAlign: TextAlign.left,
                        style: style,
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SelectableText(
                            mainText,
                            textAlign: TextAlign.left,
                            style: style,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: SelectableText(
                            rightText,
                            textAlign: TextAlign.right,
                            style: style.copyWith(fontSize: (style.fontSize ?? 14) * 0.88),
                          ),
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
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
);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 31,
            child: stanzaNumber == null
                ? const SizedBox.shrink()
                : Text('$stanzaNumber.', style: numberStyle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in lines)
                  Builder(builder: (context) {
                    final match = marker.firstMatch(line);
                    final mainText = match == null
                        ? line
                        : line.substring(0, match.start).trimRight();
                    final rightText = match?.group(1);
                    if (rightText == null) {
                      return SelectableText(
                        mainText,
                        textAlign: TextAlign.left,
                        style: style,
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SelectableText(
                            mainText,
                            textAlign: TextAlign.left,
                            style: style,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: SelectableText(
                            rightText,
                            textAlign: TextAlign.right,
                            style: style.copyWith(fontSize: (style.fontSize ?? 14) * 0.88),
                          ),
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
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
