import 'package:flutter/foundation.dart';

import '../models/scan_models.dart';
import '../services/database_service.dart';
import '../services/file_storage_service.dart';

class LibraryProvider extends ChangeNotifier {
  LibraryProvider({
    required this.db,
    required this.storage,
  });

  final DatabaseService db;
  final FileStorageService storage;

  List<ScanFolder> _folders = [];
  List<ScanDocument> _documents = [];
  String? _selectedFolderId;
  String _searchQuery = '';
  bool _isLoading = false;

  List<ScanFolder> get folders => _folders;
  List<ScanDocument> get documents => _documents;
  String? get selectedFolderId => _selectedFolderId;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;

  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();
    try {
      _folders = await db.getFolders();
      _documents = await db.getDocuments(
        folderId: _selectedFolderId,
        query: _searchQuery,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshDocuments() async {
    _folders = await db.getFolders();
    _documents = await db.getDocuments(
      folderId: _selectedFolderId,
      query: _searchQuery,
    );
    notifyListeners();
  }

  Future<void> selectFolder(String? folderId) async {
    if (_selectedFolderId == folderId) return;
    _selectedFolderId = folderId;
    await refreshDocuments();
  }

  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    await refreshDocuments();
  }

  Future<ScanFolder> createFolder(String name) async {
    final folder = await db.createFolder(name);
    await refreshDocuments();
    return folder;
  }

  Future<void> renameFolder(String folderId, String newName) async {
    await db.renameFolder(folderId, newName);
    await refreshDocuments();
  }

  Future<void> deleteFolder(String folderId) async {
    await db.deleteFolder(folderId);
    if (_selectedFolderId == folderId) {
      _selectedFolderId = null;
    }
    await refreshDocuments();
  }

  Future<void> renameDocument(String docId, String newTitle) async {
    await db.renameDocument(docId, newTitle);
    await refreshDocuments();
  }

  Future<void> moveDocument(String docId, String? folderId) async {
    await db.moveDocument(docId, folderId);
    await refreshDocuments();
  }

  Future<void> deleteDocument(String docId) async {
    await db.deleteDocument(docId);
    await storage.deleteDocumentDirectory(docId);
    await refreshDocuments();
  }
}
