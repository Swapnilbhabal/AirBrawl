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

abstract class PlayerSession
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PlayerSession._({
    this.id,
    required this.token,
    required this.nickname,
    DateTime? createdAt,
    DateTime? lastSeenAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       lastSeenAt = lastSeenAt ?? DateTime.now();

  factory PlayerSession({
    int? id,
    required String token,
    required String nickname,
    DateTime? createdAt,
    DateTime? lastSeenAt,
  }) = _PlayerSessionImpl;

  factory PlayerSession.fromJson(Map<String, dynamic> jsonSerialization) {
    return PlayerSession(
      id: jsonSerialization['id'] as int?,
      token: jsonSerialization['token'] as String,
      nickname: jsonSerialization['nickname'] as String,
      createdAt: jsonSerialization['createdAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['createdAt']),
      lastSeenAt: jsonSerialization['lastSeenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastSeenAt']),
    );
  }

  static final t = PlayerSessionTable();

  static const db = PlayerSessionRepository._();

  @override
  int? id;

  String token;

  String nickname;

  DateTime createdAt;

  DateTime lastSeenAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PlayerSession]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PlayerSession copyWith({
    int? id,
    String? token,
    String? nickname,
    DateTime? createdAt,
    DateTime? lastSeenAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PlayerSession',
      if (id != null) 'id': id,
      'token': token,
      'nickname': nickname,
      'createdAt': createdAt.toJson(),
      'lastSeenAt': lastSeenAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PlayerSession',
      if (id != null) 'id': id,
      'token': token,
      'nickname': nickname,
      'createdAt': createdAt.toJson(),
      'lastSeenAt': lastSeenAt.toJson(),
    };
  }

  static PlayerSessionInclude include() {
    return PlayerSessionInclude._();
  }

  static PlayerSessionIncludeList includeList({
    _is.WhereExpressionBuilder<PlayerSessionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    PlayerSessionInclude? include,
  }) {
    return PlayerSessionIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PlayerSessionImpl extends PlayerSession {
  _PlayerSessionImpl({
    int? id,
    required String token,
    required String nickname,
    DateTime? createdAt,
    DateTime? lastSeenAt,
  }) : super._(
         id: id,
         token: token,
         nickname: nickname,
         createdAt: createdAt,
         lastSeenAt: lastSeenAt,
       );

  /// Returns a shallow copy of this [PlayerSession]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PlayerSession copyWith({
    Object? id = _Undefined,
    String? token,
    String? nickname,
    DateTime? createdAt,
    DateTime? lastSeenAt,
  }) {
    return PlayerSession(
      id: id is int? ? id : this.id,
      token: token ?? this.token,
      nickname: nickname ?? this.nickname,
      createdAt: createdAt ?? this.createdAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    );
  }
}

class PlayerSessionUpdateTable extends _is.UpdateTable<PlayerSessionTable> {
  PlayerSessionUpdateTable(super.table);

  _is.ColumnValue<String, String> token(String value) => _is.ColumnValue(
    table.token,
    value,
  );

