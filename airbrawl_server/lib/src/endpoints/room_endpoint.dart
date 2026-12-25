import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services/auth_guard.dart';
import '../services/rate_limiter.dart';
import '../services/room_hub.dart';

/// Arena room management & real-time bidirectional WebSocket streaming endpoint.
class RoomEndpoint extends Endpoint {
  static final RateLimiter _rpcLimiter = RateLimiter(
    maxEvents: 60,
    window: const Duration(seconds: 10),
  );
  static final RateLimiter _roarLimiter = RateLimiter(
    maxEvents: 15,
    window: const Duration(seconds: 1),
  );
  static final RateLimiter _inputLimiter = RateLimiter(
    maxEvents: 40,
    window: const Duration(seconds: 1),
  );

  static String _channelName(String code) => 'airbrawl-room-$code';

  Future<RoomSnapshot> createRoom(Session session, String token) async {
    final player = await AuthGuard.requirePlayer(session, token);
    if (!_rpcLimiter.allow(player.token)) {
      throw ApiException(message: 'Rate limit exceeded', code: 'rate_limited');
    }
    unawaited(AuthGuard.cleanupExpiredRooms(session));

    final now = DateTime.now().toUtc();
    Room? created;
    for (int attempt = 0; attempt < 12; attempt++) {
      final candidate = RoomHub.generateRoomCode();
      final existing = await Room.db.findFirstRow(
        session,
        where: (t) => t.code.equals(candidate),
      );
      if (existing != null) continue;
      created = await Room.db.insertRow(
        session,
        Room(
          code: candidate,
          state: RoomState.waiting,
          hostToken: player.token,
          createdAt: now,
          updatedAt: now,
        ),
      );
      break;
    }
    if (created == null) {
      throw ApiException(
        message: 'Could not allocate a unique room code',
        code: 'server_error',
      );
    }

    await RoomParticipant.db.insertRow(
      session,
      RoomParticipant(
        roomId: created.id!,
        playerToken: player.token,
        nickname: player.nickname,
        role: ParticipantRole.host,
        supportedSide: SupportedSide.none,
        isReady: true,
        joinedAt: now,
        lastSeenAt: now,
      ),
    );

    return _buildSnapshot(session, created);
  }

  Future<RoomSnapshot> joinRoom(
    Session session,
    String token,
    String code,
    ParticipantRole role,
    SupportedSide supportedSide,
  ) async {
    final player = await AuthGuard.requirePlayer(session, token);
    if (!_rpcLimiter.allow(player.token)) {
      throw ApiException(message: 'Rate limit exceeded', code: 'rate_limited');
    }
    final cleanCode = RoomHub.normalizeCode(code);
    final room = await _requireRoom(session, cleanCode);
    if (room.state == RoomState.ended) {
      throw ApiException(message: 'This room has ended', code: 'room_ended');
    }
    if (role == ParticipantRole.host && room.hostToken != player.token) {
      throw ApiException(
        message: 'Only the room host can join as host',
        code: 'forbidden',
      );
    }

    final existing = await RoomParticipant.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(room.id!) & t.playerToken.equals(player.token),
    );

    final now = DateTime.now().toUtc();
    final safeSide = role == ParticipantRole.player1
        ? SupportedSide.left
        : (role == ParticipantRole.player2
              ? SupportedSide.right
              : (role == ParticipantRole.spectator &&
                        supportedSide == SupportedSide.none
                    ? SupportedSide.left
                    : supportedSide));

