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
    return AppConfigWidget(apiUrl: effectiveApiUrl);
  }
}

extension on ServerConfig {
  Uri get apiUrl => Uri(
    scheme: publicScheme,
    host: publicHost,
    port: publicPort,
  );
}
