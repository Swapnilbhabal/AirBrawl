import 'package:airbrawl/client.dart' as app_client;
import 'package:airbrawl_client/airbrawl_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lazily initializes the Serverpod [Client] only when a backend-backed
/// feature requests it. Phases 1 and 2 never watch this at startup.
final serverpodClientProvider = FutureProvider<Client>((ref) async {
  await app_client.initializeClient();
  return app_client.client;
});
