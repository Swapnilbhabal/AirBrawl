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

abstract class LeaderboardEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  LeaderboardEntry._({
    required this.playerName,
    required this.bestScore,
    required this.wins,
    required this.matches,
  });

  factory LeaderboardEntry({
    required String playerName,
    required int bestScore,
    required int wins,
    required int matches,
  }) = _LeaderboardEntryImpl;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return LeaderboardEntry(
      playerName: jsonSerialization['playerName'] as String,
      bestScore: jsonSerialization['bestScore'] as int,
      wins: jsonSerialization['wins'] as int,
      matches: jsonSerialization['matches'] as int,
    );
  }

  String playerName;

  int bestScore;

  int wins;

  int matches;

  /// Returns a shallow copy of this [LeaderboardEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  LeaderboardEntry copyWith({
    String? playerName,
    int? bestScore,
    int? wins,
    int? matches,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LeaderboardEntry',
      'playerName': playerName,
      'bestScore': bestScore,
      'wins': wins,
      'matches': matches,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'LeaderboardEntry',
      'playerName': playerName,
      'bestScore': bestScore,
      'wins': wins,
      'matches': matches,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _LeaderboardEntryImpl extends LeaderboardEntry {
  _LeaderboardEntryImpl({
    required String playerName,
    required int bestScore,
    required int wins,
    required int matches,
  }) : super._(
         playerName: playerName,
         bestScore: bestScore,
         wins: wins,
         matches: matches,
       );

  /// Returns a shallow copy of this [LeaderboardEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  LeaderboardEntry copyWith({
    String? playerName,
    int? bestScore,
    int? wins,
    int? matches,
  }) {
    return LeaderboardEntry(
      playerName: playerName ?? this.playerName,
      bestScore: bestScore ?? this.bestScore,
      wins: wins ?? this.wins,
      matches: matches ?? this.matches,
    );
  }
}
