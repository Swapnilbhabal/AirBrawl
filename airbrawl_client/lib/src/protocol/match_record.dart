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
import 'match_mode.dart' as _ij8p4zml;

abstract class MatchRecord
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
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
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['createdAt']),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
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

  /// Returns a shallow copy of this [MatchRecord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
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

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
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
  @_isc.useResult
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
