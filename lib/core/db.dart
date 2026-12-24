import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Local-first SQLite store for every Taskies domain (settings, facts, history,
/// reminders, alarms, tier lists, kitchen). No cloud, no account.
class AppDatabase {
  Database? _db;

  Future<void> open() async {
    if (_db != null) return;
    final path = p.join(await getDatabasesPath(), 'taskies.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)
        ''');
        await db.execute('''
          CREATE TABLE facts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            text TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            character TEXT NOT NULL,
            role TEXT NOT NULL,
            text TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE reminders (
            id TEXT PRIMARY KEY,
            due_at INTEGER NOT NULL,
            text TEXT NOT NULL,
            done INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE alarms (
            id TEXT PRIMARY KEY,
            hour INTEGER NOT NULL,
            minute INTEGER NOT NULL,
            days INTEGER NOT NULL,
            label TEXT NOT NULL,
            enabled INTEGER NOT NULL DEFAULT 1
          )
        ''');
        await db.execute('''
          CREATE TABLE tier_lists (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            items TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE kitchen_items (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            low INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
    );
  }

  Database get _d {
    final db = _db;
    if (db == null) {
      throw StateError('AppDatabase.open() was not called');
    }
    return db;
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // ---------------- Settings ----------------
  Future<AppSettings> loadSettings() async {
    final rows = await _d.query('settings', where: 'key = ?', whereArgs: ['app']);
    if (rows.isEmpty) return AppSettings();
    try {
      return AppSettings.decode(rows.first['value'] as String);
    } catch (_) {
      return AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _d.insert(
      'settings',
      {'key': 'app', 'value': settings.encode()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------------- Facts ----------------
  Future<List<Fact>> listFacts() async {
    final rows = await _d.query('facts', orderBy: 'created_at ASC');
    return [
      for (final r in rows)
        Fact(
          id: r['id'] as int?,
          text: r['text'] as String,
          createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        )
    ];
  }

  Future<bool> addFact(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty) return false;
    final lower = text.toLowerCase();
    final existing = await _d.query('facts');
    for (final r in existing) {
      if ((r['text'] as String).toLowerCase() == lower) return false;
    }
    await _d.insert('facts', {
      'text': text,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    return true;
  }

  Future<int> forgetFacts(String query) async {
    final q = '%${query.trim().toLowerCase()}%';
    return _d.delete('facts', where: 'LOWER(text) LIKE ?', whereArgs: [q]);
  }

  Future<void> deleteFact(int id) async {
    await _d.delete('facts', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- Messages ----------------
  Future<List<ChatMessage>> loadMessages(String character, {int limit = 60}) async {
    final rows = await _d.query(
      'messages',
      where: 'character = ?',
      whereArgs: [character],
      orderBy: 'id DESC',
      limit: limit,
    );
    final list = [
      for (final r in rows.reversed)
        ChatMessage(
          role: r['role'] as String,
          text: r['text'] as String,
          createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        )
    ];
    return list;
  }

  Future<void> addMessage(String character, ChatMessage message) async {
    await _d.insert('messages', {
      'character': character,
      'role': message.role,
      'text': message.text,
      'created_at': message.createdAt.millisecondsSinceEpoch,
    });
    // Keep only the newest 60 messages per character.
    await _d.execute('''
      DELETE FROM messages WHERE character = ? AND id NOT IN (
        SELECT id FROM messages WHERE character = ? ORDER BY id DESC LIMIT 60
      )
    ''', [character, character]);
  }

  Future<void> clearMessages(String character) async {
    await _d.delete('messages', where: 'character = ?', whereArgs: [character]);
  }

  // ---------------- Reminders ----------------
  Future<List<Reminder>> listReminders() async {
    final rows = await _d.query('reminders', orderBy: 'due_at ASC');
    return [
      for (final r in rows)
        Reminder(
          id: r['id'] as String,
          dueAt: DateTime.fromMillisecondsSinceEpoch(r['due_at'] as int),
          text: r['text'] as String,
          done: (r['done'] as int) == 1,
        )
    ];
  }

  Future<void> saveReminder(Reminder reminder) async {
    await _d.insert(
      'reminders',
      {
        'id': reminder.id,
        'due_at': reminder.dueAt.millisecondsSinceEpoch,
        'text': reminder.text,
        'done': reminder.done ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteReminder(String id) async {
    await _d.delete('reminders', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- Alarms ----------------
  Future<List<Alarm>> listAlarms() async {
    final rows = await _d.query('alarms', orderBy: 'hour ASC, minute ASC');
    return [
      for (final r in rows)
        Alarm(
          id: r['id'] as String,
          hour: r['hour'] as int,
          minute: r['minute'] as int,
          daysMask: r['days'] as int,
          label: r['label'] as String,
          enabled: (r['enabled'] as int) == 1,
        )
    ];
  }

  Future<void> saveAlarm(Alarm alarm) async {
    await _d.insert(
      'alarms',
      {
        'id': alarm.id,
        'hour': alarm.hour,
        'minute': alarm.minute,
        'days': alarm.daysMask,
        'label': alarm.label,
        'enabled': alarm.enabled ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteAlarm(String id) async {
    await _d.delete('alarms', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- Tier lists ----------------
  Future<List<TierList>> listTierLists() async {
    final rows = await _d.query('tier_lists', orderBy: 'updated_at DESC');
    return [
      for (final r in rows)
        TierList(
          id: r['id'] as String,
          title: r['title'] as String,
          items: TierList.decodeItems(r['items'] as String),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at'] as int),
        )
    ];
  }

  Future<void> saveTierList(TierList list) async {
    await _d.insert(
      'tier_lists',
      {
        'id': list.id,
        'title': list.title,
        'items': list.encodeItems(),
        'updated_at': list.updatedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTierList(String id) async {
    await _d.delete('tier_lists', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- Kitchen ----------------
  Future<List<KitchenItem>> listKitchenItems() async {
    final rows = await _d.query('kitchen_items', orderBy: 'name COLLATE NOCASE ASC');
    return [
      for (final r in rows)
        KitchenItem(
          id: r['id'] as String,
          name: r['name'] as String,
          low: (r['low'] as int) == 1,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at'] as int),
        )
    ];
  }

  Future<void> saveKitchenItem(KitchenItem item) async {
    await _d.insert(
      'kitchen_items',
      {
        'id': item.id,
        'name': item.name,
        'low': item.low ? 1 : 0,
        'updated_at': item.updatedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteKitchenItem(String id) async {
    await _d.delete('kitchen_items', where: 'id = ?', whereArgs: [id]);
  }
}
