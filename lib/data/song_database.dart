import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/song.dart';

class SongDatabase {
  SongDatabase._();

  static final SongDatabase instance = SongDatabase._();
  static const _databaseName = 'hindi_christian_songbook.db';
  static const _databaseVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, _databaseName),
      version: _databaseVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE songs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            song_number INTEGER NOT NULL UNIQUE,
            title TEXT NOT NULL,
            lyrics TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_songs_title ON songs(title COLLATE NOCASE)',
        );
      },
    );
    return _database!;
  }

  Future<List<Song>> searchSongs({
    String query = '',
    String sortBy = 'song_number',
    bool descending = false,
  }) async {
    final db = await database;
    final safeSort = sortBy == 'title' ? 'title COLLATE NOCASE' : 'song_number';
    final order = descending ? 'DESC' : 'ASC';
    final trimmed = query.trim();

    final rows = await db.query(
      'songs',
      where: trimmed.isEmpty
          ? null
          : '(CAST(song_number AS TEXT) LIKE ? OR title LIKE ? OR lyrics LIKE ?)',
      whereArgs: trimmed.isEmpty
          ? null
          : ['%$trimmed%', '%$trimmed%', '%$trimmed%'],
      orderBy: '$safeSort $order',
    );
    return rows.map(Song.fromMap).toList(growable: false);
  }

  Future<Song?> songByNumber(int number) async {
    final db = await database;
    final rows = await db.query(
      'songs',
      where: 'song_number = ?',
      whereArgs: [number],
      limit: 1,
    );
    return rows.isEmpty ? null : Song.fromMap(rows.first);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
