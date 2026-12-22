class Song {
  const Song({
    required this.id,
    required this.songNumber,
    required this.title,
    required this.lyrics,
    this.searchTerms = '',
    this.youtubeUrl,
  });

  final int id;
  final int songNumber;
  final String title;
  final String lyrics;
  final String searchTerms;
  final String? youtubeUrl;

  factory Song.fromMap(Map<String, Object?> map) => Song(
        id: map['id'] as int,
        songNumber: map['song_number'] as int,
        title: map['title'] as String,
        lyrics: map['lyrics'] as String,
        searchTerms: (map['search_terms'] as String?) ?? '',
        youtubeUrl: map['youtube_url'] as String?,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'song_number': songNumber,
        'title': title,
        'lyrics': lyrics,
        'search_terms': searchTerms,
        'youtube_url': youtubeUrl,
      };
}
