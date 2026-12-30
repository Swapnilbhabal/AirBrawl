import 'package:serverpod/serverpod.dart';

import '../../services/lan_network.dart';

class AppConfigWidget extends JsonWidget {
  final String apiUrl;

  AppConfigWidget({
    required this.apiUrl,
  }) : super(object: {'apiUrl': apiUrl});
}

class AppConfigRoute extends WidgetRoute {
  final String _configuredApiUrl;
  final bool isDevelopmentMode;

  AppConfigRoute({
    required final ServerConfig apiConfig,
    this.isDevelopmentMode = false,
  }) : _configuredApiUrl = apiConfig.apiUrl.toString();

  @override
  Future<WebWidget> build(Session session, Request request) async {
    final hostHeader = request.headers['host']?.firstOrNull ?? request.url.host;
    final effectiveApiUrl = LanNetwork.resolveApiUrlForRequest(
      configuredApiUrl: _configuredApiUrl,
      requestHost: hostHeader,
      isDevelopmentMode: isDevelopmentMode,
    );
    if (!isDevelopmentMode) {
      final parsed = Uri.tryParse(effectiveApiUrl);
      if (effectiveApiUrl.trim().isEmpty ||
          parsed == null ||
          parsed.host.isEmpty ||
          LanNetwork.isLocalhost(parsed.host) ||
          LanNetwork.isPlaceholderHost(parsed.host) ||
          LanNetwork.isPrivateLanIpv4(parsed.host)) {
        session.log(
          'AppConfigRoute refused to serve invalid production API URL '
          '"$_configuredApiUrl" for host "$hostHeader". '
          'Check apiServer.publicHost config.',
          level: LogLevel.error,
        );
        throw StateError(
          'Production API URL is not configured for host "$hostHeader".',
        );
      }
    }
    return AppConfigWidget(apiUrl: effectiveApiUrl);
  }
}

extension on ServerConfig {
  Uri get apiUrl => Uri(
    scheme: publicScheme,
    host: publicHost,
    port: publicPort,
    path: '/',
  );
}
