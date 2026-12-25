/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:airbrawl_server/src/generated/leaderboard_entry.dart'
    as _itqmzmr1;
import 'package:airbrawl_server/src/generated/match_record.dart' as _iud8obap;
import 'package:serverpod/protocol.dart' as _isp;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_auth_core_server/serverpod_auth_core_server.dart'
    as _iacs;
import 'package:serverpod_auth_idp_server/serverpod_auth_idp_server.dart'
    as _iais;
import 'api_exception.dart' as _iozummgq;
import 'greetings/greeting.dart' as _izw8z7ou;
import 'leaderboard_entry.dart' as _ikawkn1p;
import 'match_draft.dart' as _ip4vcwcp;
import 'match_mode.dart' as _ij8p4zml;
import 'match_record.dart' as _ij1r3zzk;
import 'participant_role.dart' as _i5kza8cj;
import 'player_session.dart' as _ini29puk;
import 'room.dart' as _ieflxecy;
import 'room_message.dart' as _i2z40emo;
import 'room_message_type.dart' as _inti1om7;
import 'room_participant.dart' as _iw8zamkd;
import 'room_snapshot.dart' as _idho5v64;
import 'room_state.dart' as _i1uzd9w7;
import 'supported_side.dart' as _i9nnz3ii;
export 'api_exception.dart';
export 'greetings/greeting.dart';
export 'leaderboard_entry.dart';
export 'match_draft.dart';
export 'match_mode.dart';
export 'match_record.dart';
export 'participant_role.dart';
export 'player_session.dart';
export 'room.dart';
export 'room_message.dart';
export 'room_message_type.dart';
export 'room_participant.dart';
export 'room_snapshot.dart';
export 'room_state.dart';
export 'supported_side.dart';

