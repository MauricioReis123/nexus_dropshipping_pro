import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/dropshipping_contracts.dart';
import '../config/omni_theme.dart';
import '../models/omni_models.dart';
import '../providers/omni_driver_provider.dart';
import '../services/sound_service.dart';
import 'dropshipping_extended_hub_screen.dart';
import 'owner_admin_dashboard_screen.dart';

/// Hub de Fornecedores & Sourcing — 42 APIs Reais de Dropshipping
/// (Mantém o nome de classe `PrivateTripsView` para preservar imports e contratos existentes.)
class PrivateTripsView extends StatefulWidget {
  const PrivateTripsView({super.key});

  @override
  State<PrivateTripsView> createState() => _PrivateTripsViewState();
}

class _PrivateTripsViewState extends State<PrivateTripsView> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _categoryFilter = 'ALL';
  bool _loading = false;
  bool _refreshingToken = false;
  String? _statusMsg;

  List<Map<String, dynamic>> _suppliers = [];
  Map<String, dynamic>? _aliTokenStatus;
  Map<String, dynamic>? _cjTokenStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadHub());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _inferCategory(String code) {
    if (const [
      'printful',
      'printify',
      'gelato',
      'gooten',
      'spod_spreadconnect',
      'prodigi',
      'lulu_print'
    ].contains(code)) {
      return 'print_on_demand';
    }
    if (const ['bling_erp', 'tiny_erp', 'shopify_storefront', 'woocommerce_rest', 'vtex_catalog']
        .contains(code)) {
      return 'erp_ecommerce';
    }
    if (const ['mercadolivre', 'magalu_open', 'nuvemshop_tiendanube'].contains(code)) {
      return 'latam';
    }
    if (const ['aliexpress', 'cj_dropshipping', 'dsers', 'zendrop', 'autods', 'hypersku', 'eprolo', 'wiio']
        .contains(code)) {
      return 'dropshipping';
    }
    return 'global';
  }

  String _categoryLabel(String cat) {
    switch (cat) {
      case 'print_on_demand':
        return 'POD';
      case 'erp_ecommerce':
      case 'erp_fulfillment':
      case 'ecommerce_platform':
        return 'ERP / Loja';
      case 'latam':
      case 'latam_marketplace':
        return 'Brasil / LATAM';
      case 'dropshipping':
      case 'dropshipping_fulfillment':
      case 'automation_hub':
        return 'Dropshipping';
      default:
        return 'Global';
    }
  }

  Future<void> _loadHub() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _statusMsg = null;
    });
    final p = context.read<OmniDriverProvider>();
    try {
      final res = await p.backend.dropListSuppliers();
      if (res['success'] == true && res['data']?['suppliers'] is List) {
        _suppliers = (res['data']['suppliers'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        _suppliers = DropshippingSupplierIds.all
            .map((code) => <String, dynamic>{
                  'supplier_code': code,
                  'avatar_nome': code.toUpperCase(),
                  'display_name': code.replaceAll('_', ' ').toUpperCase(),
                  'category': _inferCategory(code),
                  'is_enabled': code == 'aliexpress' || code == 'cj_dropshipping',
                  'auto_refresh': code == 'aliexpress' || code == 'cj_dropshipping',
                  'has_credentials': false,
                })
            .toList();
        _statusMsg =
            'Exibindo os ${DropshippingSupplierIds.all.length} fornecedores homologados. Conecte o servidor WordPress para status e sincronização ao vivo.';
      }

      if (p.isAuthorizedAppOwner) {
        final ali = await p.backend.dropGetTokenStatus('aliexpress');
        final cj = await p.backend.dropGetTokenStatus('cj_dropshipping');
        if (ali['success'] == true) {
          _aliTokenStatus = ali['data']?['status'] is Map
              ? Map<String, dynamic>.from(ali['data']['status'] as Map)
              : null;
        }
        if (cj['success'] == true) {
          _cjTokenStatus = cj['data']?['status'] is Map
              ? Map<String, dynamic>.from(cj['data']['status'] as Map)
              : null;
        }
      }
    } catch (e) {
      _statusMsg = 'Não foi possível consultar fornecedores ao vivo: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshSupplierToken(String supplierCode) async {
    final p = context.read<OmniDriverProvider>();
    setState(() => _refreshingToken = true);
    try {
      final res = await p.backend.dropRefreshSupplierToken(supplierCode);
      if (res['success'] == true) {
        await OmniSoundService.playSuccess();
        if (mounted) {
          setState(() {
            _statusMsg =
                'Token de ${supplierCode.toUpperCase()} renovado automaticamente com sucesso!';
          });
        }
        await _loadHub();
      } else {
        if (mounted) {
          setState(() {
            _statusMsg = (res['error'] ??
                    'Falha ao renovar token de ${supplierCode.toUpperCase()}.')
                .toString();
          });
        }
      }
    } finally {
      if (mounted) setState(() => _refreshingToken = false);
    }
  }

  Widget _buildTokenCard({
    required String title,
    required String code,
    required Map<String, dynamic>? status,
    required bool isOwner,
  }) {
    final state = (status?['state'] ?? 'auto').toString().toUpperCase();
    final isValid = state == 'VALID';
    final needsReauth = status?['requires_reauth'] == true;
    final exp = (status?['access_expires_at'] ?? '-').toString();
    final refreshes = (status?['refresh_count'] ?? 0).toString();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: OmniTheme.neonCardDecoration(
        borderColor: needsReauth
            ? OmniTheme.rose500
            : (isValid ? OmniTheme.neonEmerald : OmniTheme.amber400),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OmniPillBadge(
                text: '$title • $state',
                color: needsReauth
                    ? OmniTheme.rose500
                    : (isValid ? OmniTheme.neonEmerald : OmniTheme.amber400),
                fontSize: 9,
              ),
              const Spacer(),
              if (isOwner)
                InkWell(
                  onTap: _refreshingToken
                      ? null
                      : () => _refreshSupplierToken(code),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.autorenew_rounded,
                          size: 14, color: OmniTheme.neonCyan),
                      SizedBox(width: 4),
                      Text(
                        'Renovar',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: OmniTheme.neonCyan,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isOwner
                ? 'Expira: $exp • Renovações automáticas: $refreshes'
                : 'Renovação automática server-side ativa (tokens protegidos no servidor).',
            style: const TextStyle(fontSize: 10.5, color: OmniTheme.slate400),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();
    final isOwner = p.isAuthorizedAppOwner;
    final activeCount =
        _suppliers.where((s) => s['is_enabled'] == true).length;

    final q = _searchQuery.trim().toLowerCase();
    final filtered = _suppliers.where((s) {
      final code = (s['supplier_code'] ?? '').toString();
      final cat = (s['category'] ?? _inferCategory(code)).toString();
      if (_categoryFilter != 'ALL') {
        if (_categoryFilter == 'ACTIVE' && s['is_enabled'] != true) {
          return false;
        } else if (_categoryFilter == 'POD' && cat != 'print_on_demand') {
          return false;
        } else if (_categoryFilter == 'LATAM' &&
            !cat.contains('latam') &&
            !const ['mercadolivre', 'magalu_open', 'nuvemshop_tiendanube', 'bling_erp', 'tiny_erp']
                .contains(code)) {
          return false;
        } else if (_categoryFilter == 'ERP' &&
            !cat.contains('erp') &&
            !cat.contains('ecommerce')) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${s['supplier_code']} ${s['display_name']} ${s['avatar_nome']}'
                .toLowerCase();
        return hay.contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Banner Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: OmniTheme.neonCardDecoration(active: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OmniPillBadge(
                text: 'HUB DE SOURCING • ${_suppliers.length} SERVIDORES ($activeCount ATIVOS)',
                color: OmniTheme.neonCyan,
                icon: Icons.hub_rounded,
              ),
              const SizedBox(height: 8),
              const Text(
                'Fornecedores & Integrações Dropshipping',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'AliExpress, CJ Dropshipping, marketplaces globais, Print-on-Demand, ERPs brasileiros e plataformas e-commerce conectados com credenciais protegidas no backend.',
                style: TextStyle(fontSize: 12, color: OmniTheme.slate400),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => p.setActiveTab(MainTab.map),
                    icon: const Icon(Icons.storefront_rounded, size: 16),
                    label: const Text('Abrir Vitrine'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DropshippingExtendedHubScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded,
                        size: 16, color: OmniTheme.neonCyan),
                    label: const Text('Hub IA & Automação',
                        style: TextStyle(color: OmniTheme.neonCyan)),
                  ),
                  if (isOwner)
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OwnerAdminDashboardScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.admin_panel_settings_rounded,
                          size: 16, color: OmniTheme.amber400),
                      label: const Text('Configurar APIs',
                          style: TextStyle(color: OmniTheme.amber400)),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Auto-Refresh Token Status Cards (sanitizados)
        _buildTokenCard(
          title: 'ALIEXPRESS DS',
          code: 'aliexpress',
          status: _aliTokenStatus,
          isOwner: isOwner,
        ),
        const SizedBox(height: 8),
        _buildTokenCard(
          title: 'CJ DROPSHIPPING V2',
          code: 'cj_dropshipping',
          status: _cjTokenStatus,
          isOwner: isOwner,
        ),
        const SizedBox(height: 12),

        if (_statusMsg != null) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: OmniTheme.neonCardDecoration(
              borderColor: OmniTheme.alpha(OmniTheme.amber400, 0.45),
            ),
            child: Text(
              _statusMsg!,
              style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Busca e filtros
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(
                  hintText: 'Filtrar fornecedor (AliExpress, Bling, Shopify...)',
                  prefixIcon: Icon(Icons.search_rounded,
                      size: 18, color: OmniTheme.neonCyan),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Atualizar lista',
              onPressed: _loading ? null : _loadHub,
              icon: const Icon(Icons.refresh_rounded, color: OmniTheme.neonCyan),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in const [
                ('ALL', 'Todos'),
                ('ACTIVE', 'Ativos'),
                ('LATAM', 'Brasil / LATAM'),
                ('POD', 'Print-on-Demand'),
                ('ERP', 'ERP & Lojas'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: _categoryFilter == f.$1,
                    selectedColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.22),
                    label: Text(f.$2, style: const TextStyle(fontSize: 11)),
                    onSelected: (_) => setState(() => _categoryFilter = f.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: OmniTheme.neonCyan),
            ),
          )
        else
          ...filtered.map((sup) {
            final code = (sup['supplier_code'] ?? '').toString();
            final enabled = sup['is_enabled'] == true;
            final autoRef = sup['auto_refresh'] == true;
            final cat = (sup['category'] ?? _inferCategory(code)).toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: OmniTheme.neonCardDecoration(
                borderColor: enabled
                    ? OmniTheme.alpha(OmniTheme.neonEmerald, 0.5)
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: OmniTheme.alpha(
                        enabled ? OmniTheme.neonEmerald : OmniTheme.slate700,
                        0.15,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      cat == 'print_on_demand'
                          ? Icons.print_rounded
                          : (cat.contains('erp') || cat.contains('ecommerce')
                              ? Icons.inventory_2_rounded
                              : Icons.local_shipping_rounded),
                      size: 19,
                      color: enabled ? OmniTheme.neonEmerald : OmniTheme.slate400,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (sup['display_name'] ?? code).toString(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${sup['avatar_nome'] ?? code.toUpperCase()} • ${_categoryLabel(cat)}',
                              style: OmniTheme.monoStyle(
                                fontSize: 10,
                                color: OmniTheme.slate400,
                              ),
                            ),
                            if (autoRef)
                              const Text(
                                'AUTO-REFRESH',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: OmniTheme.neonCyan,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  OmniPillBadge(
                    text: enabled ? 'ATIVO' : 'DISPONÍVEL',
                    color: enabled ? OmniTheme.neonEmerald : OmniTheme.slate400,
                    fontSize: 9,
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
