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
import 'package:airbrawl_client/src/protocol/protocol.dart' as _ihlpcfws;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'room.dart' as _ieflxecy;
import 'room_participant.dart' as _iw8zamkd;

abstract class RoomSnapshot
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoomSnapshot._({
    required this.room,
    required this.participants,
    required this.crowdCount,
    required this.player1Ready,
    required this.player2Ready,
  });

  factory RoomSnapshot({
    required _ieflxecy.Room room,
    required List<_iw8zamkd.RoomParticipant> participants,
    required int crowdCount,
    required bool player1Ready,
    required bool player2Ready,
  }) = _RoomSnapshotImpl;

  factory RoomSnapshot.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomSnapshot(
      room: _ihlpcfws.Protocol().deserialize<_ieflxecy.Room>(
        jsonSerialization['room'],
      ),
      participants: _ihlpcfws.Protocol()
          .deserialize<List<_iw8zamkd.RoomParticipant>>(
            jsonSerialization['participants'],
          ),
      crowdCount: jsonSerialization['crowdCount'] as int,
      player1Ready: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['player1Ready'],
      ),
      player2Ready: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['player2Ready'],
      ),
    );
  }

  _ieflxecy.Room room;

  List<_iw8zamkd.RoomParticipant> participants;

  int crowdCount;

  bool player1Ready;

  bool player2Ready;

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomSnapshot copyWith({
    _ieflxecy.Room? room,
    List<_iw8zamkd.RoomParticipant>? participants,
    int? crowdCount,
    bool? player1Ready,
    bool? player2Ready,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomSnapshot',
      'room': room.toJson(),
      'participants': participants.toJson(valueToJson: (v) => v.toJson()),
      'crowdCount': crowdCount,
      'player1Ready': player1Ready,
      'player2Ready': player2Ready,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomSnapshot',
      'room': room.toJsonForProtocol(),
      'participants': participants.toJson(
        valueToJson: (v) => v.toJsonForProtocol(),
      ),
      'crowdCount': crowdCount,
      'player1Ready': player1Ready,
      'player2Ready': player2Ready,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RoomSnapshotImpl extends RoomSnapshot {
  _RoomSnapshotImpl({
    required _ieflxecy.Room room,
    required List<_iw8zamkd.RoomParticipant> participants,
    required int crowdCount,
    required bool player1Ready,
    required bool player2Ready,
  }) : super._(
         room: room,
         participants: participants,
         crowdCount: crowdCount,
         player1Ready: player1Ready,
         player2Ready: player2Ready,
       );

  /// Returns a shallow copy of this [RoomSnapshot]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomSnapshot copyWith({
    _ieflxecy.Room? room,
    List<_iw8zamkd.RoomParticipant>? participants,
    int? crowdCount,
    bool? player1Ready,
    bool? player2Ready,
  }) {
    return RoomSnapshot(
      room: room ?? this.room.copyWith(),
      participants:
          participants ?? this.participants.map((e0) => e0.copyWith()).toList(),
      crowdCount: crowdCount ?? this.crowdCount,
      player1Ready: player1Ready ?? this.player1Ready,
      player2Ready: player2Ready ?? this.player2Ready,
    );
  }
}
