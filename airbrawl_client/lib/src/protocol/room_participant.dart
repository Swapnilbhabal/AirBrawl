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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'participant_role.dart' as _i5kza8cj;
import 'supported_side.dart' as _i9nnz3ii;

abstract class RoomParticipant
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomParticipant._({
    this.id,
    required this.roomId,
    required this.playerToken,
    required this.nickname,
    required this.role,
    required this.supportedSide,
    bool? isReady,
    DateTime? joinedAt,
    DateTime? lastSeenAt,
  }) : isReady = isReady ?? false,
       joinedAt = joinedAt ?? DateTime.now(),
       lastSeenAt = lastSeenAt ?? DateTime.now();

  factory RoomParticipant({
    int? id,
    required int roomId,
    required String playerToken,
    required String nickname,
    required _i5kza8cj.ParticipantRole role,
    required _i9nnz3ii.SupportedSide supportedSide,
    bool? isReady,
    DateTime? joinedAt,
    DateTime? lastSeenAt,
  }) = _RoomParticipantImpl;

  factory RoomParticipant.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomParticipant(
      id: jsonSerialization['id'] as int?,
      roomId: jsonSerialization['roomId'] as int,
      playerToken: jsonSerialization['playerToken'] as String,
      nickname: jsonSerialization['nickname'] as String,
      role: _i5kza8cj.ParticipantRole.fromJson(
        (jsonSerialization['role'] as String),
      ),
      supportedSide: _i9nnz3ii.SupportedSide.fromJson(
        (jsonSerialization['supportedSide'] as String),
      ),
      isReady: jsonSerialization['isReady'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['isReady']),
      joinedAt: jsonSerialization['joinedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['joinedAt']),
      lastSeenAt: jsonSerialization['lastSeenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['lastSeenAt'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int roomId;

  String playerToken;

  String nickname;

  _i5kza8cj.ParticipantRole role;

  _i9nnz3ii.SupportedSide supportedSide;

  bool isReady;

  DateTime joinedAt;

  DateTime lastSeenAt;

  /// Returns a shallow copy of this [RoomParticipant]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomParticipant copyWith({
    int? id,
    int? roomId,
    String? playerToken,
    String? nickname,
    _i5kza8cj.ParticipantRole? role,
    _i9nnz3ii.SupportedSide? supportedSide,
    bool? isReady,
    DateTime? joinedAt,
    DateTime? lastSeenAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomParticipant',
      if (id != null) 'id': id,
      'roomId': roomId,
      'playerToken': playerToken,
      'nickname': nickname,
      'role': role.toJson(),
      'supportedSide': supportedSide.toJson(),
      'isReady': isReady,
      'joinedAt': joinedAt.toJson(),
      'lastSeenAt': lastSeenAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomParticipant',
      if (id != null) 'id': id,
      'roomId': roomId,
      'playerToken': playerToken,
      'nickname': nickname,
      'role': role.toJson(),
      'supportedSide': supportedSide.toJson(),
      'isReady': isReady,
      'joinedAt': joinedAt.toJson(),
      'lastSeenAt': lastSeenAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoomParticipantImpl extends RoomParticipant {
  _RoomParticipantImpl({
    int? id,
    required int roomId,
    required String playerToken,
    required String nickname,
    required _i5kza8cj.ParticipantRole role,
    required _i9nnz3ii.SupportedSide supportedSide,
    bool? isReady,
    DateTime? joinedAt,
    DateTime? lastSeenAt,
  }) : super._(
         id: id,
         roomId: roomId,
         playerToken: playerToken,
         nickname: nickname,
         role: role,
         supportedSide: supportedSide,
         isReady: isReady,
         joinedAt: joinedAt,
         lastSeenAt: lastSeenAt,
       );

  /// Returns a shallow copy of this [RoomParticipant]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomParticipant copyWith({
    Object? id = _Undefined,
    int? roomId,
    String? playerToken,
    String? nickname,
    _i5kza8cj.ParticipantRole? role,
    _i9nnz3ii.SupportedSide? supportedSide,
    bool? isReady,
    DateTime? joinedAt,
    DateTime? lastSeenAt,
  }) {
    return RoomParticipant(
      id: id is int? ? id : this.id,
      roomId: roomId ?? this.roomId,
      playerToken: playerToken ?? this.playerToken,
      nickname: nickname ?? this.nickname,
      role: role ?? this.role,
      supportedSide: supportedSide ?? this.supportedSide,
      isReady: isReady ?? this.isReady,
      joinedAt: joinedAt ?? this.joinedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    );
  }
}
