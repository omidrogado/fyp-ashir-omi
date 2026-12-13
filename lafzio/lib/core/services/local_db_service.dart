import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../features/call/models/call_record.dart';
import '../../features/chats/models/chat_preview.dart';
import '../../features/conversation/models/message.dart';

/// Local SQLite cache for offline chat history and call logs (SRDS LFR-006, LFR-015).
class LocalDbService {
  LocalDbService._();
  static final LocalDbService instance = LocalDbService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dbPath, 'lafzio_local.db'),
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE chats (
            chat_id TEXT PRIMARY KEY,
            peer_id TEXT NOT NULL,
            peer_name TEXT NOT NULL,
            peer_username TEXT NOT NULL DEFAULT '',
            last_message TEXT NOT NULL DEFAULT '',
            updated_at INTEGER NOT NULL,
            unread_count INTEGER NOT NULL DEFAULT 0,
            palette_index INTEGER NOT NULL DEFAULT 0,
            peer_avatar_url TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE messages (
            id TEXT PRIMARY KEY,
            chat_id TEXT NOT NULL,
            sender_id TEXT NOT NULL,
            text TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            status TEXT NOT NULL DEFAULT 'sent',
            read_at INTEGER
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_messages_chat ON messages(chat_id, created_at)',
        );
        await db.execute('''
          CREATE TABLE calls (
            id TEXT PRIMARY KEY,
            peer_id TEXT NOT NULL,
            peer_name TEXT NOT NULL,
            direction TEXT NOT NULL,
            started_at INTEGER NOT NULL,
            duration_secs INTEGER NOT NULL DEFAULT 0,
            palette_index INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE messages ADD COLUMN read_at INTEGER');
        }
        if (oldVersion < 3) {
          await db
              .execute('ALTER TABLE chats ADD COLUMN peer_avatar_url TEXT');
        }
      },
    );
    return _db!;
  }

  Future<List<ChatPreview>> getChats() async {
    final db = await database;
    final rows = await db.query('chats', orderBy: 'updated_at DESC');
    return rows.map(ChatPreview.fromMap).toList();
  }

  Future<String?> getPeerAvatarUrl(String peerId) async {
    if (peerId.isEmpty) return null;
    final db = await database;
    final rows = await db.query(
      'chats',
      columns: ['peer_avatar_url'],
      where: 'peer_id = ?',
      whereArgs: [peerId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final url = rows.first['peer_avatar_url'] as String?;
    return (url == null || url.isEmpty) ? null : url;
  }

  Future<void> upsertChat(ChatPreview chat) async {
    final db = await database;
    await db.insert(
      'chats',
      chat.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> clearUnread(String chatId) async {
    final db = await database;
    await db.update(
      'chats',
      {'unread_count': 0},
      where: 'chat_id = ?',
      whereArgs: [chatId],
    );
  }

  Future<List<ChatMessage>> getMessages(String chatId) async {
    final db = await database;
    final rows = await db.query(
      'messages',
      where: 'chat_id = ?',
      whereArgs: [chatId],
      orderBy: 'created_at ASC',
    );
    return rows.map(ChatMessage.fromMap).toList();
  }

  Future<void> upsertMessage(ChatMessage msg) async {
    final db = await database;
    await db.insert(
      'messages',
      msg.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<CallRecord>> getCalls() async {
    final db = await database;
    final rows = await db.query('calls', orderBy: 'started_at DESC');
    return rows.map(CallRecord.fromMap).toList();
  }

  Future<void> insertCall(CallRecord record) async {
    final db = await database;
    await db.insert(
      'calls',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
