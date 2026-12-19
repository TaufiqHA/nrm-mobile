import 'category_model.dart';

class SongModel {
  final int songid;
  final String songtitle;
  final String songsinger;
  final String songurl;

  /// URL YouTube asli yang disimpan backend sebelum `songurl` ditimpa audio.
  final String? songyoutubeurl;

  /// URL video MP4 hasil unduhan backend. Null untuk lagu lama yang belum
  /// memiliki media tersimpan.
  final String? songvideourl;

  /// Media khusus kategori Musik Lirik Not (terpisah dari Musik Lirik).
  final String? songyoutubeurlNot;
  final String? songvideourlNot;
  final String? songurlNot;
  final int songcategory;
  final String? songlyric;
  final String? songnada;
  final String? songduration;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final CategoryModel? category;

  /// Semua kategori yang memuat lagu ini.
  final List<int> categoryIds;

  const SongModel({
    required this.songid,
    required this.songtitle,
    required this.songsinger,
    required this.songurl,
    this.songyoutubeurl,
    this.songvideourl,
    this.songyoutubeurlNot,
    this.songvideourlNot,
    this.songurlNot,
    required this.songcategory,
    this.songlyric,
    this.songnada,
    this.songduration,
    this.createdAt,
    this.updatedAt,
    this.category,
    this.categoryIds = const [],
  });

  /// True bila lagu termasuk kategori utama atau kategori tambahan.
  bool belongsToCategory(int categoryId) {
    return songcategory == categoryId || categoryIds.contains(categoryId);
  }

  /// True bila lagu termasuk salah satu kategori yang diberikan.
  bool belongsToAnyCategory(Iterable<int> categoryIds) {
    return categoryIds.any(belongsToCategory);
  }

  /// Nomor lagu disimpan pada kolom `songsinger` sebagai angka murni.
  /// Mengembalikan null untuk nilai non-numerik (mis. nama penyanyi).
  int? get songNumber => int.tryParse(songsinger.trim());

  /// Lagu sudah memiliki video MP4 tersimpan di storage backend.
  bool get hasVideo => songvideourl != null && songvideourl!.trim().isNotEmpty;

  /// True bila lagu memiliki link/ media Musik Lirik Not sendiri.
  bool get hasMusikLirikNotMedia =>
      (songyoutubeurlNot?.trim().isNotEmpty ?? false) ||
      (songurlNot?.trim().isNotEmpty ?? false);

  /// Versi lagu yang memakai media Musik Lirik Not untuk diputar dari
  /// kategori Buku Merah (Musik Lirik Not).
  SongModel asMusikLirikNotVersion() {
    if (!hasMusikLirikNotMedia) return this;

    return SongModel(
      songid: songid,
      songtitle: songtitle,
      songsinger: songsinger,
      songurl: songurlNot?.trim().isNotEmpty == true
          ? songurlNot!.trim()
          : songyoutubeurlNot!.trim(),
      songyoutubeurl: songyoutubeurlNot,
      songvideourl: songvideourlNot,
      songyoutubeurlNot: songyoutubeurlNot,
      songvideourlNot: songvideourlNot,
      songurlNot: songurlNot,
      songcategory: songcategory,
      songlyric: songlyric,
      songnada: songnada,
      songduration: songduration,
      createdAt: createdAt,
      updatedAt: updatedAt,
      category: category,
      categoryIds: categoryIds,
    );
  }

  SongModel copyWith({
    int? songid,
    String? songtitle,
    String? songsinger,
    String? songurl,
    String? songyoutubeurl,
    String? songvideourl,
    String? songyoutubeurlNot,
    String? songvideourlNot,
    String? songurlNot,
    int? songcategory,
    String? songlyric,
    String? songnada,
    String? songduration,
    DateTime? createdAt,
    DateTime? updatedAt,
    CategoryModel? category,
    List<int>? categoryIds,
  }) {
    return SongModel(
      songid: songid ?? this.songid,
      songtitle: songtitle ?? this.songtitle,
      songsinger: songsinger ?? this.songsinger,
      songurl: songurl ?? this.songurl,
      songyoutubeurl: songyoutubeurl ?? this.songyoutubeurl,
      songvideourl: songvideourl ?? this.songvideourl,
      songyoutubeurlNot: songyoutubeurlNot ?? this.songyoutubeurlNot,
      songvideourlNot: songvideourlNot ?? this.songvideourlNot,
      songurlNot: songurlNot ?? this.songurlNot,
      songcategory: songcategory ?? this.songcategory,
      songlyric: songlyric ?? this.songlyric,
      songnada: songnada ?? this.songnada,
      songduration: songduration ?? this.songduration,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      category: category ?? this.category,
      categoryIds: categoryIds ?? this.categoryIds,
    );
  }

