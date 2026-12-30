import '../config/dropshipping_contracts.dart';
import 'backend_service.dart';

/// Ponte unificada dos motores estendidos da Fase 4 — Espelho 1:1 de
/// `NexusDropshippingPhp/services/dropshipping_extended_service.php`.
/// Reutiliza `OmniBackendService.executar()` sem duplicar lógica dos motores
/// já existentes (WebRTC, TTS, Marketing 31 canais, Hardware, Localização).
class DropshippingExtendedService {
  final OmniBackendService backend;

  DropshippingExtendedService(this.backend);

  static const Map<String, List<String>> rolePermissions = {
    'visitor': ['catalog.view', 'weather.view', 'label.preview'],
    'buyer': [
      'catalog.view',
      'weather.view',
      'cart.manage',
      'order.create',
      'order.view_own',
      'dispute.submit',
      'webrtc.call_support',
      'offline.sync',
      'label.preview',
    ],
    'reseller': [
      'catalog.view',
      'weather.view',
      'cart.manage',
      'order.create',
      'order.view_own',
      'dispute.submit',
      'webrtc.call_support',
      'offline.sync',
      'label.preview',
      'marketing.view',
      'marketing.dispatch_own',
      'ai.copy',
    ],
    'moderator': [
      'catalog.view',
      'weather.view',
      'order.view_all',
      'dispute.review',
      'webrtc.call_support',
      'audit.view',
      'bi.view',
      'marketing.view',
      'label.preview',
      'ai.copy',
    ],
    'owner': ['*'],
  };

  static const List<String> sensitiveActions = [
    'payout.update',
    'supplier.credentials_save',
    'price_rule.save',
    'cashier.close',
    'high_value_order.approve',
    'owner.security_change',
  ];

  /// Validação local de dígito verificador EAN-13 (paridade exata com PHP).
  static bool validateEan13(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 13) return false;
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = int.parse(digits[i]);
      sum += (i % 2 == 0) ? d : (d * 3);
    }
    final check = (10 - (sum % 10)) % 10;
    return check == int.parse(digits[12]);
  }

  /// Neutraliza injeção de fórmulas ao exportar planilhas CSV/Excel.
  static String sanitizeCsvCell(String value) {
    var safe = value;
    if (safe.isNotEmpty && RegExp(r'^[=+\-@\t\r]').hasMatch(safe)) {
      safe = "'$safe";
    }
    final escaped = safe.replaceAll('"', '""');
    return '"$escaped"';
  }

  /// Avaliação RBAC local (espelha `DropshippingExtendedService::checkRbacPermission`).
  static Map<String, dynamic> checkRbacLocal(String role, String permission) {
    final r = role.trim().toLowerCase();
    final p = permission.trim().toLowerCase();
    final allowed = rolePermissions[r] ?? rolePermissions['visitor']!;
    final granted = allowed.contains('*') || allowed.contains(p);
    return {
      'role': r.isEmpty ? 'visitor' : r,
      'permission': p,
      'granted': granted,
      'requires_biometric_or_2fa': sensitiveActions.contains(p),
    };
  }

  Future<Map<String, dynamic>> createSupportCall({
    required String callerId,
    String calleeId = 'owner_support',
    String callType = 'audio',
    String orderCode = '',
    String sdpOffer = '',
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.webrtcCreateCall,
        arguments: {
          'caller_id': callerId,
          'callee_id': calleeId,
          'call_type': callType,
          'order_code': orderCode,
          'sdp_offer': sdpOffer,
          'surface': DropshippingRouterContract.appSurface,
        },
      );

  Future<Map<String, dynamic>> sendWebrtcSignal({
    required String callId,
    required String signalType,
    String sdp = '',
    String candidate = '',
    String sdpMid = '',
    String fromId = '',
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.webrtcSignal,
        arguments: {
          'call_id': callId,
          'signal_type': signalType,
          'sdp': sdp,
          'candidate': candidate,
          'sdp_mid': sdpMid,
          'from_id': fromId,
        },
      );

  Future<Map<String, dynamic>> endWebrtcCall({
    required String callId,
    String reason = 'hangup',
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.webrtcEndCall,
        arguments: {'call_id': callId, 'reason': reason},
      );

  Future<Map<String, dynamic>> fetchWeatherRecommendations({
    double? lat,
    double? lon,
    double? tempC,
    double rainMm = 0,
    double humidityPct = 55,
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.weatherRecommendations,
        arguments: {
          if (lat != null) 'lat': lat,
          if (lon != null) 'lon': lon,
          if (tempC != null) 'temp_c': tempC,
          'rain_mm': rainMm,
          'humidity_pct': humidityPct,
        },
      );

  Future<Map<String, dynamic>> buildShippingLabel({
    required String orderCode,
    required String recipientName,
    String address = '',
    String ean13 = '',
    String carrier = 'Correios / 17TRACK',
    String trackingCode = '',
    double weightGrams = 350,
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.hardwareLabelPayload,
        arguments: {
          'order_code': orderCode,
          'recipient_name': recipientName,
          'address': address,
          'ean13': ean13,
          'carrier': carrier,
          'tracking_code': trackingCode,
          'weight_grams': weightGrams,
        },
      );

  Future<Map<String, dynamic>> pushOfflineQueue({
    required String deviceId,
    required List<Map<String, dynamic>> items,
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.offlineSyncPush,
        arguments: {'device_id': deviceId, 'items': items},
      );

  Future<Map<String, dynamic>> pullOfflineQueue(String deviceId) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.offlineSyncPull,
        arguments: {'device_id': deviceId},
      );

  Future<Map<String, dynamic>> fetchBiSummary() =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.biDashboardSummary,
      );

  Future<Map<String, dynamic>> exportOrdersCsv({int limit = 200}) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.biExportCsv,
        arguments: {'limit': limit},
      );

  Future<Map<String, dynamic>> listAuditLogs({int limit = 50}) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.auditLogsList,
        arguments: {'limit': limit},
      );

  Future<Map<String, dynamic>> listMarketingChannels() =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.marketingChannelsList,
      );

  Future<Map<String, dynamic>> dispatchMarketingCampaign({
    required List<String> channelIds,
    required String title,
    required String copy,
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.marketingCampaignDispatch,
        arguments: {
          'channel_ids': channelIds,
          'title': title,
          'copy': copy,
        },
      );

  Future<Map<String, dynamic>> generateAiCopy({
    required String productTitle,
    double salePrice = 0,
    bool freeShipping = false,
    String weatherTrigger = '',
    bool enableTtsVoice = false,
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.aiCopyAndPromo,
        arguments: {
          'product_title': productTitle,
          'sale_price': salePrice,
          'free_shipping': freeShipping,
          'weather_trigger': weatherTrigger,
          'enable_tts_voice': enableTtsVoice,
        },
      );

  Future<Map<String, dynamic>> synthesizeTts({
    required String text,
    String providerCode = '',
    String locale = 'pt-BR',
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.ttsSynthesize,
        arguments: {
          'text': text,
          'provider_code': providerCode,
          'locale': locale,
        },
      );

  Future<Map<String, dynamic>> sendFcmPush({
    required String title,
    required String body,
    String event = DropshippingFcmEvents.promoBanner,
    String userId = '',
    bool enableTtsVoice = false,
    String ttsProviderCode = 'native_device',
  }) =>
      backend.dropshippingExecutar(
        targetMethod: DropshippingBackendMethods.fcmSendPush,
        arguments: {
          'title': title,
          'body': body,
          'event': event,
          'user_id': userId,
          'enable_tts_voice': enableTtsVoice,
          'tts_provider_code': ttsProviderCode,
        },
      );
}
