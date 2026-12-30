/// Nexus Super Dropshipping — Contratos Unificados (Espelho 1:1 de `NexusDropshippingPhp/config/dropshipping_contracts.php`)
/// Mesmas tabelas SQL, mesmos caminhos Firebase RTDB, mesmos eventos FCM,
/// mesmos fornecedores plugáveis e mesmos provedores TTS em Flutter e PHP.

class DropshippingRouterContract {
  static const String backendFile = 'security-backend-dropshipping-flutter.php';
  static const String className = 'SecurityBackendDropshippingFlutter';
  static const String appSurface = 'flutter';
  static const String brandName = 'Nexus Super Dropshipping';
}

class DropshippingSqlTables {
  static const String suppliers = 'omni_drop_suppliers';
  static const String tokens = 'omni_drop_tokens';
  static const String products = 'omni_drop_products';
  static const String productSkus = 'omni_drop_product_skus';
  static const String orders = 'omni_drop_orders';
  static const String orderItems = 'omni_drop_order_items';
  static const String shipments = 'omni_drop_shipments';
  static const String priceRules = 'omni_drop_price_rules';
  static const String stockDriftLogs = 'omni_drop_stock_drift_logs';
  static const String ttsProviders = 'omni_drop_tts_providers';
  static const String promoBanners = 'omni_drop_promo_banners';
  static const String disputes = 'omni_drop_disputes';
  static const String auditLogs = 'omni_drop_audit_logs';
  static const String adminSessions = 'omni_drop_admin_sessions';
}

class DropshippingRtdbPaths {
  static const String carrinhosRoot = 'carrinhos';
  static const String usuariosRoot = 'usuarios';
  static const String ordersRoot = 'dropshipping/orders';
  static const String trackingRoot = 'dropshipping/tracking';
  static const String suppliersStatusRoot = 'dropshipping/suppliers_status';
  static const String promoBannersRoot = 'dropshipping/promos_banners';
  static const String ttsConfigRoot = 'dropshipping/tts_config';
  static const String alertsRoot = 'dropshipping/alerts';
  static const String webrtcCallsRoot = 'webrtc_calls';
  static const String notificacoesRoot = 'notificacoes';
  static const String offlineSyncRoot = 'offline_sync';

  static String cart(String userId) => '$carrinhosRoot/$userId';
  static String userAddress(String userId) => '$usuariosRoot/$userId/endereco';
  static String order(String orderId) => '$ordersRoot/$orderId';
  static String tracking(String orderId) => '$trackingRoot/$orderId';
  static String supplierStatus(String supplierCode) =>
      '$suppliersStatusRoot/$supplierCode';
  static String promoBanner(String bannerId) => '$promoBannersRoot/$bannerId';
  static String userAlerts(String userId) => '$alertsRoot/$userId';
  static String webrtcCall(String callId) => '$webrtcCallsRoot/$callId';
  static String userNotifications(String userId) => '$notificacoesRoot/$userId';
  static String deviceOfflineSync(String deviceId) => '$offlineSyncRoot/$deviceId';
}

class DropshippingFcmEvents {
  static const String promoBanner = 'drop_promo_banner';
  static const String priceDrop = 'drop_price_drop';
  static const String abandonedCart = 'drop_abandoned_cart';
  static const String orderStatus = 'drop_order_status';
  static const String trackingUpdate = 'drop_tracking_update';
  static const String lowStock = 'drop_low_stock';
  static const String webrtcCall = 'drop_webrtc_call';
  static const String weatherOffer = 'drop_weather_offer';
}

class DropshippingBackendMethods {
  static const String bootstrapSchema = 'drop_bootstrap_schema';
  static const String adminWpLogin = 'drop_admin_wp_login';
  static const String adminValidateSession = 'drop_admin_validate_session';
  static const String adminLogout = 'drop_admin_logout';

  // Fornecedores e Tokens (Auto-Refresh AliExpress + CJ + multi-fornecedores)
  static const String suppliersList = 'drop_suppliers_list';
  static const String suppliersSave = 'drop_suppliers_save';
  static const String tokenStatus = 'drop_token_status';
  static const String tokenRefresh = 'drop_token_refresh';
  static const String tokenExchangeCode = 'drop_token_exchange_code';
  static const String refreskTokenAliexpress = 'refreskTokenAliexpress';