  factory SongModel.fromJson(Map<String, dynamic> json) {
    CategoryModel? parsedCategory;
    if (json['category'] != null && json['category'] is Map<String, dynamic>) {
      parsedCategory = CategoryModel.fromJson(
        json['category'] as Map<String, dynamic>,
      );
    }

    DateTime? parsedCreatedAt;
    if (json['created_at'] != null) {
      parsedCreatedAt = DateTime.tryParse(json['created_at'].toString());
    }

    DateTime? parsedUpdatedAt;
    if (json['updated_at'] != null) {
      parsedUpdatedAt = DateTime.tryParse(json['updated_at'].toString());
    }

    final primaryCategoryId = json['songcategory'] is int
        ? json['songcategory'] as int
        : int.tryParse(json['songcategory']?.toString() ?? '1') ?? 1;
    final parsedCategoryIds = <int>{primaryCategoryId};

    final rawCategoryIds = json['category_ids'];
    if (rawCategoryIds is List) {
      for (final value in rawCategoryIds) {
        final categoryId = value is int
            ? value
            : int.tryParse(value?.toString() ?? '');
        if (categoryId != null) parsedCategoryIds.add(categoryId);
      }
    }

    final rawCategories = json['categories'];
    if (rawCategories is List) {
      for (final value in rawCategories) {
        if (value is Map) {
          final categoryId = value['songcategoryid'] is int
              ? value['songcategoryid'] as int
              : int.tryParse(value['songcategoryid']?.toString() ?? '');
          if (categoryId != null) parsedCategoryIds.add(categoryId);
        }
      }
    }

    return SongModel(
      songid: json['songid'] is int
          ? json['songid'] as int
          : int.tryParse(json['songid']?.toString() ?? '0') ?? 0,
      songtitle: json['songtitle'] as String? ?? '',
      songsinger: json['songsinger'] as String? ?? '',
      songurl: json['songurl'] as String? ?? '',
      songyoutubeurl:
          (json['songyoutubeurl']?.toString().trim().isEmpty ?? true)
          ? null
          : json['songyoutubeurl'].toString().trim(),
      songvideourl: (json['songvideourl']?.toString().trim().isEmpty ?? true)
          ? null
          : json['songvideourl'].toString().trim(),
      songyoutubeurlNot:
          (json['songyoutubeurl_not']?.toString().trim().isEmpty ?? true)
          ? null
          : json['songyoutubeurl_not'].toString().trim(),
      songvideourlNot:
          (json['songvideourl_not']?.toString().trim().isEmpty ?? true)
          ? null
          : json['songvideourl_not'].toString().trim(),
      songurlNot: (json['songurl_not']?.toString().trim().isEmpty ?? true)
          ? null
          : json['songurl_not'].toString().trim(),
      songcategory: primaryCategoryId,
      songlyric: (json['songlyric'] ?? json['lyric']) as String?,
      songnada: json['songnada'] as String?,
      songduration: json['songduration'] as String?,
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
      category: parsedCategory,
      categoryIds: parsedCategoryIds.toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'songid': songid,
      'songtitle': songtitle,
      'songsinger': songsinger,
      'songurl': songurl,
      'songyoutubeurl': songyoutubeurl,
      'songvideourl': songvideourl,
      'songyoutubeurl_not': songyoutubeurlNot,
      'songvideourl_not': songvideourlNot,
      'songurl_not': songurlNot,
      'songcategory': songcategory,
      'category_ids': categoryIds,
      'songlyric': songlyric,
      'songnada': songnada,
      'songduration': songduration,
      if (createdAt != null) 'created_at': createdAt?.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt?.toIso8601String(),
      if (category != null) 'category': category?.toJson(),
    };
  }
}
