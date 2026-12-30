import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/dropshipping_contracts.dart';
import '../config/omni_theme.dart';
import '../providers/omni_driver_provider.dart';
import '../services/sound_service.dart';

/// Aba Exclusiva do Dono — Nexus Super Dropshipping
/// Centraliza TODAS as APIs plugáveis com criptografia server-side:
///  - 42 fornecedores plugáveis + auto-refresh AliExpress / CJ Dropshipping
///  - 7 motores de síntese de voz (TTS gratuitos e pagos)
///  - Configuração FCM e disparo em tempo real de banners promocionais (RTDB + FCM)
///  - Cofre de APIs Externas: Gateways, IAs, Mapas, Traduções, Firebase Core e 31 Canais de Marketing
///
/// Regras de segurança:
///  - Campos de segredo/token/chave iniciam ocultos (obscureText: true) com botão Mostrar/Ocultar.
///  - Nunca pré-preenche segredos completos; exibe apenas máscara parcial (••••1234).
///  - Limpa os campos de segredo e volta ao modo oculto após salvar com sucesso.
class OwnerDropshippingTab extends StatefulWidget {
  const OwnerDropshippingTab({super.key});

  @override
  State<OwnerDropshippingTab> createState() => _OwnerDropshippingTabState();
}

class _OwnerDropshippingTabState extends State<OwnerDropshippingTab> {
  bool _loading = false;
  bool _busy = false;
  bool _masterKeyConfigured = true;
  String? _feedback;
  bool _feedbackIsError = false;

  final _filterCtrl = TextEditingController();
  String _filterQuery = '';

  final _marketingFilterCtrl = TextEditingController();
  String _marketingFilterQuery = '';

  final _bannerTitleCtrl = TextEditingController();
  final _bannerMessageCtrl = TextEditingController();
  final _bannerCodeCtrl = TextEditingController();
  final _bannerDiscountCtrl = TextEditingController();
  final _bannerImageCtrl = TextEditingController();
  bool _bannerEnableTts = true;

  final _fcmProjectCtrl = TextEditingController();
  final _fcmTopicCtrl = TextEditingController();
  final _fcmSaJsonCtrl = TextEditingController();
  bool _fcmVoicePromos = true;

  List<Map<String, dynamic>> _suppliers = [];
  List<Map<String, dynamic>> _ttsProviders = [];
  List<Map<String, dynamic>> _banners = [];
  Map<String, Map<String, dynamic>> _vaultCategories = {};

  /// Controla visibilidade de cada campo secreto (default: true = oculto).
  final Map<String, bool> _obscuredFields = {};

  final Map<String, Map<String, TextEditingController>> _supplierCredCtrls = {};
  final Map<String, TextEditingController> _supplierApiCtrls = {};
  final Map<String, TextEditingController> _supplierTokenUrlCtrls = {};
  final Map<String, TextEditingController> _aliAuthCodeCtrls = {};

  final Map<String, Map<String, TextEditingController>> _ttsCredCtrls = {};
  final Map<String, TextEditingController> _ttsVoiceCtrls = {};
  final Map<String, TextEditingController> _ttsLocaleCtrls = {};

