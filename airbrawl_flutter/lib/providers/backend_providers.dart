import 'package:airbrawl/core/api/lan_url_helper.dart';
import 'package:airbrawl/core/api/server_config_store.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:serverpod_flutter/serverpod_flutter.dart';

final serverConfigStoreProvider = Provider<ServerConfigStore>(
  (ref) => ServerConfigStore(),
);

/// Optional persisted Server URL override (used on mobile/desktop; web keeps
/// the auto-discovered Serverpod URL from `AppConfigRoute`).
class ServerUrlOverrideNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() =>
      ref.watch(serverConfigStoreProvider).loadServerUrlOverride();

  Future<void> setOverride(String? url) async {
    final clean = url?.trim();
    final normalized = (clean == null || clean.isEmpty)
        ? null
        : (clean.endsWith('/') ? clean : '$clean/');
    await ref.read(serverConfigStoreProvider).saveServerUrlOverride(normalized);
    // Token belongs to a specific server DB; clear when switching servers.
    await ref.read(serverConfigStoreProvider).clearPlayerToken();
    state = AsyncData(normalized);
    ref.invalidate(airbrawlClientProvider);
    ref.invalidate(playerSessionProvider);
  }
}

final serverUrlOverrideProvider =
    AsyncNotifierProvider<ServerUrlOverrideNotifier, String?>(
      ServerUrlOverrideNotifier.new,
    );

/// Resolves the effective Serverpod API URL and constructs a live [Client].
/// On web, if opened via a LAN IPv4 (e.g. from a phone scanning the Arena Host
/// QR code), localhost `apiUrl` is automatically rewritten to that LAN IP so
/// both HTTP RPC calls and WebSocket `roomChannel` connections reach the host.
final airbrawlClientProvider = FutureProvider<Client>((ref) async {
  final override = kIsWeb
      ? null
      : await ref.watch(serverUrlOverrideProvider.future);
  final rawUrl = override ?? await getServerUrl();
  final resolved = LanUrlHelper.resolveEffectiveApiUrl(
    configuredApiUrl: rawUrl,
    pageUri: Uri.base,
    isWeb: kIsWeb,
  );
  final effectiveUrl = resolved.endsWith('/') ? resolved : '$resolved/';
  return Client(effectiveUrl)
    ..connectivityMonitor = FlutterConnectivityMonitor();
});

/// Fetches LAN discovery info from the Serverpod server (development only).
/// Returns `null` if offline or running on an older server build.
final lanInfoProvider = FutureProvider.autoDispose<ServerLanInfo?>((ref) async {
  try {
    final client = await ref.watch(airbrawlClientProvider.future);
    final raw = await client.player.lanInfo();
    return ServerLanInfo.tryParseJson(raw);
  } catch (_) {
    return null;
  }
});

/// Ensures an anonymous [PlayerSession] exists on the current server.
final playerSessionProvider = FutureProvider<PlayerSession>((ref) async {
  final client = await ref.watch(airbrawlClientProvider.future);
  final store = ref.watch(serverConfigStoreProvider);
  final nickname =
      ref.read(calibrationProvider).asData?.value.nickname ?? 'Fighter';

  final savedToken = await store.loadPlayerToken();
  if (savedToken != null) {
    try {
      return await client.player.touch(savedToken, nickname: nickname);
    } catch (_) {
      // Stale token (e.g. fresh DB) — re-register cleanly.
      await store.clearPlayerToken();
    }
  }
  final created = await client.player.registerPlayer(nickname);
  await store.savePlayerToken(created.token);
  return created;
});

/// Hall of Fame top 10 provider (real server data, no fake scores).
final topScoresProvider = FutureProvider.autoDispose<List<LeaderboardEntry>>((
  ref,
) async {
  final client = await ref.watch(airbrawlClientProvider.future);
  return client.leaderboard.topScores(limit: 10);
});

/// Saves a Practice or Arena match to PostgreSQL via `saveMatch`.
/// Returns the persisted [MatchRecord] (with server-computed score) or `null`
/// if the server is currently unreachable.
Future<MatchRecord?> saveMatchSummaryToServer({
  required Client client,
  required String token,
  required MatchSummary summary,
  required MatchMode mode,
  String? roomCode,
}) async {
  try {
    return await client.match.saveMatch(
      token,
      MatchDraft(
        mode: mode,
        roomCode: roomCode,
        leftName: summary.leftName,
        rightName: summary.rightName,
        winnerSide: summary.leftWon ? 'left' : 'right',
        damageDealt: summary.damageDealt,
        damageTaken: summary.damageTaken,
        maxChargeLevel: summary.maxChargeLevel,
        superMovesLanded: summary.superMovesLanded,
        roundsWon: summary.roundsWon,
        roundsLost: summary.roundsLost,
        durationSeconds: summary.durationSeconds < 1
            ? 1
            : summary.durationSeconds,
      ),
    );
  } catch (_) {
    return null;
  }
}
