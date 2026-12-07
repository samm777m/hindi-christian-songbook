class Song {
  const Song({
    required this.id,
    required this.songNumber,
    required this.title,
    required this.lyrics,
  });

  final int id;
  final int songNumber;
  final String title;
  final String lyrics;

  factory Song.fromMap(Map<String, Object?> map) => Song(
        id: map['id'] as int,
        songNumber: map['song_number'] as int,
        title: map['title'] as String,
        lyrics: map['lyrics'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'song_number': songNumber,
        'title': title,
        'lyrics': lyrics,
      };
}
