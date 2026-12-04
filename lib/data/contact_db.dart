import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'contact.dart';

/// Local-only storage (SQLite on the device). No network access.
class ContactDb {
  ContactDb._();
  static final ContactDb instance = ContactDb._();
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'contacts.db');
    _db = await openDatabase(path, version: 2, onUpgrade: (db, o, n) async {
      // v1 -> v2: the old single number stays in `phone`; the new columns
      // start empty, so nothing existing changes.
      if (o < 2) {
        await db.execute(
            "ALTER TABLE contacts ADD COLUMN extra_phones TEXT NOT NULL DEFAULT ''");
        await db.execute(
            "ALTER TABLE contacts ADD COLUMN national_id TEXT NOT NULL DEFAULT ''");
      }
    }, onCreate: (db, _) {
      return db.execute('''CREATE TABLE contacts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        extra_phones TEXT NOT NULL DEFAULT '',
        national_id TEXT NOT NULL DEFAULT '',
        photo_path TEXT,
        favorite INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL)''');
    });
    return _db!;
  }

  Future<List<Contact>> all() async {
    final db = await _database;
    final rows = await db.query('contacts');
    return rows.map(Contact.fromMap).toList();
  }

  /// Returns the new row id so the caller can add the contact to the list it
  /// already has instead of reloading the whole table.
  Future<int> insert(Contact c) async =>
      (await _database).insert('contacts', c.toMap());

  Future<void> update(Contact c) async => (await _database).update(
        'contacts',
        c.toMap(),
        where: 'id = ?',
        whereArgs: [c.id],
      );

  Future<void> setFavorite(int id, bool fav) async => (await _database)
      .update('contacts', {'favorite': fav ? 1 : 0}, where: 'id = ?', whereArgs: [id]);

  Future<void> delete(int id) async =>
      (await _database).delete('contacts', where: 'id = ?', whereArgs: [id]);
}
