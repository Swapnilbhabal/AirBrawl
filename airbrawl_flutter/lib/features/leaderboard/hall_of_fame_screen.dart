import 'package:airbrawl/providers/backend_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Real PostgreSQL Hall of Fame (`/hall`) showing top 10 server-computed scores.
/// Zero fake rows: shows loading, error with retry, and friendly empty state.
class HallOfFameScreen extends ConsumerWidget {
  const HallOfFameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scoresAsync = ref.watch(topScoresProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('HALL OF FAME'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(topScoresProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(topScoresProvider);
          await ref.read(topScoresProvider.future);
        },
        child: scoresAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.all(24),
            children: <Widget>[
              const SizedBox(height: 80),
              const Icon(Icons.cloud_off_rounded, size: 52),
              const SizedBox(height: 12),
              const Text(
                'Could not reach the Hall of Fame server.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
              const SizedBox(height: 16),
              Center(
                child: ElevatedButton.icon(
                  onPressed: () => ref.invalidate(topScoresProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ),
          data: (entries) {
            if (entries.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const <Widget>[
                  SizedBox(height: 90),
                  Icon(Icons.emoji_events_outlined, size: 64),
                  SizedBox(height: 12),
                  Text(
                    'Be the first in the Hall of Fame!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Finish a Practice or Arena match to claim #1.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              );
            }

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final e = entries[index];
                    final rank = index + 1;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            '#$rank',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        title: Text(
                          e.playerName,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text('${e.wins} wins • ${e.matches} matches'),
                        trailing: Text(
                          '${e.bestScore} PTS',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
