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
import 'room_message_type.dart' as _inti1om7;

abstract class RoomMessage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomMessage._({
    required this.type,
    required this.roomCode,
    required this.senderRole,
    required this.seq,
    this.tick,
    this.punchKind,
    this.tier,
    this.level,
    this.side,
    this.damage,
    this.leftRoar,
    this.rightRoar,
    this.crowdCount,
    this.text,
    this.sentAtMs,
  });

  factory RoomMessage({
    required _inti1om7.RoomMessageType type,
    required String roomCode,
    required _i5kza8cj.ParticipantRole senderRole,
    required int seq,
    int? tick,
    String? punchKind,
    String? tier,
    double? level,
    String? side,
    double? damage,
    double? leftRoar,
    double? rightRoar,
    int? crowdCount,
    String? text,
    int? sentAtMs,
  }) = _RoomMessageImpl;

  factory RoomMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomMessage(
      type: _inti1om7.RoomMessageType.fromJson(
        (jsonSerialization['type'] as String),
      ),
      roomCode: jsonSerialization['roomCode'] as String,
      senderRole: _i5kza8cj.ParticipantRole.fromJson(
        (jsonSerialization['senderRole'] as String),
      ),
      seq: jsonSerialization['seq'] as int,
      tick: jsonSerialization['tick'] as int?,
      punchKind: jsonSerialization['punchKind'] as String?,
      tier: jsonSerialization['tier'] as String?,
      level: (jsonSerialization['level'] as num?)?.toDouble(),
      side: jsonSerialization['side'] as String?,
      damage: (jsonSerialization['damage'] as num?)?.toDouble(),
      leftRoar: (jsonSerialization['leftRoar'] as num?)?.toDouble(),
      rightRoar: (jsonSerialization['rightRoar'] as num?)?.toDouble(),
      crowdCount: jsonSerialization['crowdCount'] as int?,
      text: jsonSerialization['text'] as String?,
      sentAtMs: jsonSerialization['sentAtMs'] as int?,
    );
  }

  _inti1om7.RoomMessageType type;

  String roomCode;

  _i5kza8cj.ParticipantRole senderRole;

  int seq;

  int? tick;

  String? punchKind;

  String? tier;

  double? level;

  String? side;

  double? damage;

  double? leftRoar;

  double? rightRoar;

  int? crowdCount;

  String? text;

  int? sentAtMs;

  /// Returns a shallow copy of this [RoomMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomMessage copyWith({
    _inti1om7.RoomMessageType? type,
    String? roomCode,
    _i5kza8cj.ParticipantRole? senderRole,
    int? seq,
    int? tick,
    String? punchKind,
    String? tier,
    double? level,
    String? side,
    double? damage,
    double? leftRoar,
    double? rightRoar,
    int? crowdCount,
    String? text,
    int? sentAtMs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomMessage',
      'type': type.toJson(),
      'roomCode': roomCode,
      'senderRole': senderRole.toJson(),
      'seq': seq,
      if (tick != null) 'tick': tick,
      if (punchKind != null) 'punchKind': punchKind,
      if (tier != null) 'tier': tier,
      if (level != null) 'level': level,
      if (side != null) 'side': side,
      if (damage != null) 'damage': damage,
      if (leftRoar != null) 'leftRoar': leftRoar,
      if (rightRoar != null) 'rightRoar': rightRoar,
      if (crowdCount != null) 'crowdCount': crowdCount,
      if (text != null) 'text': text,
      if (sentAtMs != null) 'sentAtMs': sentAtMs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomMessage',
      'type': type.toJson(),
      'roomCode': roomCode,
      'senderRole': senderRole.toJson(),
      'seq': seq,
      if (tick != null) 'tick': tick,
      if (punchKind != null) 'punchKind': punchKind,
      if (tier != null) 'tier': tier,
      if (level != null) 'level': level,
      if (side != null) 'side': side,
      if (damage != null) 'damage': damage,
      if (leftRoar != null) 'leftRoar': leftRoar,
      if (rightRoar != null) 'rightRoar': rightRoar,
      if (crowdCount != null) 'crowdCount': crowdCount,
      if (text != null) 'text': text,
      if (sentAtMs != null) 'sentAtMs': sentAtMs,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoomMessageImpl extends RoomMessage {
  _RoomMessageImpl({
    required _inti1om7.RoomMessageType type,
    required String roomCode,
    required _i5kza8cj.ParticipantRole senderRole,
    required int seq,
    int? tick,
    String? punchKind,
    String? tier,
    double? level,
    String? side,
    double? damage,
    double? leftRoar,
    double? rightRoar,
    int? crowdCount,
    String? text,
    int? sentAtMs,
  }) : super._(
         type: type,
         roomCode: roomCode,
         senderRole: senderRole,
         seq: seq,
         tick: tick,
         punchKind: punchKind,
         tier: tier,
         level: level,
         side: side,
         damage: damage,
         leftRoar: leftRoar,
         rightRoar: rightRoar,
         crowdCount: crowdCount,
         text: text,
         sentAtMs: sentAtMs,
       );

  /// Returns a shallow copy of this [RoomMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomMessage copyWith({
    _inti1om7.RoomMessageType? type,
    String? roomCode,
    _i5kza8cj.ParticipantRole? senderRole,
    int? seq,
    Object? tick = _Undefined,
    Object? punchKind = _Undefined,
    Object? tier = _Undefined,
    Object? level = _Undefined,
    Object? side = _Undefined,
    Object? damage = _Undefined,
    Object? leftRoar = _Undefined,
    Object? rightRoar = _Undefined,
    Object? crowdCount = _Undefined,
    Object? text = _Undefined,
    Object? sentAtMs = _Undefined,
  }) {
    return RoomMessage(
      type: type ?? this.type,
      roomCode: roomCode ?? this.roomCode,
      senderRole: senderRole ?? this.senderRole,
      seq: seq ?? this.seq,
      tick: tick is int? ? tick : this.tick,
      punchKind: punchKind is String? ? punchKind : this.punchKind,
      tier: tier is String? ? tier : this.tier,
      level: level is double? ? level : this.level,
      side: side is String? ? side : this.side,
      damage: damage is double? ? damage : this.damage,
      leftRoar: leftRoar is double? ? leftRoar : this.leftRoar,
      rightRoar: rightRoar is double? ? rightRoar : this.rightRoar,
      crowdCount: crowdCount is int? ? crowdCount : this.crowdCount,
      text: text is String? ? text : this.text,
      sentAtMs: sentAtMs is int? ? sentAtMs : this.sentAtMs,
    );
  }
}
