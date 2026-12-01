class Contact {
  final int? id;
  final String name;
  final String phone;
  final String? photoPath;
  final bool favorite;
  final int createdAt;

  const Contact({
    this.id,
    required this.name,
    required this.phone,
    this.photoPath,
    this.favorite = false,
    required this.createdAt,
  });

  Contact copyWith({
    String? name,
    String? phone,
    String? photoPath,
    bool? favorite,
    bool clearPhoto = false,
  }) =>
      Contact(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        favorite: favorite ?? this.favorite,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'photo_path': photoPath,
        'favorite': favorite ? 1 : 0,
        'created_at': createdAt,
      };

  factory Contact.fromMap(Map<String, Object?> m) => Contact(
        id: m['id'] as int,
        name: m['name'] as String,
        phone: m['phone'] as String,
        photoPath: m['photo_path'] as String?,
        favorite: (m['favorite'] as int) == 1,
        createdAt: m['created_at'] as int,
      );

  String get initial {
    final t = name.trim();
    return t.isEmpty ? '؟' : String.fromCharCode(t.runes.first);
  }
}
