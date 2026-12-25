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

abstract class PlayerSession
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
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
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['createdAt']),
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

  String token;

  String nickname;

  DateTime createdAt;

  DateTime lastSeenAt;

  /// Returns a shallow copy of this [PlayerSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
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

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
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
  @_isc.useResult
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
