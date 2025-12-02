//import 'package:sqflite/sqflite.dart';
//import 'package:path/path.dart';
/*import '../models/location_request.dart';
import '../models/location_response.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('findmyfriends.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // Location Requests table (incoming requests to respond to)
    await db.execute('''
      CREATE TABLE location_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phoneNumber TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        isResponded INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Location Responses table (location history from friends)
    await db.execute('''
      CREATE TABLE location_responses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phoneNumber TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');
  }

  // Location Requests CRUD
  Future<int> insertLocationRequest(LocationRequest request) async {
    final db = await database;
    return await db.insert('location_requests', request.toMap());
  }

  Future<List<LocationRequest>> getAllLocationRequests() async {
    final db = await database;
    final maps = await db.query(
      'location_requests',
      orderBy: 'timestamp DESC',
    );
    return maps.map((map) => LocationRequest.fromMap(map)).toList();
  }

  Future<List<LocationRequest>> getPendingLocationRequests() async {
    final db = await database;
    final maps = await db.query(
      'location_requests',
      where: 'isResponded = ?',
      whereArgs: [0],
      orderBy: 'timestamp DESC',
    );
    return maps.map((map) => LocationRequest.fromMap(map)).toList();
  }

  Future<int> markRequestAsResponded(int id) async {
    final db = await database;
    return await db.update(
      'location_requests',
      {'isResponded': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteLocationRequest(int id) async {
    final db = await database;
    return await db.delete(
      'location_requests',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Location Responses CRUD
  Future<int> insertLocationResponse(LocationResponse response) async {
    final db = await database;
    return await db.insert('location_responses', response.toMap());
  }

  Future<List<LocationResponse>> getAllLocationResponses() async {
    final db = await database;
    final maps = await db.query(
      'location_responses',
      orderBy: 'timestamp DESC',
    );
    return maps.map((map) => LocationResponse.fromMap(map)).toList();
  }

  Future<int> deleteLocationResponse(int id) async {
    final db = await database;
    return await db.delete(
      'location_responses',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Clear all data
  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('location_requests');
    await db.delete('location_responses');
  }

  Future close() async {
    final db = await database;
    db.close();
  }
}
*/