  // Catálogo, SKU, Frete, Pedidos e Rastreio
  static const String catalogSearch = 'drop_catalog_search';
  static const String productDetails = 'drop_product_details';
  static const String freightQuote = 'drop_freight_quote';
  static const String productImport = 'drop_product_import';
  static const String priceRulesList = 'drop_price_rules_list';
  static const String priceRulesSave = 'drop_price_rules_save';
  static const String orderCreate = 'drop_order_create';
  static const String orderFulfill = 'drop_order_fulfill';
  static const String orderList = 'drop_order_list';
  static const String trackingSync = 'drop_tracking_sync';
  static const String disputeSubmit = 'drop_dispute_submit';
  static const String stockDriftCheck = 'drop_stock_drift_check';

  // TTS + FCM + Banners Promocionais
  static const String ttsListProviders = 'drop_tts_list_providers';
  static const String ttsSaveProvider = 'drop_tts_save_provider';
  static const String ttsSynthesize = 'drop_tts_synthesize';
  static const String promoBannerList = 'drop_promo_banner_list';
  static const String promoBannerPublish = 'drop_promo_banner_publish';
  static const String fcmSaveConfig = 'drop_fcm_save_config';
  static const String fcmSendPush = 'drop_fcm_send_push';

  // Fase 4: Motores Estendidos Adaptados
  static const String webrtcCreateCall = 'drop_webrtc_create_call';
  static const String webrtcSignal = 'drop_webrtc_signal';
  static const String webrtcEndCall = 'drop_webrtc_end_call';
  static const String weatherRecommendations = 'drop_weather_recommendations';
  static const String hardwareLabelPayload = 'drop_hardware_label_payload';
  static const String offlineSyncPush = 'drop_offline_sync_push';
  static const String offlineSyncPull = 'drop_offline_sync_pull';
  static const String rbacCheckPermission = 'drop_rbac_check_permission';
  static const String auditLogsList = 'drop_audit_logs_list';
  static const String biDashboardSummary = 'drop_bi_dashboard_summary';
  static const String biExportCsv = 'drop_bi_export_csv';
  static const String marketingChannelsList = 'drop_marketing_channels_list';
  static const String marketingCampaignDispatch = 'drop_marketing_campaign_dispatch';
  static const String aiCopyAndPromo = 'drop_ai_copy_and_promo';

  // Vault unificado de APIs plugáveis (Gateways, IAs, Mapas, Traduções, Firebase, Marketing)
  static const String apiRegistryList = 'drop_api_registry_list';
  static const String apiRegistrySave = 'drop_api_registry_save';
}

class DropshippingSupplierIds {
  static const List<String> all = [
    'aliexpress',
    'cj_dropshipping',
    'dsers',
    'zendrop',
    'spocket',
    'autods',
    'printful',
    'printify',
    'gelato',
    'bigbuy',
    'syncee',
    'modalyst',
    'doba',
    'wholesale2b',
    'hypersku',
    'eprolo',
    'wiio',
    'dhgate',
    'banggood',
    'alibaba_1688',
    'mercadolivre',
    'shopee',
    'amazon_spapi',
    'shein_partner',
    'temu_partner',
    'shopify_storefront',
    'woocommerce_rest',
    'tiktok_shop',
    'ebay_browse',
    'etsy_openapi',
    'walmart_marketplace',
    'allegro_pl',
    'cdiscount_octopia',
    'magalu_open',
    'vtex_catalog',
    'nuvemshop_tiendanube',
    'tiny_erp',
    'bling_erp',
    'gooten',
    'spod_spreadconnect',
    'prodigi',
    'lulu_print',
  ];
}

class DropshippingTtsProviderIds {
  static const List<String> all = [
    'native_device',
    'google_cloud_tts',
    'elevenlabs',
    'openai_tts',
    'azure_speech',
    'amazon_polly',
    'cartesia_tts',
  ];
}

class DropshippingOrderStatuses {
  static const String pendingPayment = 'PENDING_PAYMENT';
  static const String paid = 'PAID';
  static const String queuedFulfillment = 'QUEUED_FULFILLMENT';
  static const String orderedSupplier = 'ORDERED_SUPPLIER';
  static const String inTransit = 'IN_TRANSIT';
  static const String customsHold = 'CUSTOMS_HOLD';
  static const String delivered = 'DELIVERED';
  static const String cancelled = 'CANCELLED';
  static const String disputed = 'DISPUTED';
  static const String refunded = 'REFUNDED';
}

class DropshippingPalette {
  static const int neonCyanHex = 0xFF00FFCC;
  static const int bgDarkHex = 0xFF050505;
  static const int surfaceDarkHex = 0xFF111111;
  static const int borderDarkHex = 0xFF1A1A1A;
  static const int textMainHex = 0xFFFFFFFF;
  static const int textMutedHex = 0xFF8A92A6;
}
