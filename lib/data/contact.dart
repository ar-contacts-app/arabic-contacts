class Contact {
  final int? id;
  final String name;
  final String phone;

  /// More numbers after the main one (stored newline-separated).
  final List<String> extraPhones;

  /// Optional, empty or exactly 14 digits.
  final String nationalId;
  final String? photoPath;
  final bool favorite;
  final int createdAt;

  const Contact({
    this.id,
    required this.name,
    required this.phone,
    this.extraPhones = const [],
    this.nationalId = '',
    this.photoPath,
    this.favorite = false,
    required this.createdAt,
  });

  Contact copyWith({
    String? name,
    String? phone,
    List<String>? extraPhones,
    String? nationalId,
    String? photoPath,
    bool? favorite,
    bool clearPhoto = false,
  }) =>
      Contact(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        extraPhones: extraPhones ?? this.extraPhones,
        nationalId: nationalId ?? this.nationalId,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        favorite: favorite ?? this.favorite,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'extra_phones': extraPhones.join('\n'),
        'national_id': nationalId,
        'photo_path': photoPath,
        'favorite': favorite ? 1 : 0,
        'created_at': createdAt,
      };

  factory Contact.fromMap(Map<String, Object?> m) => Contact(
        id: m['id'] as int,
        name: m['name'] as String,
        phone: m['phone'] as String,
        extraPhones: [
          for (final s in ((m['extra_phones'] as String?) ?? '').split('\n'))
            if (s.trim().isNotEmpty) s.trim(),
        ],
        nationalId: (m['national_id'] as String?) ?? '',
        photoPath: m['photo_path'] as String?,
        favorite: (m['favorite'] as int) == 1,
        createdAt: m['created_at'] as int,
      );

  /// Main number first, then the extra ones.
  List<String> get phones => [phone, ...extraPhones];

  String get initial {
    final t = name.trim();
    return t.isEmpty ? '؟' : String.fromCharCode(t.runes.first);
  }
}
