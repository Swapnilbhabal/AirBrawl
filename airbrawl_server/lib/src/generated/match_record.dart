/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:serverpod/serverpod.dart' as _is;
import 'match_mode.dart' as _ij8p4zml;

abstract class MatchRecord
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  MatchRecord._({
    this.id,
    required this.mode,
    this.roomCode,
    required this.leftName,
    required this.rightName,
    required this.winnerSide,
    required this.damageDealt,
    required this.damageTaken,
    required this.maxChargeLevel,
    required this.superMovesLanded,
    required this.roundsWon,
    required this.roundsLost,
    required this.durationSeconds,
    required this.score,
    required this.playerToken,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory MatchRecord({
    int? id,
    required _ij8p4zml.MatchMode mode,
    String? roomCode,
    required String leftName,
    required String rightName,
    required String winnerSide,
    required double damageDealt,
    required double damageTaken,
    required double maxChargeLevel,
    required int superMovesLanded,
    required int roundsWon,
    required int roundsLost,
    required int durationSeconds,
    required int score,
    required String playerToken,
    DateTime? createdAt,
  }) = _MatchRecordImpl;

  factory MatchRecord.fromJson(Map<String, dynamic> jsonSerialization) {
    return MatchRecord(
      id: jsonSerialization['id'] as int?,
      mode: _ij8p4zml.MatchMode.fromJson((jsonSerialization['mode'] as String)),
      roomCode: jsonSerialization['roomCode'] as String?,
      leftName: jsonSerialization['leftName'] as String,
      rightName: jsonSerialization['rightName'] as String,
      winnerSide: jsonSerialization['winnerSide'] as String,
      damageDealt: (jsonSerialization['damageDealt'] as num).toDouble(),
      damageTaken: (jsonSerialization['damageTaken'] as num).toDouble(),
      maxChargeLevel: (jsonSerialization['maxChargeLevel'] as num).toDouble(),
      superMovesLanded: jsonSerialization['superMovesLanded'] as int,
      roundsWon: jsonSerialization['roundsWon'] as int,
      roundsLost: jsonSerialization['roundsLost'] as int,
      durationSeconds: jsonSerialization['durationSeconds'] as int,
      score: jsonSerialization['score'] as int,
      playerToken: jsonSerialization['playerToken'] as String,
      createdAt: jsonSerialization['createdAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['createdAt']),
    );
  }

  static final t = MatchRecordTable();

  static const db = MatchRecordRepository._();

  @override
  int? id;

  _ij8p4zml.MatchMode mode;

  String? roomCode;

  String leftName;

  String rightName;

  String winnerSide;

  double damageDealt;

  double damageTaken;

  double maxChargeLevel;

  int superMovesLanded;

  int roundsWon;

  int roundsLost;

  int durationSeconds;

  int score;

  String playerToken;

  DateTime createdAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [MatchRecord]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  MatchRecord copyWith({
    int? id,
    _ij8p4zml.MatchMode? mode,
    String? roomCode,
    String? leftName,
    String? rightName,
    String? winnerSide,
    double? damageDealt,
    double? damageTaken,
    double? maxChargeLevel,
    int? superMovesLanded,
    int? roundsWon,
    int? roundsLost,
    int? durationSeconds,
    int? score,
    String? playerToken,
    DateTime? createdAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MatchRecord',
      if (id != null) 'id': id,
      'mode': mode.toJson(),
      if (roomCode != null) 'roomCode': roomCode,
      'leftName': leftName,
      'rightName': rightName,
      'winnerSide': winnerSide,
      'damageDealt': damageDealt,
      'damageTaken': damageTaken,
      'maxChargeLevel': maxChargeLevel,
      'superMovesLanded': superMovesLanded,
      'roundsWon': roundsWon,
      'roundsLost': roundsLost,
      'durationSeconds': durationSeconds,
      'score': score,
      'playerToken': playerToken,
      'createdAt': createdAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MatchRecord',
      if (id != null) 'id': id,
      'mode': mode.toJson(),
      if (roomCode != null) 'roomCode': roomCode,
      'leftName': leftName,
      'rightName': rightName,
      'winnerSide': winnerSide,
      'damageDealt': damageDealt,
      'damageTaken': damageTaken,
      'maxChargeLevel': maxChargeLevel,
      'superMovesLanded': superMovesLanded,
      'roundsWon': roundsWon,
      'roundsLost': roundsLost,
      'durationSeconds': durationSeconds,
      'score': score,
      'playerToken': playerToken,
      'createdAt': createdAt.toJson(),
    };
  }

  static MatchRecordInclude include() {
    return MatchRecordInclude._();
  }

  static MatchRecordIncludeList includeList({
    _is.WhereExpressionBuilder<MatchRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    MatchRecordInclude? include,
  }) {
    return MatchRecordIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MatchRecordImpl extends MatchRecord {
  _MatchRecordImpl({
    int? id,
    required _ij8p4zml.MatchMode mode,
    String? roomCode,
    required String leftName,
    required String rightName,
    required String winnerSide,
    required double damageDealt,
    required double damageTaken,
    required double maxChargeLevel,
    required int superMovesLanded,
    required int roundsWon,
    required int roundsLost,
    required int durationSeconds,
    required int score,
    required String playerToken,
    DateTime? createdAt,
  }) : super._(
         id: id,
         mode: mode,
         roomCode: roomCode,
         leftName: leftName,
         rightName: rightName,
         winnerSide: winnerSide,
         damageDealt: damageDealt,
         damageTaken: damageTaken,
         maxChargeLevel: maxChargeLevel,
         superMovesLanded: superMovesLanded,
         roundsWon: roundsWon,
         roundsLost: roundsLost,
         durationSeconds: durationSeconds,
         score: score,
         playerToken: playerToken,
         createdAt: createdAt,
       );

  /// Returns a shallow copy of this [MatchRecord]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  MatchRecord copyWith({
    Object? id = _Undefined,
    _ij8p4zml.MatchMode? mode,
    Object? roomCode = _Undefined,
    String? leftName,
    String? rightName,
    String? winnerSide,
    double? damageDealt,
    double? damageTaken,
    double? maxChargeLevel,
    int? superMovesLanded,
    int? roundsWon,
    int? roundsLost,
    int? durationSeconds,
    int? score,
    String? playerToken,
    DateTime? createdAt,
  }) {
    return MatchRecord(
      id: id is int? ? id : this.id,
      mode: mode ?? this.mode,
      roomCode: roomCode is String? ? roomCode : this.roomCode,
      leftName: leftName ?? this.leftName,
      rightName: rightName ?? this.rightName,
      winnerSide: winnerSide ?? this.winnerSide,
      damageDealt: damageDealt ?? this.damageDealt,
      damageTaken: damageTaken ?? this.damageTaken,
      maxChargeLevel: maxChargeLevel ?? this.maxChargeLevel,
      superMovesLanded: superMovesLanded ?? this.superMovesLanded,
      roundsWon: roundsWon ?? this.roundsWon,
      roundsLost: roundsLost ?? this.roundsLost,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      score: score ?? this.score,
      playerToken: playerToken ?? this.playerToken,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class MatchRecordUpdateTable extends _is.UpdateTable<MatchRecordTable> {
  MatchRecordUpdateTable(super.table);

  _is.ColumnValue<_ij8p4zml.MatchMode, _ij8p4zml.MatchMode> mode(
    _ij8p4zml.MatchMode value,
  ) => _is.ColumnValue(
    table.mode,
    value,
  );

  _is.ColumnValue<String, String> roomCode(String? value) => _is.ColumnValue(
    table.roomCode,
    value,
  );

  _is.ColumnValue<String, String> leftName(String value) => _is.ColumnValue(
    table.leftName,
    value,
  );

  _is.ColumnValue<String, String> rightName(String value) => _is.ColumnValue(
    table.rightName,
    value,
  );

  _is.ColumnValue<String, String> winnerSide(String value) => _is.ColumnValue(
    table.winnerSide,
    value,
  );

  _is.ColumnValue<double, double> damageDealt(double value) => _is.ColumnValue(
    table.damageDealt,
    value,
  );

  _is.ColumnValue<double, double> damageTaken(double value) => _is.ColumnValue(
    table.damageTaken,
    value,
  );

  _is.ColumnValue<double, double> maxChargeLevel(double value) =>
      _is.ColumnValue(
        table.maxChargeLevel,
        value,
      );

  _is.ColumnValue<int, int> superMovesLanded(int value) => _is.ColumnValue(
    table.superMovesLanded,
    value,
  );

  _is.ColumnValue<int, int> roundsWon(int value) => _is.ColumnValue(
    table.roundsWon,
    value,
  );

  _is.ColumnValue<int, int> roundsLost(int value) => _is.ColumnValue(
    table.roundsLost,
    value,
  );

  _is.ColumnValue<int, int> durationSeconds(int value) => _is.ColumnValue(
    table.durationSeconds,
    value,
  );

  _is.ColumnValue<int, int> score(int value) => _is.ColumnValue(
    table.score,
    value,
  );

  _is.ColumnValue<String, String> playerToken(String value) => _is.ColumnValue(
    table.playerToken,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );
}

class MatchRecordTable extends _is.Table<int?> {
  MatchRecordTable({super.tableRelation}) : super(tableName: 'match_record') {
    updateTable = MatchRecordUpdateTable(this);
    mode = _is.ColumnEnum(
      'mode',
      this,
      _is.EnumSerialization.byName,
    );
    roomCode = _is.ColumnString(
      'roomCode',
      this,
    );
    leftName = _is.ColumnString(
      'leftName',
      this,
    );
    rightName = _is.ColumnString(
      'rightName',
      this,
    );
    winnerSide = _is.ColumnString(
      'winnerSide',
      this,
    );
    damageDealt = _is.ColumnDouble(
      'damageDealt',
      this,
    );
    damageTaken = _is.ColumnDouble(
      'damageTaken',
      this,
    );
    maxChargeLevel = _is.ColumnDouble(
      'maxChargeLevel',
      this,
    );
    superMovesLanded = _is.ColumnInt(
      'superMovesLanded',
      this,
    );
    roundsWon = _is.ColumnInt(
      'roundsWon',
      this,
    );
    roundsLost = _is.ColumnInt(
      'roundsLost',
      this,
    );
    durationSeconds = _is.ColumnInt(
      'durationSeconds',
      this,
    );
    score = _is.ColumnInt(
      'score',
      this,
    );
    playerToken = _is.ColumnString(
      'playerToken',
      this,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
      hasDefault: true,
    );
  }

  late final MatchRecordUpdateTable updateTable;

  late final _is.ColumnEnum<_ij8p4zml.MatchMode> mode;

  late final _is.ColumnString roomCode;

  late final _is.ColumnString leftName;

  late final _is.ColumnString rightName;

  late final _is.ColumnString winnerSide;

  late final _is.ColumnDouble damageDealt;

  late final _is.ColumnDouble damageTaken;

  late final _is.ColumnDouble maxChargeLevel;

  late final _is.ColumnInt superMovesLanded;

  late final _is.ColumnInt roundsWon;

  late final _is.ColumnInt roundsLost;

  late final _is.ColumnInt durationSeconds;

  late final _is.ColumnInt score;

  late final _is.ColumnString playerToken;

  late final _is.ColumnDateTime createdAt;

  @override
  List<_is.Column> get columns => [
    id,
    mode,
    roomCode,
    leftName,
    rightName,
    winnerSide,
    damageDealt,
    damageTaken,
    maxChargeLevel,
    superMovesLanded,
    roundsWon,
    roundsLost,
    durationSeconds,
    score,
    playerToken,
    createdAt,
  ];
}

class MatchRecordInclude extends _is.IncludeObject {
  MatchRecordInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => MatchRecord.t;
}

class MatchRecordIncludeList extends _is.IncludeList {
  MatchRecordIncludeList._({
    _is.WhereExpressionBuilder<MatchRecordTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(MatchRecord.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => MatchRecord.t;
}

class MatchRecordRepository {
  const MatchRecordRepository._();

  /// Returns a list of [MatchRecord]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<MatchRecord>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MatchRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<MatchRecord>(
      where: where?.call(MatchRecord.t),
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [MatchRecord]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `MatchRecord.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<MatchRecord>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MatchRecordTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<MatchRecord>(
      where: where?.call(MatchRecord.t),
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [MatchRecord] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<MatchRecord?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MatchRecordTable>? where,
    int? offset,
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<MatchRecord>(
      where: where?.call(MatchRecord.t),
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [MatchRecord] by its [id] or null if no such row exists.
  Future<MatchRecord?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<MatchRecord>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [MatchRecord]s in the list and returns the inserted rows.
  ///
  /// The returned [MatchRecord]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MatchRecord>> insert(
    _is.DatabaseSession session,
    List<MatchRecord> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<MatchRecord>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [MatchRecord] and returns the inserted row.
  ///
  /// The returned [MatchRecord] will have its `id` field set.
  Future<MatchRecord> insertRow(
    _is.DatabaseSession session,
    MatchRecord row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<MatchRecord>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [MatchRecord]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [MatchRecord]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MatchRecord>> upsert(
    _is.DatabaseSession session,
    List<MatchRecord> rows, {
    required _is.ColumnSelections<MatchRecordTable> conflictColumns,
    _is.ColumnSelections<MatchRecordTable>? updateColumns,
    _is.WhereExpressionBuilder<MatchRecordTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<MatchRecord>(
      rows,
      conflictColumns: conflictColumns(MatchRecord.t),
      updateColumns: updateColumns?.call(MatchRecord.t),
      updateWhere: updateWhere?.call(MatchRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [MatchRecord] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [MatchRecord] will have its `id` field set.
  Future<MatchRecord?> upsertRow(
    _is.DatabaseSession session,
    MatchRecord row, {
    required _is.ColumnSelections<MatchRecordTable> conflictColumns,
    _is.ColumnSelections<MatchRecordTable>? updateColumns,
    _is.WhereExpressionBuilder<MatchRecordTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<MatchRecord>(
      row,
      conflictColumns: conflictColumns(MatchRecord.t),
      updateColumns: updateColumns?.call(MatchRecord.t),
      updateWhere: updateWhere?.call(MatchRecord.t),
      transaction: transaction,
    );
  }

  /// Updates all [MatchRecord]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MatchRecord>> update(
    _is.DatabaseSession session,
    List<MatchRecord> rows, {
    _is.ColumnSelections<MatchRecordTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<MatchRecord>(
      rows,
      columns: columns?.call(MatchRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [MatchRecord]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<MatchRecord> updateRow(
    _is.DatabaseSession session,
    MatchRecord row, {
    _is.ColumnSelections<MatchRecordTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<MatchRecord>(
      row,
      columns: columns?.call(MatchRecord.t),
      transaction: transaction,
    );
  }

  /// Updates a single [MatchRecord] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<MatchRecord?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<MatchRecordUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<MatchRecord>(
      id,
      columnValues: columnValues(MatchRecord.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [MatchRecord]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MatchRecord>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<MatchRecordUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<MatchRecordTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<MatchRecord>(
      columnValues: columnValues(MatchRecord.t.updateTable),
      where: where(MatchRecord.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [MatchRecord]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MatchRecord>> delete(
    _is.DatabaseSession session,
    List<MatchRecord> rows, {
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<MatchRecord>(
      rows,
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [MatchRecord].
  Future<MatchRecord> deleteRow(
    _is.DatabaseSession session,
    MatchRecord row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<MatchRecord>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MatchRecord>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MatchRecordTable> where,
    _is.OrderByBuilder<MatchRecordTable>? orderBy,
    _is.OrderByListBuilder<MatchRecordTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<MatchRecord>(
      where: where(MatchRecord.t),
      orderBy: orderBy?.call(MatchRecord.t),
      orderByList: orderByList?.call(MatchRecord.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MatchRecordTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<MatchRecord>(
      where: where?.call(MatchRecord.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [MatchRecord] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MatchRecordTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<MatchRecord>(
      where: where(MatchRecord.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
