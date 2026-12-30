import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/dropshipping_contracts.dart';
import '../config/omni_theme.dart';
import '../models/omni_models.dart';
import '../providers/omni_driver_provider.dart';
import '../widgets/backend_domain_config_card.dart';

class _ScenarioDef {
  final int number;
  final String code;
  final String title;
  final String desc;
  final String method;
  final Map<String, dynamic> args;

  const _ScenarioDef({
    required this.number,
    required this.code,
    required this.title,
    required this.desc,
    required this.method,
    this.args = const {},
  });
}

/// Suíte de Auditoria & Testes Reais das 14 Integrações de Dropshipping
/// (Mantém nome `EcosystemSimulatorView` para compatibilidade com imports existentes.)
class EcosystemSimulatorView extends StatefulWidget {
  const EcosystemSimulatorView({super.key});

  @override
  State<EcosystemSimulatorView> createState() =>
      _EcosystemSimulatorViewState();
}

class _EcosystemSimulatorViewState extends State<EcosystemSimulatorView> {
  final List<String> _logs = [
    '[NEXUS AUDIT] Console pronto. Teste qualquer uma das 14 integrações reais de Dropshipping.',
  ];
  final Map<int, String> _results = {};
  bool _runningBatch = false;

  static final List<_ScenarioDef> _scenarios = [
    const _ScenarioDef(
      number: 1,
      code: 'D01',
      title: 'Bootstrap de Schema SQL Dropshipping',
      desc: 'Valida tabelas de fornecedores, tokens, catálogo, pedidos e auditoria.',
      method: DropshippingBackendMethods.bootstrapSchema,
    ),
    const _ScenarioDef(
      number: 2,
      code: 'D02',
      title: 'Status do Token AliExpress (Sanitizado)',
      desc: 'Verifica validade, expiração e contagem de renovações automáticas.',
      method: DropshippingBackendMethods.tokenStatus,
      args: {'supplier_code': 'aliexpress'},
    ),
    const _ScenarioDef(
      number: 3,
      code: 'D03',
      title: 'Auto-Refresh AliExpress (refreshToken)',
      desc: 'Aciona renovação segura server-side sem expor segredos ao app.',
      method: DropshippingBackendMethods.tokenRefresh,
      args: {'supplier_code': 'aliexpress'},
    ),
    const _ScenarioDef(
      number: 4,
      code: 'D04',
      title: 'Status do Token CJ Dropshipping V2',
      desc: 'Confere saúde da sessão e política de renovação automática da CJ.',
      method: DropshippingBackendMethods.tokenStatus,
      args: {'supplier_code': 'cj_dropshipping'},
    ),
    const _ScenarioDef(
      number: 5,
      code: 'D05',
      title: 'Catálogo de 42 Fornecedores Plugáveis',
      desc: 'Lista todos os servidores ativos e disponíveis com campos mascarados.',
      method: DropshippingBackendMethods.suppliersList,
    ),
    const _ScenarioDef(
      number: 6,
      code: 'D06',
      title: 'Busca Multi-Fornecedor ao Vivo',
      desc: 'Consulta produtos em AliExpress, CJ e demais servidores habilitados.',
      method: DropshippingBackendMethods.catalogSearch,
      args: {'query': 'fone bluetooth', 'supplier_code': 'all', 'limit': 6},
    ),
    const _ScenarioDef(
      number: 7,
      code: 'D07',
      title: 'Cotação de Frete & Impostos DDP',
      desc: 'Calcula frete internacional e alíquota estimada para o Brasil.',
      method: DropshippingBackendMethods.freightQuote,
      args: {'supplier_code': 'aliexpress', 'country_code': 'BR', 'quantity': 1},
    ),
    const _ScenarioDef(
      number: 8,
      code: 'D08',
      title: 'Histórico de Pedidos & Fulfillment',
      desc: 'Valida leitura de pedidos sincronizados com SQL e Firebase RTDB.',
      method: DropshippingBackendMethods.orderList,
    ),
    const _ScenarioDef(
      number: 9,
      code: 'D09',
      title: 'Resumo Executivo BI & Margem',
      desc: 'Retorna indicadores consolidados de receita, pedidos e conversão.',
      method: DropshippingBackendMethods.biDashboardSummary,
    ),
    const _ScenarioDef(
      number: 10,
      code: 'D10',
      title: 'Etiqueta Térmica EAN-13 (Hardware)',
      desc: 'Gera payload de impressão térmica para expedição de pedidos.',
      method: DropshippingBackendMethods.hardwareLabelPayload,
      args: {'order_code': 'NX-TEST-001'},
    ),
    const _ScenarioDef(
      number: 11,
      code: 'D11',
      title: 'Copy & Oferta com IA',
      desc: 'Testa geração de título persuasivo e roteiro promocional.',
      method: DropshippingBackendMethods.aiCopyAndPromo,
      args: {'product_title': 'Fone Bluetooth TWS Pro'},
    ),
    const _ScenarioDef(
      number: 12,
      code: 'D12',
      title: 'Motores de Voz TTS (Gratuitos & Pagos)',
      desc: 'Verifica provedores ativos de leitura por voz para banners FCM.',
      method: DropshippingBackendMethods.ttsListProviders,
    ),
    const _ScenarioDef(
      number: 13,
      code: 'D13',
      title: 'Banners Promocionais em Tempo Real',
      desc: 'Lista campanhas ativas sincronizadas no RTDB/FCM.',
      method: DropshippingBackendMethods.promoBannerList,
    ),
    const _ScenarioDef(
      number: 14,
      code: 'D14',
      title: 'Canais de Marketing (31 Integrações)',
      desc: 'Confere canais pagos e orgânicos disponíveis no cofre do servidor.',
      method: DropshippingBackendMethods.marketingChannelsList,
    ),
  ];

