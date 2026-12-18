import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/scan_models.dart';

class DatabaseService {
  final Uuid _uuid = const Uuid();

  Database? _db;
  Future<Database>? _openingFuture;
  bool _closing = false;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _closing = false;
    final opening = _openingFuture ??= _open();
    try {
      final opened = await opening;
      if (_closing) {
        await opened.close();
        throw StateError('DatabaseService is closing');
      }
      _db = opened;
      return opened;
    } finally {
      if (identical(_openingFuture, opening)) {
        _openingFuture = null;
      }
    }
  }

  Future<Database> _open() async {
    final dbPath = p.join(await getDatabasesPath(), 'leafscan.db');
    return openDatabase(
      dbPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.rawQuery('PRAGMA journal_mode = WAL');
        await db.execute('PRAGMA synchronous = NORMAL');
      },
      onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE folders (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE documents (
              id TEXT PRIMARY KEY,
              folder_id TEXT REFERENCES folders(id) ON DELETE SET NULL,
              title TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE pages (
              id TEXT PRIMARY KEY,
              document_id TEXT NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
              page_index INTEGER NOT NULL,
              raw_path TEXT NOT NULL,
              processed_path TEXT NOT NULL,
              corners_json TEXT NOT NULL,
              filter_type TEXT NOT NULL,
              rotation_deg INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_documents_folder ON documents(folder_id)',
          );
          await db.execute(
            'CREATE INDEX idx_pages_doc_order ON pages(document_id, page_index)',
          );
      },
    );
  }

  Future<void> close() async {
    _closing = true;
    final opening = _openingFuture;
    _openingFuture = null;
    if (opening != null) {
      try {
        final db = await opening;
        if (db.isOpen) await db.close();
      } catch (_) {}
    }
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  // --- Folders ---

  Future<List<ScanFolder>> getFolders() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT f.*, COUNT(d.id) AS doc_count
      FROM folders f
      LEFT JOIN documents d ON d.folder_id = f.id
      GROUP BY f.id
      ORDER BY f.name COLLATE NOCASE ASC
    ''');
    return rows.map(ScanFolder.fromMap).toList();
  }

  Future<ScanFolder> createFolder(String name) async {
    final db = await database;
    final now = DateTime.now();
    final folder = ScanFolder(
      id: _uuid.v4(),
      name: name.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('folders', folder.toMap());
    return folder;
  }

  Future<void> renameFolder(String folderId, String newName) async {
    final db = await database;
    await db.update(
      'folders',
      {
        'name': newName.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [folderId],
    );
  }

  Future<void> deleteFolder(String folderId) async {
    final db = await database;
    await db.delete('folders', where: 'id = ?', whereArgs: [folderId]);
  }

  // --- Documents ---

  Future<List<ScanDocument>> getDocuments({
    String? folderId,
    String? query,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final args = <Object?>[];

    if (folderId != null && folderId.isNotEmpty) {
      whereClauses.add('d.folder_id = ?');
      args.add(folderId);
    }
    if (query != null && query.trim().isNotEmpty) {
      whereClauses.add(
        "(d.title LIKE ? ESCAPE '\\' OR IFNULL(f.name, '') LIKE ? ESCAPE '\\')",
      );
      final escaped = query
          .trim()
          .replaceAll('\\', '\\\\')
          .replaceAll('%', '\\%')
          .replaceAll('_', '\\_');
      final pattern = '%$escaped%';
      args.add(pattern);
      args.add(pattern);
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        d.*,
        f.name AS folder_name,
        (SELECT COUNT(*) FROM pages p WHERE p.document_id = d.id) AS page_count,
        (SELECT p.processed_path FROM pages p WHERE p.document_id = d.id ORDER BY p.page_index ASC LIMIT 1) AS cover_path
      FROM documents d
      LEFT JOIN folders f ON f.id = d.folder_id
      $whereSql
      ORDER BY d.updated_at DESC
    ''', args);

    return rows.map(ScanDocument.fromMap).toList();
  }

  Future<ScanDocument?> getDocument(String docId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        d.*,
        f.name AS folder_name,
        (SELECT COUNT(*) FROM pages p WHERE p.document_id = d.id) AS page_count,
        (SELECT p.processed_path FROM pages p WHERE p.document_id = d.id ORDER BY p.page_index ASC LIMIT 1) AS cover_path
      FROM documents d
      LEFT JOIN folders f ON f.id = d.folder_id
      WHERE d.id = ?
      LIMIT 1
    ''', [docId]);
    if (rows.isEmpty) return null;
    return ScanDocument.fromMap(rows.first);
  }

  Future<ScanDocument> createDocument({
    required String title,
    String? folderId,
    String? id,
  }) async {
    final db = await database;
    final now = DateTime.now();
    final doc = ScanDocument(
      id: id ?? _uuid.v4(),
      folderId: folderId,
      title: title.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('documents', doc.toMap());
    return doc;
  }

  Future<void> renameDocument(String docId, String newTitle) async {
    final db = await database;
    await db.update(
      'documents',
      {
        'title': newTitle.trim(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [docId],
    );
  }

  Future<void> moveDocument(String docId, String? folderId) async {
    final db = await database;
    await db.update(
      'documents',
      {
        'folder_id': folderId,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [docId],
    );
  }

  Future<void> deleteDocument(String docId) async {
    final db = await database;
    await db.delete('documents', where: 'id = ?', whereArgs: [docId]);
  }

  // --- Pages ---

  Future<List<ScanPage>> getPages(String documentId) async {
    final db = await database;
    final rows = await db.query(
      'pages',
      where: 'document_id = ?',
      whereArgs: [documentId],
      orderBy: 'page_index ASC',
    );
    return rows.map(ScanPage.fromMap).toList();
  }

  Future<void> savePagesAtomic({
    required String documentId,
    required List<ScanPage> pages,
    String? newDocumentTitle,
    String? folderId,
  }) async {
    final db = await database;
    final now = DateTime.now();
    await db.transaction((txn) async {
      if (newDocumentTitle != null) {
        final doc = ScanDocument(
          id: documentId,
          folderId: folderId,
          title: newDocumentTitle.trim(),
          createdAt: now,
          updatedAt: now,
        );
        await txn.insert('documents', doc.toMap());
      } else {
        await txn.update(
          'documents',
          {'updated_at': now.millisecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [documentId],
        );
      }
      for (final page in pages) {
        await txn.insert('pages', page.toMap());
      }
    });
  }

  Future<void> addPage(ScanPage page) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('pages', page.toMap());
      await txn.update(
        'documents',
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [page.documentId],
      );
    });
  }

  Future<void> updatePage(ScanPage page) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'pages',
        page.toMap(),
        where: 'id = ?',
        whereArgs: [page.id],
      );
      await txn.update(
        'documents',
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [page.documentId],
      );
    });
  }

  Future<void> deletePage(String pageId, String documentId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('pages', where: 'id = ?', whereArgs: [pageId]);
      final remaining = await txn.query(
        'pages',
        columns: ['id'],
        where: 'document_id = ?',
        whereArgs: [documentId],
        orderBy: 'page_index ASC',
      );
      for (var i = 0; i < remaining.length; i++) {
        await txn.update(
          'pages',
          {'page_index': i},
          where: 'id = ?',
          whereArgs: [remaining[i]['id']],
        );
      }
      await txn.update(
        'documents',
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [documentId],
      );
    });
  }

  Future<void> reorderPages(
    String documentId,
    List<String> orderedPageIds,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      for (var i = 0; i < orderedPageIds.length; i++) {
        await txn.update(
          'pages',
          {'page_index': i},
          where: 'id = ? AND document_id = ?',
          whereArgs: [orderedPageIds[i], documentId],
        );
      }
      await txn.update(
        'documents',
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [documentId],
      );
    });
  }
}
