import 'package:flutter/material.dart';

import 'data/song_database.dart';
import 'models/song.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SongbookApp());
}

class SongbookApp extends StatelessWidget {
  const SongbookApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF315C4B);
    return MaterialApp(
      title: 'Hindi Christian Songbook',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F8F5),
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: const SongIndexPage(),
    );
  }
}

class SongIndexPage extends StatefulWidget {
  const SongIndexPage({super.key});

  @override
  State<SongIndexPage> createState() => _SongIndexPageState();
}

class _SongIndexPageState extends State<SongIndexPage> {
  final _search = TextEditingController();
  String _sortBy = 'song_number';
  bool _descending = false;
  late Future<List<Song>> _songs;

  @override
  void initState() {
    super.initState();
    _songs = _loadSongs();
  }

  Future<List<Song>> _loadSongs() => SongDatabase.instance.searchSongs(
        query: _search.text,
        sortBy: _sortBy,
        descending: _descending,
      );

  void _refresh() {
    setState(() => _songs = _loadSongs());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('गीत संग्रह', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(
              'Hindi Christian Songbook',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sort order',
            onPressed: () {
              setState(() => _descending = !_descending);
              _refresh();
            },
            icon: const Icon(Icons.swap_vert),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => _refresh(),
              onSubmitted: (_) => _refresh(),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'गीत नंबर, नाम या lyrics खोजें',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _search.clear();
                    _refresh();
                  },
                  icon: const Icon(Icons.close),
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('क्रमबद्ध करें:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('नंबर अनुसार', style: TextStyle(fontSize: 13)),
                  selected: _sortBy == 'song_number',
                  onSelected: (_) {
                    setState(() => _sortBy = 'song_number');
                    _refresh();
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('नाम अनुसार', style: TextStyle(fontSize: 13)),
                  selected: _sortBy == 'title',
                  onSelected: (_) {
                    setState(() => _sortBy = 'title');
                    _refresh();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<Song>>(
                future: _songs,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('गीत लोड नहीं हो सके: ${snapshot.error}'));
                  }
                  final songs = snapshot.data ?? const <Song>[];
                  if (songs.isEmpty) {
                    return const _EmptyLibrary();
                  }
                  return ListView.separated(
                    itemCount: songs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: CircleAvatar(
                            radius: 20,
                            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                            child: Text('${index + 1}'),
                          ),
                          title: Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                          ),
                          subtitle: Text('गीत नंबर ${song.songNumber}', style: const TextStyle(fontSize: 13)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SongReaderPage(song: song),
                              ),
                            );
                            if (mounted) _refresh();
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.library_music_outlined,
                  size: 52, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              const Text(
                'गीत संग्रह तैयार हो रहा है',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'सत्यापित हिंदी गीत database में जोड़ने के बाद यहाँ दिखाई देंगे।',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
}

class SongReaderPage extends StatelessWidget {
  const SongReaderPage({super.key, required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('गीत नंबर ${song.songNumber}')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              song.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: _SongLyrics(song: song),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _SongLyrics extends StatelessWidget {
  const _SongLyrics({required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final blocks = song.lyrics
        .trim()
        .split(RegExp(r'\n\s*\n'))
        .where((block) => block.trim().isNotEmpty)
        .toList(growable: false);
    final isSong258 = song.songNumber == 258;
    const textStyle = TextStyle(fontSize: 19, height: 1.28);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < blocks.length; index++) ...[
          if (index > 0) const SizedBox(height: 17),
          if (isSong258 && index == 0)
            SelectableText(
              blocks[index].trim(),
              textAlign: TextAlign.center,
              style: textStyle.copyWith(fontWeight: FontWeight.w600),
            )
          else if (isSong258 && index == 1)
            SelectableText(
              blocks[index].trim(),
              textAlign: TextAlign.center,
              style: textStyle.copyWith(fontWeight: FontWeight.w600),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${isSong258 ? index - 1 : index + 1}.',
                    textAlign: TextAlign.left,
                    style: textStyle.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: SelectableText(
                    blocks[index].trim(),
                    textAlign: TextAlign.left,
                    style: textStyle,
                  ),
                ),
              ],
            ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}