class Protocol extends _is.DatabaseSerializationManager
    implements _is.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._().._registerHostProtocols();

  @override
  _is.ProtocolDeserialization get deserializationMetadata =>
      _is.ProtocolDeserialization.cached(
        this,
        types: const [
          _is.getType<_iozummgq.ApiException>,
          _is.getType<_izw8z7ou.Greeting>,
          _is.getType<_ikawkn1p.LeaderboardEntry>,
          _is.getType<_ip4vcwcp.MatchDraft>,
          _is.getType<_ij8p4zml.MatchMode>,
          _is.getType<_ij1r3zzk.MatchRecord>,
          _is.getType<_i5kza8cj.ParticipantRole>,
          _is.getType<_ini29puk.PlayerSession>,
          _is.getType<_ieflxecy.Room>,
          _is.getType<_i2z40emo.RoomMessage>,
          _is.getType<_inti1om7.RoomMessageType>,
          _is.getType<_iw8zamkd.RoomParticipant>,
          _is.getType<_idho5v64.RoomSnapshot>,
          _is.getType<_i1uzd9w7.RoomState>,
          _is.getType<_i9nnz3ii.SupportedSide>,
          _is.getType<_iozummgq.ApiException?>,
          _is.getType<_izw8z7ou.Greeting?>,
          _is.getType<_ikawkn1p.LeaderboardEntry?>,
          _is.getType<_ip4vcwcp.MatchDraft?>,
          _is.getType<_ij8p4zml.MatchMode?>,
          _is.getType<_ij1r3zzk.MatchRecord?>,
          _is.getType<_i5kza8cj.ParticipantRole?>,
          _is.getType<_ini29puk.PlayerSession?>,
          _is.getType<_ieflxecy.Room?>,
          _is.getType<_i2z40emo.RoomMessage?>,
          _is.getType<_inti1om7.RoomMessageType?>,
          _is.getType<_iw8zamkd.RoomParticipant?>,
          _is.getType<_idho5v64.RoomSnapshot?>,
          _is.getType<_i1uzd9w7.RoomState?>,
          _is.getType<_i9nnz3ii.SupportedSide?>,
          _is.getType<List<_iw8zamkd.RoomParticipant>>,
          _is.getType<List<_itqmzmr1.LeaderboardEntry>>,
          _is.getType<List<_iud8obap.MatchRecord>>,
        ],
        modules: const [
          _iais.Protocol.new,
          _iacs.Protocol.new,
          _isp.Protocol.new,
        ],
        classNames: const [
          'ApiException',
          'Greeting',
          'LeaderboardEntry',
          'MatchDraft',
          'MatchMode',
          'MatchRecord',
          'ParticipantRole',
          'PlayerSession',
          'Room',
          'RoomMessage',
          'RoomMessageType',
          'RoomParticipant',
          'RoomSnapshot',
          'RoomState',
          'SupportedSide',
        ],
      );

  static List<_isp.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._iais.Protocol().getOwnTableDefinitions(),
    ..._iacs.Protocol().getOwnTableDefinitions(),
    ..._isp.Protocol.targetTableDefinitions,
  ];

  static List<_isp.TableDefinition> get _ownTableDefinitions => [
    _isp.TableDefinition(
      name: 'match_record',
      dartName: 'MatchRecord',
      schema: 'public',
      module: 'airbrawl',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'mode',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:MatchMode',
        ),
        _isp.ColumnDefinition(
          name: 'roomCode',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'leftName',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'rightName',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'winnerSide',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'damageDealt',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: false,
          dartType: 'double',
        ),
        _isp.ColumnDefinition(
          name: 'damageTaken',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: false,
          dartType: 'double',
        ),
        _isp.ColumnDefinition(
          name: 'maxChargeLevel',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: false,
          dartType: 'double',
        ),
        _isp.ColumnDefinition(
          name: 'superMovesLanded',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'roundsWon',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'roundsLost',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'durationSeconds',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'score',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'playerToken',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'match_record_score_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'score',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'match_record_token_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'playerToken',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'player_session',
      dartName: 'PlayerSession',
      schema: 'public',
      module: 'airbrawl',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'token',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'nickname',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
        _isp.ColumnDefinition(
          name: 'lastSeenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'player_session__token__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'token',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'room',
      dartName: 'Room',
      schema: 'public',
      module: 'airbrawl',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'code',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'state',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:RoomState',
        ),
        _isp.ColumnDefinition(
          name: 'hostToken',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
        _isp.ColumnDefinition(
          name: 'updatedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'room__code__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'code',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'room_participant',
      dartName: 'RoomParticipant',
      schema: 'public',
      module: 'airbrawl',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'roomId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'playerToken',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'nickname',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'role',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:ParticipantRole',
        ),
        _isp.ColumnDefinition(
          name: 'supportedSide',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SupportedSide',
        ),
        _isp.ColumnDefinition(
          name: 'isReady',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'joinedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
        _isp.ColumnDefinition(
          name: 'lastSeenAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
          columnDefault: 'now',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'room_participant_fk_0',
          columns: ['roomId'],
          referenceTable: 'room',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'room_participant_room_token_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'roomId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'playerToken',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
  ];

  static String? getClassNameFromObjectJson(dynamic data) =>
      _is.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _is.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _is.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _iozummgq.ApiException) {
      return _iozummgq.ApiException.fromJson(data) as T;
    }
    if (t == _izw8z7ou.Greeting) {
      return _izw8z7ou.Greeting.fromJson(data) as T;
    }
    if (t == _ikawkn1p.LeaderboardEntry) {
      return _ikawkn1p.LeaderboardEntry.fromJson(data) as T;
    }
    if (t == _ip4vcwcp.MatchDraft) {
      return _ip4vcwcp.MatchDraft.fromJson(data) as T;
    }
    if (t == _ij8p4zml.MatchMode) {
      return _ij8p4zml.MatchMode.fromJson(data) as T;
    }
    if (t == _ij1r3zzk.MatchRecord) {
      return _ij1r3zzk.MatchRecord.fromJson(data) as T;
    }
    if (t == _i5kza8cj.ParticipantRole) {
      return _i5kza8cj.ParticipantRole.fromJson(data) as T;
    }
    if (t == _ini29puk.PlayerSession) {
      return _ini29puk.PlayerSession.fromJson(data) as T;
    }
    if (t == _ieflxecy.Room) {
      return _ieflxecy.Room.fromJson(data) as T;
    }
    if (t == _i2z40emo.RoomMessage) {
      return _i2z40emo.RoomMessage.fromJson(data) as T;
    }
    if (t == _inti1om7.RoomMessageType) {
      return _inti1om7.RoomMessageType.fromJson(data) as T;
    }
    if (t == _iw8zamkd.RoomParticipant) {
      return _iw8zamkd.RoomParticipant.fromJson(data) as T;
    }
    if (t == _idho5v64.RoomSnapshot) {
      return _idho5v64.RoomSnapshot.fromJson(data) as T;
    }
    if (t == _i1uzd9w7.RoomState) {
      return _i1uzd9w7.RoomState.fromJson(data) as T;
    }
    if (t == _i9nnz3ii.SupportedSide) {
      return _i9nnz3ii.SupportedSide.fromJson(data) as T;
    }
    if (t == _is.getType<_iozummgq.ApiException?>()) {
      return (data != null ? _iozummgq.ApiException.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izw8z7ou.Greeting?>()) {
      return (data != null ? _izw8z7ou.Greeting.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ikawkn1p.LeaderboardEntry?>()) {
      return (data != null ? _ikawkn1p.LeaderboardEntry.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ip4vcwcp.MatchDraft?>()) {
      return (data != null ? _ip4vcwcp.MatchDraft.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ij8p4zml.MatchMode?>()) {
      return (data != null ? _ij8p4zml.MatchMode.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ij1r3zzk.MatchRecord?>()) {
      return (data != null ? _ij1r3zzk.MatchRecord.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5kza8cj.ParticipantRole?>()) {
      return (data != null ? _i5kza8cj.ParticipantRole.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ini29puk.PlayerSession?>()) {
      return (data != null ? _ini29puk.PlayerSession.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ieflxecy.Room?>()) {
      return (data != null ? _ieflxecy.Room.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2z40emo.RoomMessage?>()) {
      return (data != null ? _i2z40emo.RoomMessage.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_inti1om7.RoomMessageType?>()) {
      return (data != null ? _inti1om7.RoomMessageType.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iw8zamkd.RoomParticipant?>()) {
      return (data != null ? _iw8zamkd.RoomParticipant.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_idho5v64.RoomSnapshot?>()) {
      return (data != null ? _idho5v64.RoomSnapshot.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1uzd9w7.RoomState?>()) {
      return (data != null ? _i1uzd9w7.RoomState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i9nnz3ii.SupportedSide?>()) {
      return (data != null ? _i9nnz3ii.SupportedSide.fromJson(data) : null)
          as T;
    }
    if (t == List<_iw8zamkd.RoomParticipant>) {
      return (data as List)
              .map((e) => deserialize<_iw8zamkd.RoomParticipant>(e))
              .toList()
          as T;
    }
    if (t == List<_itqmzmr1.LeaderboardEntry>) {
      return (data as List)
              .map((e) => deserialize<_itqmzmr1.LeaderboardEntry>(e))
              .toList()
          as T;
    }
    if (t == List<_iud8obap.MatchRecord>) {
      return (data as List)
              .map((e) => deserialize<_iud8obap.MatchRecord>(e))
              .toList()
          as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _is.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _iozummgq.ApiException => 'ApiException',
      _izw8z7ou.Greeting => 'Greeting',
      _ikawkn1p.LeaderboardEntry => 'LeaderboardEntry',
      _ip4vcwcp.MatchDraft => 'MatchDraft',
      _ij8p4zml.MatchMode => 'MatchMode',
      _ij1r3zzk.MatchRecord => 'MatchRecord',
      _i5kza8cj.ParticipantRole => 'ParticipantRole',
      _ini29puk.PlayerSession => 'PlayerSession',
      _ieflxecy.Room => 'Room',
      _i2z40emo.RoomMessage => 'RoomMessage',
      _inti1om7.RoomMessageType => 'RoomMessageType',
      _iw8zamkd.RoomParticipant => 'RoomParticipant',
      _idho5v64.RoomSnapshot => 'RoomSnapshot',
      _i1uzd9w7.RoomState => 'RoomState',
      _i9nnz3ii.SupportedSide => 'SupportedSide',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst('airbrawl.', '');
    }

    switch (data) {
      case _iozummgq.ApiException():
        return 'ApiException';
      case _izw8z7ou.Greeting():
        return 'Greeting';
      case _ikawkn1p.LeaderboardEntry():
        return 'LeaderboardEntry';
      case _ip4vcwcp.MatchDraft():
        return 'MatchDraft';
      case _ij8p4zml.MatchMode():
        return 'MatchMode';
      case _ij1r3zzk.MatchRecord():
        return 'MatchRecord';
      case _i5kza8cj.ParticipantRole():
        return 'ParticipantRole';
      case _ini29puk.PlayerSession():
        return 'PlayerSession';
      case _ieflxecy.Room():
        return 'Room';
      case _i2z40emo.RoomMessage():
        return 'RoomMessage';
      case _inti1om7.RoomMessageType():
        return 'RoomMessageType';
      case _iw8zamkd.RoomParticipant():
        return 'RoomParticipant';
      case _idho5v64.RoomSnapshot():
        return 'RoomSnapshot';
      case _i1uzd9w7.RoomState():
        return 'RoomState';
      case _i9nnz3ii.SupportedSide():
        return 'SupportedSide';
    }
    className = _iais.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_idp.$className';
    }
    className = _iacs.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.')
          ? className
          : 'serverpod_auth_core.$className';
    }
    className = _isp.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.') ? className : 'serverpod.$className';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'ApiException') {
      return deserialize<_iozummgq.ApiException>(data['data']);
    }
    if (dataClassName == 'Greeting') {
      return deserialize<_izw8z7ou.Greeting>(data['data']);
    }
    if (dataClassName == 'LeaderboardEntry') {
      return deserialize<_ikawkn1p.LeaderboardEntry>(data['data']);
    }
    if (dataClassName == 'MatchDraft') {
      return deserialize<_ip4vcwcp.MatchDraft>(data['data']);
    }
    if (dataClassName == 'MatchMode') {
      return deserialize<_ij8p4zml.MatchMode>(data['data']);
    }
    if (dataClassName == 'MatchRecord') {
      return deserialize<_ij1r3zzk.MatchRecord>(data['data']);
    }
    if (dataClassName == 'ParticipantRole') {
      return deserialize<_i5kza8cj.ParticipantRole>(data['data']);
    }
    if (dataClassName == 'PlayerSession') {
      return deserialize<_ini29puk.PlayerSession>(data['data']);
    }
    if (dataClassName == 'Room') {
      return deserialize<_ieflxecy.Room>(data['data']);
    }
    if (dataClassName == 'RoomMessage') {
      return deserialize<_i2z40emo.RoomMessage>(data['data']);
    }
    if (dataClassName == 'RoomMessageType') {
      return deserialize<_inti1om7.RoomMessageType>(data['data']);
    }
    if (dataClassName == 'RoomParticipant') {
      return deserialize<_iw8zamkd.RoomParticipant>(data['data']);
    }
    if (dataClassName == 'RoomSnapshot') {
      return deserialize<_idho5v64.RoomSnapshot>(data['data']);
    }
    if (dataClassName == 'RoomState') {
      return deserialize<_i1uzd9w7.RoomState>(data['data']);
    }
    if (dataClassName == 'SupportedSide') {
      return deserialize<_i9nnz3ii.SupportedSide>(data['data']);
    }
    if (dataClassName.startsWith('serverpod_auth_idp.')) {
      return _iais.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(19),
      });
    }
    if (dataClassName.startsWith('serverpod_auth_core.')) {
      return _iacs.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(20),
      });
    }
    if (dataClassName.startsWith('serverpod.')) {
      return _isp.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(10),
      });
    }
    return super.deserializeByClassName(data);
  }

  void _registerHostProtocols() {
    _iais.Protocol().registerHostProtocol('airbrawl', this);
    _iacs.Protocol().registerHostProtocol('airbrawl', this);
  }

  @override
  _is.Table? getTableForType(Type t) {
    {
      var table = _iais.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    {
      var table = _iacs.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    {
      var table = _isp.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    switch (t) {
      case _ij1r3zzk.MatchRecord:
        return _ij1r3zzk.MatchRecord.t;
      case _ini29puk.PlayerSession:
        return _ini29puk.PlayerSession.t;
      case _ieflxecy.Room:
        return _ieflxecy.Room.t;
      case _iw8zamkd.RoomParticipant:
        return _iw8zamkd.RoomParticipant.t;
    }
    return null;
  }

  @override
  List<_isp.TableDefinition> getTargetTableDefinitions() =>
      targetTableDefinitions;

  @override
  List<_isp.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

  @override
  String getModuleName() => 'airbrawl';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _iais.Protocol().mapRecordToJson(record);
    } catch (_) {}
    try {
      return _iacs.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
