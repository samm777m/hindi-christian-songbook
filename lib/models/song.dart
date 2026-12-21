class Song {
  const Song({
    required this.id,
    required this.songNumber,
    required this.title,
    required this.lyrics,
    this.searchTerms = '',
    this.pdfPage,
  });

  final int id;
  final int songNumber;
  final String title;
  final String lyrics;
  final String searchTerms;
  /// 1-based page number in the approved master PDF.
  final int? pdfPage;

  factory Song.fromMap(Map<String, Object?> map) => Song(
        id: map['id'] as int,
        songNumber: map['song_number'] as int,
        title: map['title'] as String,
        lyrics: map['lyrics'] as String,
        searchTerms: (map['search_terms'] as String?) ?? '',
        pdfPage: map['pdf_page'] as int?,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'song_number': songNumber,
        'title': title,
        'lyrics': lyrics,
        'search_terms': searchTerms,
        'pdf_page': pdfPage,
      };
}
