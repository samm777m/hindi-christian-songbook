import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/song.dart';

class SongDatabase {
  SongDatabase._();

  static final SongDatabase instance = SongDatabase._();
  static const _databaseName = 'hindi_christian_songbook.db';
  static const _databaseVersion = 8;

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
        // Version 6: replace the temporary seed catalogue with the reviewed
        // bundled preview catalogue while retaining all tables and app features.
        if (oldVersion < 6) {
          await db.delete('songs');
        }
        if (oldVersion < 7) {
          final columns = await db.rawQuery('PRAGMA table_info(songs)');
          final names = columns.map((column) => column['name']).toSet();
          if (!names.contains('scripture')) {
            await db.execute("ALTER TABLE songs ADD COLUMN scripture TEXT NOT NULL DEFAULT ''");
          }
          if (!names.contains('tune_reference')) {
            await db.execute("ALTER TABLE songs ADD COLUMN tune_reference TEXT NOT NULL DEFAULT ''");
          }
        }
        if (oldVersion < 8) {
          final columns = await db.rawQuery('PRAGMA table_info(songs)');
          final names = columns.map((column) => column['name']).toSet();
          if (!names.contains('page_heading')) {
            await db.execute("ALTER TABLE songs ADD COLUMN page_heading TEXT NOT NULL DEFAULT ''");
          }
        }
      },
    );
    // Synchronize the complete song catalogue bundled in this APK on first database
    // access after launch. New song numbers are inserted and existing numbers
    // are replaced with the APK's latest title, lyrics, and search terms.
    await _importBundledSongs(_database!);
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

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS songs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        song_number INTEGER NOT NULL UNIQUE,
        title TEXT NOT NULL,
        lyrics TEXT NOT NULL,
        source_file TEXT,
        search_terms TEXT NOT NULL DEFAULT '',
        scripture TEXT NOT NULL DEFAULT '',
        tune_reference TEXT NOT NULL DEFAULT '',
        page_heading TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_songs_title ON songs(title COLLATE NOCASE)',
    );
  }

  Future<void> _importBundledSongs(Database db) async {
    final raw = await rootBundle.loadString('assets/data/songs.json');
    final records = jsonDecode(raw) as List<dynamic>;
    final draftRaw = await rootBundle.loadString('assets/data/song_import_drafts.json');
    final draftRecords = jsonDecode(draftRaw) as List<dynamic>;
    final combinedRecords = <dynamic>[...records, ...draftRecords];
    final songs = combinedRecords.map((item) {
      final song = Map<String, dynamic>.from(item as Map);
      return <String, Object?>{
        'song_number': song['song_number'],
        'title': song['title'],
        'lyrics': song['lyrics'],
        'source_file': song['source_file'],
        'search_terms': (song['search_terms'] as String?) ?? '',
        'scripture': (song['scripture'] as String?) ?? '',
        'tune_reference': (song['tune_reference'] as String?) ?? '',
        'page_heading': (song['page_heading'] as String?) ?? '',
      };
    }).toList(growable: false);
    await _syncSongs(db, songs);
  }

  // Apply a complete catalogue update atomically. Updating existing rows in place
  // preserves their SQLite ids and works on older Android SQLite versions that do
  // not support INSERT ... ON CONFLICT DO UPDATE.
  Future<void> _syncSongs(
    Database db,
    List<Map<String, Object?>> records,
  ) async {
    await db.transaction((txn) async {
      for (final record in records) {
        final number = record['song_number'];
        final existing = await txn.query(
          'songs',
          where: 'song_number = ?',
          whereArgs: [number],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('songs', record);
        } else {
          final current = existing.first;
          final changed = record.entries.any((entry) => current[entry.key] != entry.value);
          if (changed) {
            await txn.update(
              'songs',
              record,
              where: 'song_number = ?',
              whereArgs: [number],
            );
          }
        }
      }
    });
  }

  /// Upsert reviewed songs when a later PDF or image batch is imported.
  Future<void> upsertSongs(List<Map<String, Object?>> records) async {
    final db = await database;
    await _syncSongs(db, records);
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