    if (existing != null) {
      existing.nickname = player.nickname;
      existing.role = role;
      existing.supportedSide = safeSide;
      existing.lastSeenAt = now;
      await RoomParticipant.db.updateRow(session, existing);
    } else {
      // Prevent two different players claiming the same fighter slot.
      if (role == ParticipantRole.player1 || role == ParticipantRole.player2) {
        final taken = await RoomParticipant.db.findFirstRow(
          session,
          where: (t) => t.roomId.equals(room.id!) & t.role.equals(role),
        );
        if (taken != null && taken.playerToken != player.token) {
          throw ApiException(
            message: 'That fighter slot is already taken',
            code: 'slot_taken',
          );
        }
      }

      await RoomParticipant.db.insertRow(
        session,
        RoomParticipant(
          roomId: room.id!,
          playerToken: player.token,
          nickname: player.nickname,
          role: role,
          supportedSide: safeSide,
          isReady: role == ParticipantRole.spectator,
          joinedAt: now,
          lastSeenAt: now,
        ),
      );
    }

    room.updatedAt = now;
    await Room.db.updateRow(session, room);

    final snapshot = await _buildSnapshot(session, room);
    await session.messages.postMessage(
      _channelName(cleanCode),
      RoomMessage(
        type: RoomMessageType.roomState,
        roomCode: cleanCode,
        senderRole: role,
        seq: now.millisecondsSinceEpoch,
        crowdCount: snapshot.crowdCount,
        text: 'join:${player.nickname}',
        sentAtMs: now.millisecondsSinceEpoch,
      ),
      scope: MessageScope.local,
    );
    return snapshot;
  }

  /// Reads full room snapshot from PostgreSQL (used by late joiners & lobby refresh).
  Future<RoomSnapshot> getRoom(
    Session session,
    String token,
    String code,
  ) async {
    await AuthGuard.requirePlayer(session, token);
    final room = await _requireRoom(session, RoomHub.normalizeCode(code));
    return _buildSnapshot(session, room);
  }

  /// Marks a controller participant ready/not-ready and broadcasts update.
  Future<RoomSnapshot> setReady(
    Session session,
    String token,
    String code,
    bool ready,
  ) async {
    final player = await AuthGuard.requirePlayer(session, token);
    final cleanCode = RoomHub.normalizeCode(code);
    final room = await _requireRoom(session, cleanCode);
    final participant = await RoomParticipant.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(room.id!) & t.playerToken.equals(player.token),
    );
    if (participant == null) {
      throw ApiException(message: 'Not a room participant', code: 'forbidden');
    }
    participant.isReady = ready;
    participant.lastSeenAt = DateTime.now().toUtc();
    await RoomParticipant.db.updateRow(session, participant);

    final snapshot = await _buildSnapshot(session, room);
    await session.messages.postMessage(
      _channelName(cleanCode),
      RoomMessage(
        type: RoomMessageType.roomState,
        roomCode: cleanCode,
        senderRole: participant.role,
        seq: DateTime.now().millisecondsSinceEpoch,
        text: 'ready:${participant.role.name}:$ready',
        crowdCount: snapshot.crowdCount,
        sentAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
      scope: MessageScope.local,
    );
    return snapshot;
  }

  /// Host-only transition of room state (`waiting` / `live` / `ended`).
  Future<RoomSnapshot> setRoomState(
    Session session,
    String token,
    String code,
    RoomState state,
  ) async {
    final player = await AuthGuard.requirePlayer(session, token);
    final cleanCode = RoomHub.normalizeCode(code);
    final room = await _requireRoom(session, cleanCode);
    if (room.hostToken != player.token) {
      throw ApiException(
        message: 'Only the host may change room state',
        code: 'forbidden',
      );
    }
    room.state = state;
    room.updatedAt = DateTime.now().toUtc();
    await Room.db.updateRow(session, room);

    if (state == RoomState.ended) {
      RoomHub.instance.disposeRoom(cleanCode);
    }

    final snapshot = await _buildSnapshot(session, room);
    await session.messages.postMessage(
      _channelName(cleanCode),
      RoomMessage(
        type: RoomMessageType.roomState,
        roomCode: cleanCode,
        senderRole: ParticipantRole.host,
        seq: DateTime.now().millisecondsSinceEpoch,
        text: 'state:${state.name}',
        crowdCount: snapshot.crowdCount,
        sentAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
      scope: MessageScope.local,
    );
    return snapshot;
  }

  Future<void> leaveRoom(
    Session session,
    String token,
    String code,
  ) async {
    final player = await AuthGuard.requirePlayer(session, token);
    final cleanCode = RoomHub.normalizeCode(code);
    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.code.equals(cleanCode),
    );
    if (room == null) return;

    final participant = await RoomParticipant.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(room.id!) & t.playerToken.equals(player.token),
    );
    if (participant != null) {
      await RoomParticipant.db.deleteRow(session, participant);
      await session.messages.postMessage(
        _channelName(cleanCode),
        RoomMessage(
          type: RoomMessageType.roomState,
          roomCode: cleanCode,
          senderRole: participant.role,
          seq: DateTime.now().millisecondsSinceEpoch,
          text: 'leave:${participant.role.name}',
          sentAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
        scope: MessageScope.local,
      );
    }
    if (room.hostToken == player.token) {
      room.state = RoomState.ended;
      room.updatedAt = DateTime.now().toUtc();
      await Room.db.updateRow(session, room);
      RoomHub.instance.disposeRoom(cleanCode);
    }
  }

  /// Bidirectional Serverpod 4.2.0 WebSocket streaming channel for a room.
  ///
  /// Authorization:
  /// - Validates `token` and room membership before relaying anything.
  /// - Rejects messages violating sender role (`RoomHub.isMessageAllowed`).
  /// - Rate limits spectators to ~15 roar messages/sec.
  /// - Aggregates spectator roar every 100 ms into smoothed `roarUpdate` frames.
  Stream<RoomMessage> roomChannel(
    Session session,
    Stream<RoomMessage> inbound, {
    required String token,
    required String roomCode,
  }) async* {
    final player = await AuthGuard.requirePlayer(session, token);
    final cleanCode = RoomHub.normalizeCode(roomCode);
    final room = await _requireRoom(session, cleanCode);

    final participant = await RoomParticipant.db.findFirstRow(
      session,
      where: (t) =>
          t.roomId.equals(room.id!) & t.playerToken.equals(player.token),
    );
    if (participant == null) {
      throw ApiException(
        message: 'Join the room before opening the live channel',
        code: 'forbidden',
      );
    }

    final channel = _channelName(cleanCode);
    final senderRole = participant.role;
    final defaultSide = participant.supportedSide == SupportedSide.right
        ? 'right'
        : 'left';

    // Start 100 ms room roar aggregator (posts roarUpdate to channel)
    RoomHub.instance.ensureAggregatorTimer(
      roomCode: cleanCode,
      onUpdate: (update) {
        try {
          unawaited(
            session.messages.postMessage(
              channel,
              update,
              scope: MessageScope.local,
            ),
          );
        } catch (_) {}
      },
    );

    final outboundController = StreamController<RoomMessage>();
    final roomEventsSub = session.messages
        .createStream<RoomMessage>(channel)
        .listen((msg) {
          if (outboundController.isClosed) return;
          // Spectators do not need fighter input/hit flood; only roomState & ping.
          if (senderRole == ParticipantRole.spectator &&
              msg.type != RoomMessageType.roomState &&
              msg.type != RoomMessageType.roarUpdate &&
              msg.type != RoomMessageType.ping) {
            return;
          }
          outboundController.add(msg);
        });

    final inboundSub = inbound.listen(
      (msg) {
        if (!RoomHub.isMessageAllowed(senderRole: senderRole, message: msg)) {
          return; // Silently drop unauthorized spoofed messages
        }

        if (msg.type == RoomMessageType.roar) {
          if (!_roarLimiter.allow('${player.token}:$cleanCode')) return;
          final level = (msg.level ?? 0.0).isFinite
              ? (msg.level ?? 0.0).clamp(0.0, 1.0)
              : 0.0;
          final side = (msg.side == 'left' || msg.side == 'right')
              ? msg.side!
              : defaultSide;
          RoomHub.instance
              .aggregatorFor(cleanCode)
              .recordRoar(token: player.token, side: side, level: level);
          return;
        }

        if (msg.type == RoomMessageType.input ||
            msg.type == RoomMessageType.guard) {
          if (!_inputLimiter.allow('${player.token}:$cleanCode')) return;
        }

        // Stamp authoritative sender role & room code before relaying!
        final sanitized = RoomMessage(
          type: msg.type,
          roomCode: cleanCode,
          senderRole: senderRole,
          seq: msg.seq,
          tick: msg.tick,
          punchKind: msg.punchKind,
          tier: msg.tier,
          level: msg.level != null && msg.level!.isFinite
              ? msg.level!.clamp(0.0, 1.0)
              : null,
          side: senderRole == ParticipantRole.player1
              ? 'left'
              : (senderRole == ParticipantRole.player2 ? 'right' : msg.side),
          damage: msg.damage != null && msg.damage!.isFinite
              ? msg.damage!.clamp(0.0, 100.0)
              : null,
          leftRoar: msg.leftRoar,
          rightRoar: msg.rightRoar,
          crowdCount: msg.crowdCount,
          text: msg.text != null && msg.text!.length > 80
              ? msg.text!.substring(0, 80)
              : msg.text,
          sentAtMs: msg.sentAtMs ?? DateTime.now().millisecondsSinceEpoch,
        );
        unawaited(
          session.messages.postMessage(
            channel,
            sanitized,
            scope: MessageScope.local,
          ),
        );
      },
      onDone: () {
        if (!outboundController.isClosed) {
          unawaited(outboundController.close());
        }
      },
      onError: (_) {
        if (!outboundController.isClosed) {
          unawaited(outboundController.close());
        }
      },
    );

    try {
      yield* outboundController.stream;
    } finally {
      if (senderRole == ParticipantRole.player1 ||
          senderRole == ParticipantRole.player2) {
        try {
          await session.messages.postMessage(
            channel,
            RoomMessage(
              type: RoomMessageType.guard,
              roomCode: cleanCode,
              senderRole: senderRole,
              seq: DateTime.now().millisecondsSinceEpoch,
              side: senderRole == ParticipantRole.player1 ? 'left' : 'right',
              text: 'on',
              sentAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
            scope: MessageScope.local,
          );
        } catch (_) {}
      }
      await inboundSub.cancel();
      await roomEventsSub.cancel();
      if (!outboundController.isClosed) {
        await outboundController.close();
      }
    }
  }

  Future<Room> _requireRoom(Session session, String cleanCode) async {
    if (cleanCode.length != 4) {
      throw ApiException(
        message: 'Room code must be 4 characters',
        code: 'bad_code',
      );
    }
    final room = await Room.db.findFirstRow(
      session,
      where: (t) => t.code.equals(cleanCode),
    );
    if (room == null) {
      throw ApiException(
        message: 'Room $cleanCode not found',
        code: 'not_found',
      );
    }
    return room;
  }

  Future<RoomSnapshot> _buildSnapshot(Session session, Room room) async {
    final participants = await RoomParticipant.db.find(
      session,
      where: (t) => t.roomId.equals(room.id!),
      orderBy: (t) => t.joinedAt,
    );
    int crowdCount = 0;
    bool p1Ready = false;
    bool p2Ready = false;
    for (final p in participants) {
      if (p.role == ParticipantRole.spectator) crowdCount++;
      if (p.role == ParticipantRole.player1 && p.isReady) p1Ready = true;
      if (p.role == ParticipantRole.player2 && p.isReady) p2Ready = true;
    }
    return RoomSnapshot(
      room: room,
      participants: participants,
      crowdCount: crowdCount,
      player1Ready: p1Ready,
      player2Ready: p2Ready,
    );
  }
}
