import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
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

  Future<void> _importMasterPdf() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: false,
      );
      if (result == null || result.files.single.path == null) return;
      final selected = File(result.files.single.path!);
      final docs = await getApplicationDocumentsDirectory();
      final destination = File('${docs.path}/song_of_zion_master.pdf');
      await selected.copy(destination.path);
      await SongDatabase.instance.saveMasterPdfPath(destination.path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Master PDF imported. Song pages will use the original layout wherever a page mapping is available.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF import failed: $error')),
      );
    }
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
          IconButton(tooltip: 'Import finalized master PDF', onPressed: _importMasterPdf, icon: const Icon(Icons.picture_as_pdf_outlined)),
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
  double _fontSize = 16;
  double _scaleStartFontSize = 16;
  bool _keepAwake = false;
  PdfController? _pdfController;
  String? _masterPdfPath;
  @override void initState() {
    super.initState();
    _currentIndex = widget.currentIndex;
    _loadMasterPdf();
  }
  Future<void> _loadMasterPdf() async {
    final path = await SongDatabase.instance.getMasterPdfPath();
    if (!mounted || path == null || !File(path).existsSync()) return;
    _masterPdfPath = path;
    _pdfController = PdfController(
      document: PdfDocument.openFile(path),
      initialPage: _currentSong.pdfPage ?? 1,
    );
    if (mounted) setState(() {});
  }
  void _moveSong(int delta) {
    final next = _currentIndex + delta;
    if (next < 0 || next >= widget.songs.length) return;
    setState(() => _currentIndex = next);
    final page = widget.songs[next].pdfPage;
    if (page != null && _pdfController != null) _pdfController!.jumpToPage(page);
  }
  Song get _currentSong => widget.songs[_currentIndex];
  void _scaleStart(ScaleStartDetails details) { _scaleStartFontSize = _fontSize; }
  void _scaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount >= 2) setState(() => _fontSize = (_scaleStartFontSize * details.scale).clamp(13.0, 32.0));
  }
  Future<void> _toggleKeepAwake() async {
    setState(() => _keepAwake = !_keepAwake);
    if (_keepAwake) { await WakelockPlus.enable(); } else { await WakelockPlus.disable(); }
  }
  @override void dispose() { if (_keepAwake) WakelockPlus.disable(); _pdfController?.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('गीत नंबर ${_currentSong.songNumber}'), actions: [
      IconButton(tooltip: 'Decrease font size', onPressed: () => setState(() => _fontSize = (_fontSize - 1).clamp(13.0, 32.0)), icon: const Icon(Icons.text_decrease)),
      IconButton(tooltip: 'Increase font size', onPressed: () => setState(() => _fontSize = (_fontSize + 1).clamp(13.0, 32.0)), icon: const Icon(Icons.text_increase)),
      IconButton(tooltip: _keepAwake ? 'Allow screen to sleep' : 'Keep screen awake', onPressed: _toggleKeepAwake, icon: Icon(_keepAwake ? Icons.screen_lock_portrait : Icons.screen_lock_landscape)),
    ]),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: _pdfController != null && _currentSong.pdfPage != null
              ? PdfView(
                  key: ValueKey(_currentSong.pdfPage),
                  controller: _pdfController!,
                  scrollDirection: Axis.horizontal,
                  pageSnapping: true,
                  physics: const PageScrollPhysics(),
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.picture_as_pdf_outlined, size: 52),
                        const SizedBox(height: 12),
                        const Text(
                          'मूल गीत पृष्ठ देखने के लिए मास्टर PDF आयात करें।',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'सूची पृष्ठ पर PDF आइकन दबाएँ और Song of Zion की 524-पृष्ठ वाली मूल PDF चुनें। OCR पाठ को मूल गीत के रूप में नहीं दिखाया जाएगा।',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('सूची पर वापस जाएँ'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ]),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _currentIndex > 0 ? () => _moveSong(-1) : null,
                icon: const Icon(Icons.chevron_left),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_currentIndex > 0
                      ? 'पिछला गीत ${widget.songs[_currentIndex - 1].songNumber}'
                      : 'पिछला गीत'),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('गीत ${_currentSong.songNumber}'),
            ),
            Expanded(
              child: FilledButton.icon(
                onPressed: _currentIndex < widget.songs.length - 1 ? () => _moveSong(1) : null,
                icon: const Icon(Icons.chevron_right),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_currentIndex < widget.songs.length - 1
                      ? 'अगला गीत ${widget.songs[_currentIndex + 1].songNumber}'
                      : 'अगला गीत'),
                ),
              ),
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
          SelectableText(
            '${is258 ? index - 1 : index + 1}.  ${blocks[index].trim()}',
            textAlign: TextAlign.center,
            style: style,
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
