import 'package:camscan_app/models/scan_models.dart';
import 'package:camscan_app/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DatabaseService db;

  setUp(() {
    db = DatabaseService(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('folder CRUD and safe deletion keeps documents intact', () async {
    final folder = await db.createFolder('Hóa đơn');
    final doc = await db.createDocument(title: 'Hóa đơn điện', folderId: folder.id);

    final folders = await db.getFolders();
    expect(folders.length, 1);
    expect(folders.first.documentCount, 1);

    await db.deleteFolder(folder.id);

    expect(await db.getFolders(), isEmpty);
    final savedDoc = await db.getDocument(doc.id);
    expect(savedDoc, isNotNull);
    expect(savedDoc!.folderId, isNull);
  });

  test('document search, page add, reorder, and cascade delete', () async {
    final doc1 = await db.createDocument(title: 'Hợp đồng thuê nhà');
    await db.createDocument(title: 'CCCD mặt trước');

    final p1 = ScanPage(
      id: 'p1',
      documentId: doc1.id,
      pageIndex: 0,
      rawPath: '/tmp/r1.jpg',
      processedPath: '/tmp/p1.jpg',
      corners: QuadCorners.defaultQuad,
      filterType: FilterType.magicColor,
      rotationDeg: 0,
      createdAt: DateTime.now(),
    );
    final p2 = ScanPage(
      id: 'p2',
      documentId: doc1.id,
      pageIndex: 1,
      rawPath: '/tmp/r2.jpg',
      processedPath: '/tmp/p2.jpg',
      corners: QuadCorners.fullImage,
      filterType: FilterType.blackAndWhite,
      rotationDeg: 90,
      createdAt: DateTime.now(),
    );
    await db.addPage(p1);
    await db.addPage(p2);

    // Search by title
    final searchResults = await db.getDocuments(query: 'Hợp đồng');
    expect(searchResults.length, 1);
    expect(searchResults.first.pageCount, 2);
    expect(searchResults.first.coverPath, '/tmp/p1.jpg');

    // Reorder pages: p2 first, p1 second
    await db.reorderPages(doc1.id, ['p2', 'p1']);
    final reordered = await db.getPages(doc1.id);
    expect(reordered.map((e) => e.id).toList(), ['p2', 'p1']);
    expect(reordered.map((e) => e.pageIndex).toList(), [0, 1]);

    // Deleting document cascades pages
    await db.deleteDocument(doc1.id);
    expect(await db.getPages(doc1.id), isEmpty);
  });
}
