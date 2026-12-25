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

abstract class MatchDraft
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MatchDraft._({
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
  });

  factory MatchDraft({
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
  }) = _MatchDraftImpl;

  factory MatchDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return MatchDraft(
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
    );
  }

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

  /// Returns a shallow copy of this [MatchDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MatchDraft copyWith({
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
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MatchDraft',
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
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MatchDraft',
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
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MatchDraftImpl extends MatchDraft {
  _MatchDraftImpl({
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
  }) : super._(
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
       );

  /// Returns a shallow copy of this [MatchDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MatchDraft copyWith({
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
  }) {
    return MatchDraft(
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
    );
  }
}