  final Map<String, Map<String, TextEditingController>> _vaultCredCtrls = {};
  final Map<String, TextEditingController> _vaultEndpointCtrls = {};
  final Map<String, TextEditingController> _vaultWebhookCtrls = {};
  final Map<String, TextEditingController> _vaultModelCtrls = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    _marketingFilterCtrl.dispose();
    _bannerTitleCtrl.dispose();
    _bannerMessageCtrl.dispose();
    _bannerCodeCtrl.dispose();
    _bannerDiscountCtrl.dispose();
    _bannerImageCtrl.dispose();
    _fcmProjectCtrl.dispose();
    _fcmTopicCtrl.dispose();
    _fcmSaJsonCtrl.dispose();
    for (final m in _supplierCredCtrls.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    for (final c in _supplierApiCtrls.values) {
      c.dispose();
    }
    for (final c in _supplierTokenUrlCtrls.values) {
      c.dispose();
    }
    for (final c in _aliAuthCodeCtrls.values) {
      c.dispose();
    }
    for (final m in _ttsCredCtrls.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    for (final c in _ttsVoiceCtrls.values) {
      c.dispose();
    }
    for (final c in _ttsLocaleCtrls.values) {
      c.dispose();
    }
    for (final m in _vaultCredCtrls.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    for (final c in _vaultEndpointCtrls.values) {
      c.dispose();
    }
    for (final c in _vaultWebhookCtrls.values) {
      c.dispose();
    }
    for (final c in _vaultModelCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _setMsg(String msg, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = msg;
      _feedbackIsError = isError;
    });
  }

  bool _isObscured(String key) => _obscuredFields[key] ?? true;

  void _toggleObscured(String key) {
    setState(() {
      _obscuredFields[key] = !_isObscured(key);
    });
  }

  void _clearAndReobscure(String keyPrefix, Map<String, TextEditingController>? ctrls) {
    if (ctrls == null) return;
    for (final e in ctrls.entries) {
      e.value.clear();
      _obscuredFields['$keyPrefix:${e.key}'] = true;
    }
  }

  Widget _buildSecretField({
    required String fieldKey,
    required TextEditingController controller,
    required String label,
    String? hintText,
  }) {
    final obscured = _isObscured(fieldKey);
    return TextField(
      controller: controller,
      obscureText: obscured,
      enableSuggestions: false,
      autocorrect: false,
      style: OmniTheme.monoStyle(fontSize: 11, color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        suffixIcon: IconButton(
          tooltip: obscured ? 'Mostrar' : 'Ocultar',
          onPressed: () => _toggleObscured(fieldKey),
          icon: Icon(
            obscured ? Icons.visibility_rounded : Icons.visibility_off_rounded,
            size: 18,
            color: OmniTheme.neonCyan,
          ),
        ),
      ),
    );
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final backend = context.read<OmniDriverProvider>().backend;
      final supRes = await backend.dropListSuppliers();
      final ttsRes = await backend.dropListTtsProviders();
      final bnrRes = await backend.dropListPromoBanners();
      final regRes = await backend.dropListApiRegistry();

      if (supRes['success'] == true && supRes['data']?['suppliers'] is List) {
        _suppliers = (supRes['data']['suppliers'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        // Fallback de visualização com os 42 IDs oficiais caso backend esteja offline
        _suppliers = DropshippingSupplierIds.all
            .map((code) => <String, dynamic>{
                  'supplier_code': code,
                  'display_name': code.replaceAll('_', ' ').toUpperCase(),
                  'avatar_nome': code.toUpperCase(),
                  'is_enabled': code == 'aliexpress' || code == 'cj_dropshipping',
                  'is_sandbox': false,
                  'auto_refresh': code == 'aliexpress' || code == 'cj_dropshipping',
                  'api_base_url': '',
                  'token_url': '',
                  'fields': const <String>[],
                  'configured_fields': <String, dynamic>{},
                })
            .toList();
      }

      if (ttsRes['success'] == true && ttsRes['data']?['providers'] is List) {
        _ttsProviders = (ttsRes['data']['providers'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        _ttsProviders = DropshippingTtsProviderIds.all
            .map((code) => <String, dynamic>{
                  'provider_code': code,
                  'display_name': code.replaceAll('_', ' ').toUpperCase(),
                  'pricing_tier': code == 'native_device' ? 'free' : 'paid',
                  'is_enabled': code == 'native_device',
                  'is_default': code == 'native_device',
                  'default_voice': '',
                  'default_locale': 'pt-BR',
                  'fields': const <String>[],
                  'configured_fields': <String, dynamic>{},
                })
            .toList();
      }

      if (bnrRes['success'] == true && bnrRes['data']?['banners'] is List) {
        _banners = (bnrRes['data']['banners'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      if (regRes['success'] == true && regRes['data'] is Map) {
        final data = Map<String, dynamic>.from(regRes['data'] as Map);
        if (data['master_key_configured'] is bool) {
          _masterKeyConfigured = data['master_key_configured'] as bool;
        }
        final catsRaw = data['categories'];
        if (catsRaw is Map) {
          final parsed = <String, Map<String, dynamic>>{};
          catsRaw.forEach((k, v) {
            if (v is Map) {
              parsed[k.toString()] = Map<String, dynamic>.from(v);
            }
          });
          _vaultCategories = parsed;
        }
      }
    } catch (e) {
      _setMsg('Falha ao carregar painel Dropshipping: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSupplier(Map<String, dynamic> sup) async {
    final code = (sup['supplier_code'] ?? '').toString();
    final backend = context.read<OmniDriverProvider>().backend;
    final creds = <String, String>{};
    final map = _supplierCredCtrls[code];
    if (map != null) {
      for (final e in map.entries) {
        if (e.value.text.trim().isNotEmpty) {
          creds[e.key] = e.value.text.trim();
        }
      }
    }
    setState(() => _busy = true);
    try {
      final res = await backend.dropSaveSupplier(
        supplierCode: code,
        isEnabled: sup['is_enabled'] == true,
        isSandbox: sup['is_sandbox'] == true,
        apiBaseUrl: _supplierApiCtrls[code]?.text.trim(),
        tokenUrl: _supplierTokenUrlCtrls[code]?.text.trim(),
        credentials: creds,
      );
      if (res['success'] == true) {
        _clearAndReobscure('sup:$code', map);
        await OmniSoundService.playSuccess();
        _setMsg('Configurações de "$code" salvas com segurança no servidor!');
        await _loadAll();
      } else {
        _setMsg((res['error'] ?? 'Erro ao salvar fornecedor.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshToken(String code) async {
    final backend = context.read<OmniDriverProvider>().backend;
    setState(() => _busy = true);
    try {
      final res = await backend.dropRefreshSupplierToken(code);
      if (res['success'] == true) {
        final exp = res['data']?['status']?['access_expires_at'] ?? '-';
        await OmniSoundService.playSuccess();
        _setMsg('Token $code renovado! Expira em: $exp');
        await _loadAll();
      } else {
        _setMsg((res['error'] ?? 'Falha ao renovar token $code.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exchangeAliCode(String code) async {
    final authCode = _aliAuthCodeCtrls[code]?.text.trim() ?? '';
    if (authCode.isEmpty) {
      _setMsg('Informe o authorization code do AliExpress.', isError: true);
      return;
    }
    final backend = context.read<OmniDriverProvider>().backend;
    setState(() => _busy = true);
    try {
      final res = await backend.dropExchangeAliExpressCode(authCode);
      if (res['success'] == true) {
        _aliAuthCodeCtrls[code]?.clear();
        _obscuredFields['sup:$code:oauth_code'] = true;
        await OmniSoundService.playSuccess();
        _setMsg('Autorização OAuth AliExpress concluída!');
        await _loadAll();
      } else {
        _setMsg((res['error'] ?? 'Falha na troca do código OAuth.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveTts(Map<String, dynamic> tts) async {
    final code = (tts['provider_code'] ?? '').toString();
    final backend = context.read<OmniDriverProvider>().backend;
    final creds = <String, String>{};
    final map = _ttsCredCtrls[code];
    if (map != null) {
      for (final e in map.entries) {
        if (e.value.text.trim().isNotEmpty) creds[e.key] = e.value.text.trim();
      }
    }
    setState(() => _busy = true);
    try {
      final res = await backend.dropSaveTtsProvider(
        providerCode: code,
        isEnabled: tts['is_enabled'] == true,
        isDefault: tts['is_default'] == true,
        defaultVoice: _ttsVoiceCtrls[code]?.text.trim(),
        defaultLocale: _ttsLocaleCtrls[code]?.text.trim(),
        credentials: creds,
      );
      if (res['success'] == true) {
        _clearAndReobscure('tts:$code', map);
        await OmniSoundService.playSuccess();
        _setMsg('Configurações TTS "$code" salvas e sincronizadas!');
        await _loadAll();
      } else {
        _setMsg((res['error'] ?? 'Erro ao salvar TTS.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveVaultApi(String category, Map<String, dynamic> api) async {
    final code = (api['api_code'] ?? '').toString();
    final keyId = '$category:$code';
    final backend = context.read<OmniDriverProvider>().backend;
    final creds = <String, String>{};
    final map = _vaultCredCtrls[keyId];
    if (map != null) {
      for (final e in map.entries) {
        if (e.value.text.trim().isNotEmpty) {
          creds[e.key] = e.value.text.trim();
        }
      }
    }
    setState(() => _busy = true);
    try {
      final res = await backend.dropSaveApiRegistry(
        category: category,
        apiCode: code,
        isEnabled: api['is_enabled'] == true,
        isSandbox: api['is_sandbox'] == true,
        endpointUrl: _vaultEndpointCtrls[keyId]?.text.trim(),
        webhookUrl: _vaultWebhookCtrls[keyId]?.text.trim(),
        model: _vaultModelCtrls[keyId]?.text.trim(),
        credentials: creds,
      );
      if (res['success'] == true) {
        _clearAndReobscure('vault:$keyId', map);
        await OmniSoundService.playSuccess();
        _setMsg('Configurações de "$code" salvas no cofre criptografado!');
        await _loadAll();
      } else {
        _setMsg((res['error'] ?? 'Erro ao salvar configurações da API.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publishBanner() async {
    final title = _bannerTitleCtrl.text.trim();
    final msg = _bannerMessageCtrl.text.trim();
    if (title.isEmpty || msg.isEmpty) {
      _setMsg('Preencha título e mensagem do banner promocional.', isError: true);
      return;
    }
    final backend = context.read<OmniDriverProvider>().backend;
    setState(() => _busy = true);
    try {
      final res = await backend.dropPublishPromoBanner({
        'title': title,
        'message': msg,
        'discount_code': _bannerCodeCtrl.text.trim(),
        'discount_percent': double.tryParse(_bannerDiscountCtrl.text.replaceAll(',', '.')),
        'image_url': _bannerImageCtrl.text.trim(),
        'enable_tts_voice': _bannerEnableTts,
        'origin_type': 'owner',
      });
      if (res['success'] == true) {
        await OmniSoundService.playSuccess();
        _setMsg('Banner publicado em tempo real (RTDB + FCM)!');
        _bannerTitleCtrl.clear();
        _bannerMessageCtrl.clear();
        await _loadAll();
      } else {
        _setMsg((res['error'] ?? 'Erro ao publicar banner.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveFcm() async {
    final backend = context.read<OmniDriverProvider>().backend;
    setState(() => _busy = true);
    try {
      final res = await backend.dropSaveFcmConfig({
        'project_id': _fcmProjectCtrl.text.trim(),
        'default_topic': _fcmTopicCtrl.text.trim(),
        'service_account_json': _fcmSaJsonCtrl.text.trim(),
        'enable_voice_promos': _fcmVoicePromos,
      });
      if (res['success'] == true) {
        _fcmSaJsonCtrl.clear();
        _obscuredFields['fcm:sa_json'] = true;
        await OmniSoundService.playSuccess();
        _setMsg('Configurações FCM salvas com segurança!');
      } else {
        _setMsg((res['error'] ?? 'Erro ao salvar FCM.').toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildVaultSection(String catKey, Map<String, dynamic> catData) {
    final label = (catData['label'] ?? catKey).toString();
    final rawItems = catData['items'] is List
        ? (catData['items'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final mq = _marketingFilterQuery.trim().toLowerCase();
    final items = catKey == 'marketing' && mq.isNotEmpty
        ? rawItems.where((api) {
            final hay = '${api['api_code']} ${api['display_name']} ${api['group']}'.toLowerCase();
            return hay.contains(mq);
          }).toList()
        : rawItems;

    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: OmniTheme.neonCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OmniPillBadge(
            text: '${label.toUpperCase()} (${rawItems.length})',
            color: catKey == 'gateways'
                ? OmniTheme.amber400
                : (catKey == 'ai' ? OmniTheme.neonCyan : OmniTheme.neonEmerald),
            icon: catKey == 'gateways'
                ? Icons.payments_rounded
                : (catKey == 'ai'
                    ? Icons.psychology_rounded
                    : (catKey == 'maps'
                        ? Icons.map_rounded
                        : (catKey == 'translation'
                            ? Icons.translate_rounded
                            : (catKey == 'firebase'
                                ? Icons.local_fire_department_rounded
                                : Icons.campaign_rounded)))),
          ),
          if (catKey == 'marketing') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _marketingFilterCtrl,
              onChanged: (v) => setState(() => _marketingFilterQuery = v),
              style: const TextStyle(color: Colors.white, fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'Filtrar canal de marketing (Meta, Google Ads, Hotmart...)',
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: OmniTheme.neonCyan),
              ),
            ),
          ],
          const SizedBox(height: 8),
          ...items.map((api) {
            final code = (api['api_code'] ?? '').toString();
            final keyId = '$catKey:$code';
            final fields = api['fields'] is List
                ? (api['fields'] as List).map((e) => e.toString()).toList()
                : const <String>[];
            final masked = api['configured_fields'] is Map
                ? Map<String, dynamic>.from(api['configured_fields'] as Map)
                : <String, dynamic>{};

            _vaultEndpointCtrls.putIfAbsent(
              keyId,
              () => TextEditingController(text: (api['endpoint_url'] ?? '').toString()),
            );
            _vaultWebhookCtrls.putIfAbsent(
              keyId,
              () => TextEditingController(text: (api['webhook_url'] ?? '').toString()),
            );
            _vaultModelCtrls.putIfAbsent(
              keyId,
              () => TextEditingController(text: (api['model'] ?? '').toString()),
            );
            final credMap = _vaultCredCtrls.putIfAbsent(
              keyId,
              () => <String, TextEditingController>{},
            );
            for (final f in fields) {
              credMap.putIfAbsent(f, () => TextEditingController());
            }

            return Card(
              color: const Color(0xFF0A0A0A),
              margin: const EdgeInsets.only(top: 8),
              child: ExpansionTile(
                iconColor: OmniTheme.neonCyan,
                collapsedIconColor: OmniTheme.slate400,
                title: Text(
                  (api['display_name'] ?? code).toString(),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                subtitle: Text(
                  '$code • ${api['is_enabled'] == true ? 'ATIVO' : 'INATIVO'}${api['has_credentials'] == true ? ' • CRED. SALVAS' : ''}',
                  style: OmniTheme.monoStyle(fontSize: 10, color: OmniTheme.slate400),
                ),
                childrenPadding: const EdgeInsets.all(12),
                children: [
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: OmniTheme.neonEmerald,
                    value: api['is_enabled'] == true,
                    onChanged: (v) => setState(() => api['is_enabled'] = v),
                    title: const Text('Usar esta API', style: TextStyle(fontSize: 12, color: Colors.white)),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: OmniTheme.amber400,
                    value: api['is_sandbox'] == true,
                    onChanged: (v) => setState(() => api['is_sandbox'] = v),
                    title: const Text('Modo Sandbox', style: TextStyle(fontSize: 12, color: Colors.white)),
                  ),
                  TextField(
                    controller: _vaultEndpointCtrls[keyId],
                    style: const TextStyle(color: Colors.white, fontSize: 11.5),
                    decoration: const InputDecoration(labelText: 'Endpoint URL'),
                  ),
                  if (catKey == 'gateways') ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _vaultWebhookCtrls[keyId],
                      style: const TextStyle(color: Colors.white, fontSize: 11.5),
                      decoration: const InputDecoration(labelText: 'Webhook URL'),
                    ),
                  ],
                  if (catKey == 'ai') ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _vaultModelCtrls[keyId],
                      style: const TextStyle(color: Colors.white, fontSize: 11.5),
                      decoration: const InputDecoration(labelText: 'Modelo Padrão'),
                    ),
                  ],
                  ...fields.map((f) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _buildSecretField(
                          fieldKey: 'vault:$keyId:$f',
                          controller: credMap[f]!,
                          label: f,
                          hintText: (masked[f] ?? '').toString().isNotEmpty
                              ? '${masked[f]} (em branco mantém)'
                              : 'Não configurado',
                        ),
                      )),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : () => _saveVaultApi(catKey, api),
                      icon: const Icon(Icons.save_rounded, size: 15),
                      label: const Text('Salvar configurações', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: OmniTheme.neonCyan),
      );
    }

    final q = _filterQuery.trim().toLowerCase();
    final filtered = _suppliers.where((s) {
      if (q.isEmpty) return true;
      final hay = '${s['supplier_code']} ${s['display_name']} ${s['avatar_nome']}'.toLowerCase();
      return hay.contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (!_masterKeyConfigured)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: OmniTheme.neonCardDecoration(borderColor: OmniTheme.amber400),
            child: const Text(
              'Atenção: OMNI_DROP_MASTER_KEY não está configurada no servidor. Defina-a em wp-config.php ou variável de ambiente fora do Git antes de salvar novas credenciais.',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: OmniTheme.amber400),
            ),
          ),
        if (_feedback != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: OmniTheme.neonCardDecoration(
              borderColor: _feedbackIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
            ),
            child: Text(
              _feedback!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _feedbackIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
              ),
            ),
          ),

        // 1. Fornecedores Plugáveis + Auto-Refresh de Token
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(active: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OmniPillBadge(
                    text: 'FORNECEDORES DROPSHIPPING (${_suppliers.length})',
                    color: OmniTheme.neonCyan,
                    icon: Icons.storefront_rounded,
                  ),
                  IconButton(
                    onPressed: _busy ? null : _loadAll,
                    icon: const Icon(Icons.refresh_rounded, color: OmniTheme.neonCyan),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _filterCtrl,
                onChanged: (v) => setState(() => _filterQuery = v),
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(
                  labelText: 'Filtrar fornecedor (AliExpress, CJ, Printful...)',
                  prefixIcon: Icon(Icons.search_rounded, size: 18, color: OmniTheme.neonCyan),
                ),
              ),
              const SizedBox(height: 8),
              ...filtered.map((sup) {
                final code = (sup['supplier_code'] ?? '').toString();
                final tok = sup['token_status'] is Map ? Map<String, dynamic>.from(sup['token_status'] as Map) : null;
                final fields = sup['fields'] is List ? (sup['fields'] as List).map((e) => e.toString()).toList() : const <String>[];
                final masked = sup['configured_fields'] is Map ? Map<String, dynamic>.from(sup['configured_fields'] as Map) : <String, dynamic>{};

                _supplierApiCtrls.putIfAbsent(code, () => TextEditingController(text: (sup['api_base_url'] ?? '').toString()));
                _supplierTokenUrlCtrls.putIfAbsent(code, () => TextEditingController(text: (sup['token_url'] ?? '').toString()));
                final credMap = _supplierCredCtrls.putIfAbsent(code, () => <String, TextEditingController>{});
                for (final f in fields) {
                  credMap.putIfAbsent(f, () => TextEditingController());
                }

                return Card(
                  color: const Color(0xFF0A0A0A),
                  margin: const EdgeInsets.only(top: 8),
                  child: ExpansionTile(
                    iconColor: OmniTheme.neonCyan,
                    collapsedIconColor: OmniTheme.slate400,
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            (sup['display_name'] ?? code).toString(),
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                        if (tok != null)
                          OmniPillBadge(
                            text: 'TOKEN ${(tok['state'] ?? 'missing').toString().toUpperCase()}',
                            color: tok['state'] == 'valid' ? OmniTheme.neonEmerald : OmniTheme.amber400,
                            fontSize: 9,
                          ),
                      ],
                    ),
                    subtitle: Text(
                      '${sup['avatar_nome']} • ${sup['is_enabled'] == true ? 'ATIVO' : 'INATIVO'}',
                      style: OmniTheme.monoStyle(fontSize: 10, color: OmniTheme.slate400),
                    ),
                    childrenPadding: const EdgeInsets.all(12),
                    children: [
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: OmniTheme.neonEmerald,
                        value: sup['is_enabled'] == true,
                        onChanged: (v) => setState(() => sup['is_enabled'] = v),
                        title: const Text('Usar esta API', style: TextStyle(fontSize: 12, color: Colors.white)),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: OmniTheme.amber400,
                        value: sup['is_sandbox'] == true,
                        onChanged: (v) => setState(() => sup['is_sandbox'] = v),
                        title: const Text('Modo Sandbox', style: TextStyle(fontSize: 12, color: Colors.white)),
                      ),
                      TextField(
                        controller: _supplierApiCtrls[code],
                        style: const TextStyle(color: Colors.white, fontSize: 11.5),
                        decoration: const InputDecoration(labelText: 'API Base URL'),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _supplierTokenUrlCtrls[code],
                        style: const TextStyle(color: Colors.white, fontSize: 11.5),
                        decoration: const InputDecoration(labelText: 'Token / Refresh URL'),
                      ),
                      ...fields.map((f) => Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: _buildSecretField(
                              fieldKey: 'sup:$code:$f',
                              controller: credMap[f]!,
                              label: f,
                              hintText: (masked[f] ?? '').toString().isNotEmpty
                                  ? '${masked[f]} (em branco mantém)'
                                  : 'Não configurado',
                            ),
                          )),
                      if (tok != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: tok['requires_reauth'] == true
                                ? OmniTheme.alpha(OmniTheme.rose500, 0.14)
                                : OmniTheme.alpha(OmniTheme.neonCyan, 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: tok['requires_reauth'] == true
                                  ? OmniTheme.rose500
                                  : OmniTheme.alpha(OmniTheme.neonCyan, 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Auto-Refresh: ${(tok['state'] ?? 'missing').toString().toUpperCase()} • Renovações: ${tok['refresh_count'] ?? 0}',
                                style: OmniTheme.monoStyle(
                                  fontSize: 10.5,
                                  color: tok['requires_reauth'] == true
                                      ? OmniTheme.rose500
                                      : OmniTheme.neonCyan,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Access expira: ${tok['access_expires_at'] ?? '-'} • Refresh expira: ${tok['refresh_expires_at'] ?? '-'}',
                                style: const TextStyle(fontSize: 10, color: OmniTheme.slate400),
                              ),
                              if ((tok['last_refreshed_at'] ?? '').toString().isNotEmpty)
                                Text(
                                  'Última renovação: ${tok['last_refreshed_at']}',
                                  style: const TextStyle(fontSize: 10, color: OmniTheme.slate400),
                                ),
                              if (tok['requires_reauth'] == true)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Reautorização OAuth necessária: gere um novo authorization code e clique em Trocar Code.',
                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: OmniTheme.rose500),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (code == 'aliexpress') ...[
                        const SizedBox(height: 8),
                        _buildSecretField(
                          fieldKey: 'sup:$code:oauth_code',
                          controller: _aliAuthCodeCtrls.putIfAbsent(code, () => TextEditingController()),
                          label: 'AliExpress OAuth Code (troca inicial)',
                          hintText: 'Cole o code retornado no OAuth',
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _busy ? null : () => _saveSupplier(sup),
                            icon: const Icon(Icons.save_rounded, size: 15),
                            label: const Text('Salvar configurações', style: TextStyle(fontSize: 11.5)),
                          ),
                          if (code == 'aliexpress' || code == 'cj_dropshipping')
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _refreshToken(code),
                              icon: const Icon(Icons.autorenew_rounded, size: 15, color: OmniTheme.neonCyan),
                              label: const Text('Renovar Token', style: TextStyle(fontSize: 11.5, color: OmniTheme.neonCyan)),
                            ),
                          if (code == 'aliexpress')
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _exchangeAliCode(code),
                              icon: const Icon(Icons.vpn_key_rounded, size: 15, color: OmniTheme.amber400),
                              label: const Text('Trocar Code', style: TextStyle(fontSize: 11.5, color: OmniTheme.amber400)),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Motores TTS (Gratuitos e Pagos)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OmniPillBadge(
                text: 'MOTORES DE VOZ TTS (${_ttsProviders.length})',
                color: OmniTheme.neonEmerald,
                icon: Icons.record_voice_over_rounded,
              ),
              const SizedBox(height: 8),
              ..._ttsProviders.map((tts) {
                final code = (tts['provider_code'] ?? '').toString();
                final fields = tts['fields'] is List ? (tts['fields'] as List).map((e) => e.toString()).toList() : const <String>[];
                final masked = tts['configured_fields'] is Map ? Map<String, dynamic>.from(tts['configured_fields'] as Map) : <String, dynamic>{};
                _ttsVoiceCtrls.putIfAbsent(code, () => TextEditingController(text: (tts['default_voice'] ?? '').toString()));
                _ttsLocaleCtrls.putIfAbsent(code, () => TextEditingController(text: (tts['default_locale'] ?? 'pt-BR').toString()));
                final credMap = _ttsCredCtrls.putIfAbsent(code, () => <String, TextEditingController>{});
                for (final f in fields) {
                  credMap.putIfAbsent(f, () => TextEditingController());
                }
                return Card(
                  color: const Color(0xFF0A0A0A),
                  margin: const EdgeInsets.only(top: 8),
                  child: ExpansionTile(
                    iconColor: OmniTheme.neonEmerald,
                    collapsedIconColor: OmniTheme.slate400,
                    title: Text((tts['display_name'] ?? code).toString(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                    subtitle: Text('${(tts['pricing_tier'] ?? 'free').toString().toUpperCase()} • ${tts['is_default'] == true ? 'PADRÃO' : (tts['is_enabled'] == true ? 'ATIVO' : 'INATIVO')}', style: OmniTheme.monoStyle(fontSize: 10, color: OmniTheme.slate400)),
                    childrenPadding: const EdgeInsets.all(12),
                    children: [
                      SwitchListTile(
                        dense: true, contentPadding: EdgeInsets.zero, activeColor: OmniTheme.neonEmerald,
                        value: tts['is_enabled'] == true,
                        onChanged: (v) => setState(() => tts['is_enabled'] = v),
                        title: const Text('Usar esta API', style: TextStyle(fontSize: 12, color: Colors.white)),
                      ),
                      SwitchListTile(
                        dense: true, contentPadding: EdgeInsets.zero, activeColor: OmniTheme.amber400,
                        value: tts['is_default'] == true,
                        onChanged: (v) => setState(() => tts['is_default'] = v),
                        title: const Text('Definir como padrão', style: TextStyle(fontSize: 12, color: Colors.white)),
                      ),
                      TextField(controller: _ttsVoiceCtrls[code], style: const TextStyle(color: Colors.white, fontSize: 11.5), decoration: const InputDecoration(labelText: 'Voz Padrão')),
                      const SizedBox(height: 6),
                      TextField(controller: _ttsLocaleCtrls[code], style: const TextStyle(color: Colors.white, fontSize: 11.5), decoration: const InputDecoration(labelText: 'Locale')),
                      ...fields.map((f) => Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: _buildSecretField(
                              fieldKey: 'tts:$code:$f',
                              controller: credMap[f]!,
                              label: f,
                              hintText: (masked[f] ?? '').toString().isNotEmpty
                                  ? '${masked[f]} (em branco mantém)'
                                  : 'Não configurado',
                            ),
                          )),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: _busy ? null : () => _saveTts(tts),
                        icon: const Icon(Icons.save_rounded, size: 15),
                        label: const Text('Salvar configurações', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. FCM + Publicação de Banners Promocionais em Tempo Real
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'FCM & BANNERS PROMOCIONAIS EM TEMPO REAL',
                color: OmniTheme.amber400,
                icon: Icons.campaign_rounded,
              ),
              const SizedBox(height: 10),
              TextField(controller: _fcmProjectCtrl, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'Firebase Project ID')),
              const SizedBox(height: 6),
              TextField(controller: _fcmTopicCtrl, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'Tópico FCM')),
              const SizedBox(height: 6),
              _buildSecretField(
                fieldKey: 'fcm:sa_json',
                controller: _fcmSaJsonCtrl,
                label: 'Service Account JSON (criptografado no servidor)',
                hintText: 'Cole apenas para salvar ou substituir',
              ),
              SwitchListTile(
                dense: true, contentPadding: EdgeInsets.zero, activeColor: OmniTheme.neonCyan,
                value: _fcmVoicePromos,
                onChanged: (v) => setState(() => _fcmVoicePromos = v),
                title: const Text('Usar esta API para leitura por voz (TTS) em promoções', style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _saveFcm,
                icon: const Icon(Icons.save_rounded, size: 15, color: OmniTheme.neonCyan),
                label: const Text('Salvar configurações', style: TextStyle(color: OmniTheme.neonCyan)),
              ),
              const Divider(color: Color(0xFF222222), height: 24),
              TextField(controller: _bannerTitleCtrl, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'Título do Banner Promocional')),
              const SizedBox(height: 6),
              TextField(controller: _bannerMessageCtrl, maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'Mensagem (exibida e lida via TTS)')),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: TextField(controller: _bannerCodeCtrl, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'Cupom'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _bannerDiscountCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'Desconto %'))),
                ],
              ),
              const SizedBox(height: 6),
              TextField(controller: _bannerImageCtrl, style: const TextStyle(color: Colors.white, fontSize: 12), decoration: const InputDecoration(labelText: 'URL da Imagem')),
              SwitchListTile(
                dense: true, contentPadding: EdgeInsets.zero, activeColor: OmniTheme.amber400,
                value: _bannerEnableTts,
                onChanged: (v) => setState(() => _bannerEnableTts = v),
                title: const Text('Ler promoção em voz alta com TTS', style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _publishBanner,
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text('Publicar Banner em Tempo Real (RTDB + FCM)'),
                ),
              ),
              if (_banners.isNotEmpty) ...[
                const SizedBox(height: 12),
                ..._banners.reversed.take(5).map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '• ${b['title']} ${b['discount_code'] != null && b['discount_code'].toString().isNotEmpty ? '[${b['discount_code']}]' : ''}',
                          style: OmniTheme.monoStyle(fontSize: 11, color: OmniTheme.slate300),
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),

        // 4. Cofre Criptografado de APIs Externas (Gateways, IAs, Mapas, Traduções, Firebase Core e 31 Canais de Marketing)
        ...['gateways', 'ai', 'maps', 'translation', 'firebase', 'marketing']
            .where((k) => _vaultCategories.containsKey(k))
            .map((k) => _buildVaultSection(k, _vaultCategories[k]!)),
      ],
    );
  }
}
