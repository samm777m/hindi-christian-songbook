class Song {
  const Song({
    required this.id,
    required this.songNumber,
    required this.title,
    required this.lyrics,
    this.searchTerms = '',
    this.scripture = '',
    this.tuneReference = '',
    this.pageHeading = '',
  });

  final int id;
  final int songNumber;
  final String title;
  final String lyrics;
  final String searchTerms;
  final String scripture;
  final String tuneReference;
  final String pageHeading;

  factory Song.fromMap(Map<String, Object?> map) => Song(
        id: map['id'] as int,
        songNumber: map['song_number'] as int,
        title: map['title'] as String,
        lyrics: map['lyrics'] as String,
        searchTerms: (map['search_terms'] as String?) ?? '',
        scripture: (map['scripture'] as String?) ?? '',
        tuneReference: (map['tune_reference'] as String?) ?? '',
        pageHeading: (map['page_heading'] as String?) ?? '',
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'song_number': songNumber,
        'title': title,
        'lyrics': lyrics,
        'search_terms': searchTerms,
        'scripture': scripture,
        'tune_reference': tuneReference,
        'page_heading': pageHeading,
      };
}