  _is.ColumnValue<String, String> nickname(String value) => _is.ColumnValue(
    table.nickname,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(
        table.createdAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> lastSeenAt(DateTime value) =>
      _is.ColumnValue(
        table.lastSeenAt,
        value,
      );
}

class PlayerSessionTable extends _is.Table<int?> {
  PlayerSessionTable({super.tableRelation})
    : super(tableName: 'player_session') {
    updateTable = PlayerSessionUpdateTable(this);
    token = _is.ColumnString(
      'token',
      this,
    );
    nickname = _is.ColumnString(
      'nickname',
      this,
    );
    createdAt = _is.ColumnDateTime(
      'createdAt',
      this,
      hasDefault: true,
    );
    lastSeenAt = _is.ColumnDateTime(
      'lastSeenAt',
      this,
      hasDefault: true,
    );
  }

  late final PlayerSessionUpdateTable updateTable;

  late final _is.ColumnString token;

  late final _is.ColumnString nickname;

  late final _is.ColumnDateTime createdAt;

  late final _is.ColumnDateTime lastSeenAt;

  @override
  List<_is.Column> get columns => [
    id,
    token,
    nickname,
    createdAt,
    lastSeenAt,
  ];
}

class PlayerSessionInclude extends _is.IncludeObject {
  PlayerSessionInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PlayerSession.t;
}

class PlayerSessionIncludeList extends _is.IncludeList {
  PlayerSessionIncludeList._({
    _is.WhereExpressionBuilder<PlayerSessionTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PlayerSession.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PlayerSession.t;
}

class PlayerSessionRepository {
  const PlayerSessionRepository._();

  /// Returns a list of [PlayerSession]s matching the given query parameters.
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
  Future<List<PlayerSession>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlayerSessionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PlayerSession>(
      where: where?.call(PlayerSession.t),
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PlayerSession]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PlayerSession.t`.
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
  _ida.Stream<List<PlayerSession>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlayerSessionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PlayerSession>(
      where: where?.call(PlayerSession.t),
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PlayerSession] matching the given query parameters.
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
  Future<PlayerSession?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlayerSessionTable>? where,
    int? offset,
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PlayerSession>(
      where: where?.call(PlayerSession.t),
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PlayerSession] by its [id] or null if no such row exists.
  Future<PlayerSession?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PlayerSession>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PlayerSession]s in the list and returns the inserted rows.
  ///
  /// The returned [PlayerSession]s will have their `id` fields set.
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
  Future<List<PlayerSession>> insert(
    _is.DatabaseSession session,
    List<PlayerSession> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PlayerSession>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PlayerSession] and returns the inserted row.
  ///
  /// The returned [PlayerSession] will have its `id` field set.
  Future<PlayerSession> insertRow(
    _is.DatabaseSession session,
    PlayerSession row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PlayerSession>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PlayerSession]s in the list and returns the resulting rows.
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
  /// The returned [PlayerSession]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlayerSession>> upsert(
    _is.DatabaseSession session,
    List<PlayerSession> rows, {
    required _is.ColumnSelections<PlayerSessionTable> conflictColumns,
    _is.ColumnSelections<PlayerSessionTable>? updateColumns,
    _is.WhereExpressionBuilder<PlayerSessionTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PlayerSession>(
      rows,
      conflictColumns: conflictColumns(PlayerSession.t),
      updateColumns: updateColumns?.call(PlayerSession.t),
      updateWhere: updateWhere?.call(PlayerSession.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PlayerSession] and returns the resulting row.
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
  /// The returned [PlayerSession] will have its `id` field set.
  Future<PlayerSession?> upsertRow(
    _is.DatabaseSession session,
    PlayerSession row, {
    required _is.ColumnSelections<PlayerSessionTable> conflictColumns,
    _is.ColumnSelections<PlayerSessionTable>? updateColumns,
    _is.WhereExpressionBuilder<PlayerSessionTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PlayerSession>(
      row,
      conflictColumns: conflictColumns(PlayerSession.t),
      updateColumns: updateColumns?.call(PlayerSession.t),
      updateWhere: updateWhere?.call(PlayerSession.t),
      transaction: transaction,
    );
  }

  /// Updates all [PlayerSession]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlayerSession>> update(
    _is.DatabaseSession session,
    List<PlayerSession> rows, {
    _is.ColumnSelections<PlayerSessionTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PlayerSession>(
      rows,
      columns: columns?.call(PlayerSession.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PlayerSession]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PlayerSession> updateRow(
    _is.DatabaseSession session,
    PlayerSession row, {
    _is.ColumnSelections<PlayerSessionTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PlayerSession>(
      row,
      columns: columns?.call(PlayerSession.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PlayerSession] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PlayerSession?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PlayerSessionUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PlayerSession>(
      id,
      columnValues: columnValues(PlayerSession.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PlayerSession]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PlayerSession>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PlayerSessionUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PlayerSessionTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PlayerSession>(
      columnValues: columnValues(PlayerSession.t.updateTable),
      where: where(PlayerSession.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PlayerSession]s in the list and returns the deleted rows.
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
  Future<List<PlayerSession>> delete(
    _is.DatabaseSession session,
    List<PlayerSession> rows, {
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PlayerSession>(
      rows,
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PlayerSession].
  Future<PlayerSession> deleteRow(
    _is.DatabaseSession session,
    PlayerSession row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PlayerSession>(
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
  Future<List<PlayerSession>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PlayerSessionTable> where,
    _is.OrderByBuilder<PlayerSessionTable>? orderBy,
    _is.OrderByListBuilder<PlayerSessionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PlayerSession>(
      where: where(PlayerSession.t),
      orderBy: orderBy?.call(PlayerSession.t),
      orderByList: orderByList?.call(PlayerSession.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PlayerSessionTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PlayerSession>(
      where: where?.call(PlayerSession.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PlayerSession] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PlayerSessionTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PlayerSession>(
      where: where(PlayerSession.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
