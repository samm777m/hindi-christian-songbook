import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/song.dart';

class SongDatabase {
  SongDatabase._();

  static final SongDatabase instance = SongDatabase._();
  static const _databaseName = 'hindi_christian_songbook.db';
  static const _databaseVersion = 5;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, _databaseName),
      version: _databaseVersion,
      onCreate: (db, version) async {
        await _createSchema(db);
        await _importBundledSongs(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createSchema(db);
        }
        if (oldVersion < 3) {
          final columns = await db.rawQuery('PRAGMA table_info(songs)');
          final hasSourceFile = columns.any((column) => column['name'] == 'source_file');
          if (!hasSourceFile) {
            await db.execute('ALTER TABLE songs ADD COLUMN source_file TEXT');
          }
        }
        if (oldVersion < 2) {
          await _importBundledSongs(db);
        }
        if (oldVersion < 4) {
          await _createDraftSchema(db);
        }
        if (oldVersion < 5) {
          final columns = await db.rawQuery('PRAGMA table_info(songs)');
          final hasSearchTerms = columns.any((column) => column['name'] == 'search_terms');
          if (!hasSearchTerms) await db.execute('ALTER TABLE songs ADD COLUMN search_terms TEXT NOT NULL DEFAULT \'\'');
        }
      },
    );
    // Synchronize the complete song catalogue bundled in this APK on first database
    // access after launch. New song numbers are inserted and existing numbers
    // are replaced with the APK's latest title, lyrics, and search terms.
    await _importBundledSongs(_database!);
    await _createDraftSchema(_database!);
    await _importBundledDrafts(_database!);
    return _database!;
  }

  Future<void> _createDraftSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS song_import_drafts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_number INTEGER,
        title TEXT NOT NULL,
        lyrics TEXT NOT NULL,
        source_file TEXT NOT NULL,
        review_status TEXT NOT NULL DEFAULT 'needs_review'
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_song_drafts_source_title ON song_import_drafts(source_file, title)',
    );
  }

  Future<void> _importBundledDrafts(Database db) async {
    final raw = await rootBundle.loadString('assets/data/song_drafts.json');
    final records = jsonDecode(raw) as List<dynamic>;
    final batch = db.batch();
    for (final item in records) {
      final draft = Map<String, dynamic>.from(item as Map);
      batch.insert(
        'song_import_drafts',
        draft,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_number INTEGER NOT NULL UNIQUE,
        title TEXT NOT NULL,
        lyrics TEXT NOT NULL,
        source_file TEXT,
        search_terms TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_songs_title ON songs(title COLLATE NOCASE)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS song_import_drafts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_number INTEGER,
        title TEXT NOT NULL,
        lyrics TEXT NOT NULL,
        source_file TEXT NOT NULL,
        review_status TEXT NOT NULL DEFAULT 'needs_review'
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_song_drafts_source ON song_import_drafts(source_file)',
    );
  }

  Future<void> _importBundledSongs(Database db) async {
    final raw = await rootBundle.loadString('assets/data/songs.json');
    final records = jsonDecode(raw) as List<dynamic>;
    final batch = db.batch();
    for (final item in records) {
      final song = Map<String, dynamic>.from(item as Map);
      batch.insert(
        'songs',
        {
          'song_number': song['song_number'],
          'title': song['title'],
          'lyrics': song['lyrics'],
          'source_file': song['source_file'],
          'search_terms': (song['search_terms'] as String?) ?? '',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Upsert reviewed songs when a later PDF or image batch is imported.
  Future<void> upsertSongs(List<Map<String, Object?>> records) async {
    final db = await database;
    final batch = db.batch();
    for (final record in records) {
      batch.insert(
        'songs',
        record,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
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
          : '(CAST(song_number AS TEXT) LIKE ? OR title LIKE ? OR lyrics LIKE ? OR search_terms LIKE ?)',
      whereArgs: trimmed.isEmpty
          ? null
          : ['%$trimmed%', '%$trimmed%', '%$trimmed%', '%$trimmed%'],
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
