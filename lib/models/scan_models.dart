import 'dart:convert';

enum FilterType {
  original('Gốc'),
  magicColor('Tài liệu màu'),
  document('Văn bản'),
  grayscale('Xám'),
  blackAndWhite('Trắng đen');

  const FilterType(this.label);
  final String label;

  static FilterType fromName(String? value) {
    return FilterType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => FilterType.magicColor,
    );
  }
}

class Point2D {
  const Point2D(this.x, this.y);

  final double x;
  final double y;

  Map<String, double> toJson() => {'x': x, 'y': y};

  factory Point2D.fromJson(Map<String, dynamic> json) => Point2D(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      );

  Point2D clamped() => Point2D(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Point2D && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Point2D(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}

class QuadCorners {
  const QuadCorners({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  final Point2D topLeft;
  final Point2D topRight;
  final Point2D bottomRight;
  final Point2D bottomLeft;

  static const QuadCorners defaultQuad = QuadCorners(
    topLeft: Point2D(0.08, 0.08),
    topRight: Point2D(0.92, 0.08),
    bottomRight: Point2D(0.92, 0.92),
    bottomLeft: Point2D(0.08, 0.92),
  );

  static const QuadCorners fullImage = QuadCorners(
    topLeft: Point2D(0.0, 0.0),
    topRight: Point2D(1.0, 0.0),
    bottomRight: Point2D(1.0, 1.0),
    bottomLeft: Point2D(0.0, 1.0),
  );

  List<Point2D> get asList => [topLeft, topRight, bottomRight, bottomLeft];

  QuadCorners copyWith({
    Point2D? topLeft,
    Point2D? topRight,
    Point2D? bottomRight,
    Point2D? bottomLeft,
  }) {
    return QuadCorners(
      topLeft: (topLeft ?? this.topLeft).clamped(),
      topRight: (topRight ?? this.topRight).clamped(),
      bottomRight: (bottomRight ?? this.bottomRight).clamped(),
      bottomLeft: (bottomLeft ?? this.bottomLeft).clamped(),
    );
  }

  QuadCorners rotate90Clockwise() {
    Point2D rot(Point2D p) => Point2D(1.0 - p.y, p.x).clamped();
    return QuadCorners(
      topLeft: rot(bottomLeft),
      topRight: rot(topLeft),
      bottomRight: rot(topRight),
      bottomLeft: rot(bottomRight),
    );
  }

  String toJsonString() => jsonEncode({
        'tl': topLeft.toJson(),
        'tr': topRight.toJson(),
        'br': bottomRight.toJson(),
        'bl': bottomLeft.toJson(),
      });

  factory QuadCorners.fromJsonString(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return QuadCorners(
        topLeft: Point2D.fromJson(map['tl'] as Map<String, dynamic>),
        topRight: Point2D.fromJson(map['tr'] as Map<String, dynamic>),
        bottomRight: Point2D.fromJson(map['br'] as Map<String, dynamic>),
        bottomLeft: Point2D.fromJson(map['bl'] as Map<String, dynamic>),
      );
    } catch (_) {
      return QuadCorners.defaultQuad;
    }
  }
}

class ScanFolder {
  const ScanFolder({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.documentCount = 0,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int documentCount;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory ScanFolder.fromMap(Map<String, Object?> map) => ScanFolder(
        id: map['id'] as String,
        name: map['name'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
        documentCount: (map['doc_count'] as int?) ?? 0,
      );
}

class ScanDocument {
  const ScanDocument({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
    this.folderName,
    this.pageCount = 0,
    this.coverPath,
  });

  final String id;
  final String? folderId;
  final String? folderName;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int pageCount;
  final String? coverPath;

  Map<String, Object?> toMap() => {
        'id': id,
        'folder_id': folderId,
        'title': title,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory ScanDocument.fromMap(Map<String, Object?> map) => ScanDocument(
        id: map['id'] as String,
        folderId: map['folder_id'] as String?,
        folderName: map['folder_name'] as String?,
        title: map['title'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
        pageCount: (map['page_count'] as int?) ?? 0,
        coverPath: map['cover_path'] as String?,
      );
}

class ScanPage {
  const ScanPage({
    required this.id,
    required this.documentId,
    required this.pageIndex,
    required this.rawPath,
    required this.processedPath,
    required this.corners,
    required this.filterType,
    required this.rotationDeg,
    required this.createdAt,
  });

  final String id;
  final String documentId;
  final int pageIndex;
  final String rawPath;
  final String processedPath;
  final QuadCorners corners;
  final FilterType filterType;
  final int rotationDeg;
  final DateTime createdAt;

  ScanPage copyWith({
    int? pageIndex,
    String? processedPath,
    QuadCorners? corners,
    FilterType? filterType,
    int? rotationDeg,
  }) {
    return ScanPage(
      id: id,
      documentId: documentId,
      pageIndex: pageIndex ?? this.pageIndex,
      rawPath: rawPath,
      processedPath: processedPath ?? this.processedPath,
      corners: corners ?? this.corners,
      filterType: filterType ?? this.filterType,
      rotationDeg: rotationDeg ?? this.rotationDeg,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'document_id': documentId,
        'page_index': pageIndex,
        'raw_path': rawPath,
        'processed_path': processedPath,
        'corners_json': corners.toJsonString(),
        'filter_type': filterType.name,
        'rotation_deg': rotationDeg,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory ScanPage.fromMap(Map<String, Object?> map) => ScanPage(
        id: map['id'] as String,
        documentId: map['document_id'] as String,
        pageIndex: map['page_index'] as int,
        rawPath: map['raw_path'] as String,
        processedPath: map['processed_path'] as String,
        corners: QuadCorners.fromJsonString(map['corners_json'] as String),
        filterType: FilterType.fromName(map['filter_type'] as String?),
        rotationDeg: (map['rotation_deg'] as int?) ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );
}