  void _log(String msg) {
    setState(() {
      _logs.insert(0, msg);
      if (_logs.length > 40) _logs.removeLast();
    });
  }

  Future<void> _runScenario(OmniDriverProvider p, _ScenarioDef sc) async {
    _log('[${sc.code}] Executando ${sc.title}...');
    final res = await p.backend.executar(
      targetMethod: sc.method,
      arguments: {'user_id': p.driver.id, ...sc.args},
    );

    final ok = res['success'] == true;
    if (sc.number == 6 && ok) {
      p.setActiveTab(MainTab.map);
    }
    if (mounted) {
      setState(() => _results[sc.number] = ok ? 'PASSED' : 'FAILED');
      _log('[${sc.code}] ${ok ? "APROVADO ✓" : "PENDENTE/ERRO ✗"} (${sc.method})${!ok && res['error'] != null ? " — ${res['error']}" : ""}');
    }
  }

  Future<void> _runAll(OmniDriverProvider p) async {
    setState(() => _runningBatch = true);
    for (final sc in _scenarios) {
      await _runScenario(p, sc);
      await Future.delayed(const Duration(milliseconds: 120));
    }
    if (mounted) setState(() => _runningBatch = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'DIAGNÓSTICO REAL • 14 INTEGRAÇÕES DROPSHIPPING',
                color: OmniTheme.neonCyan,
                icon: Icons.science_rounded,
              ),
              const SizedBox(height: 8),
              const Text(
                'Auditoria de APIs — Nexus Dropshipping Pro',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _runningBatch ? null : () => _runAll(p),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(_runningBatch
                          ? 'Executando...'
                          : 'EXECUTAR TODOS (14)'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        const BackendDomainConfigCard(compact: true),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(12),
          constraints: const BoxConstraints(maxHeight: 150),
          decoration: BoxDecoration(
            color: const Color(0xFF030508),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: OmniTheme.slate800),
          ),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _logs.length,
            itemBuilder: (_, idx) => Text(
              _logs[idx],
              style: OmniTheme.monoStyle(
                fontSize: 10.5,
                color: _logs[idx].contains('APROVADO')
                    ? OmniTheme.neonEmerald
                    : (_logs[idx].contains('ERRO')
                        ? OmniTheme.amber400
                        : OmniTheme.neonCyan),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        ..._scenarios.map((sc) {
          final status = _results[sc.number];
          final passed = status == 'PASSED';
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: OmniTheme.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: passed ? OmniTheme.neonEmerald : OmniTheme.slate800,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: OmniTheme.alpha(
                      passed ? OmniTheme.neonEmerald : OmniTheme.neonCyan,
                      0.14,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    sc.code,
                    style: OmniTheme.monoStyle(
                      fontSize: 11,
                      color:
                          passed ? OmniTheme.neonEmerald : OmniTheme.neonCyan,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sc.title,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        sc.desc,
                        style: const TextStyle(
                            fontSize: 10.5, color: OmniTheme.slate400),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _runScenario(p, sc),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        passed ? OmniTheme.neonEmerald : OmniTheme.slate800,
                    foregroundColor:
                        passed ? const Color(0xFF05080F) : OmniTheme.neonCyan,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                  ),
                  child: Text(passed ? 'OK ✓' : 'Testar'),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
