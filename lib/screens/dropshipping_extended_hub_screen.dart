import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../providers/omni_driver_provider.dart';
import '../services/dropshipping_extended_service.dart';
import '../services/inteligence_marketing_service.dart';
import '../services/sound_service.dart';

/// Hub de Motores Estendidos Adaptados — Nexus Super Dropshipping (Flutter)
/// Espelho 1:1 de `NexusDropshippingPhp/dropshipping-extended.php`.
/// Reúne WebRTC, Curadoria Climática, EAN-13/Etiqueta Térmica/QR,
/// Marketing 31 Canais, Copy IA + Voz TTS, Fila Offline e RBAC/BI.
class DropshippingExtendedHubScreen extends StatefulWidget {
  const DropshippingExtendedHubScreen({super.key});

  @override
  State<DropshippingExtendedHubScreen> createState() =>
      _DropshippingExtendedHubScreenState();
}

class _DropshippingExtendedHubScreenState
    extends State<DropshippingExtendedHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  late DropshippingExtendedService _ext;
  bool _ready = false;
  bool _busy = false;
  String? _statusMsg;

  final _orderCodeCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _eanCtrl = TextEditingController();
  final _tempCtrl = TextEditingController(text: '24');
  final _rainCtrl = TextEditingController(text: '0');
  final _latCtrl = TextEditingController();
  final _lonCtrl = TextEditingController();
  final _aiTitleCtrl = TextEditingController();
  final _aiPriceCtrl = TextEditingController(text: '149.90');
  bool _aiVoice = true;
  bool _aiFreeShipping = false;

  Map<String, dynamic>? _weatherRes;
  Map<String, dynamic>? _labelRes;
  Map<String, dynamic>? _aiRes;
  Map<String, dynamic>? _biRes;
  Map<String, dynamic>? _callRes;
  List<Map<String, dynamic>> _auditLogs = [];
  String? _csvPreviewInfo;
  final Set<String> _selectedChannels = {'app_direct_marketplace', 'instagram_graph', 'whatsapp_broadcast'};
  List<Map<String, dynamic>> _channels = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      final p = context.read<OmniDriverProvider>();
      _ext = DropshippingExtendedService(p.backend);
      _ready = true;
      _loadChannels();
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _orderCodeCtrl.dispose();
    _recipientCtrl.dispose();
    _addressCtrl.dispose();
    _eanCtrl.dispose();
    _tempCtrl.dispose();
    _rainCtrl.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    _aiTitleCtrl.dispose();
    _aiPriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadChannels() async {
    try {
      final res = await _ext.listMarketingChannels();
      final remote = res['data']?['channels'];
      if (mounted && res['success'] == true && remote is List && remote.isNotEmpty) {
        setState(() {
          _channels = remote.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        });
        return;
      }
    } catch (e) {
      if (mounted) {
        _statusMsg = 'Canais carregados do catálogo local (backend indisponível: $e).';
      }
    }
    if (mounted) {
      final local = InteligenceMarketingService.defaultChannelCatalog
          .map((c) => {'id': c.id, 'name': c.label, 'category': c.groupLabel})
          .toList();
      setState(() => _channels = local);
    }
  }

  Future<void> _runAction(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();
    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text(
          'Hub Estendido Nexus',
          style: TextStyle(color: OmniTheme.neonCyan, fontWeight: FontWeight.w900),
        ),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: OmniTheme.neonCyan,
          labelColor: OmniTheme.neonCyan,
          unselectedLabelColor: const Color(0xFF8A92A6),
          tabs: const [
            Tab(icon: Icon(Icons.call_rounded), text: 'WebRTC'),
            Tab(icon: Icon(Icons.wb_cloudy_rounded), text: 'Clima'),
            Tab(icon: Icon(Icons.qr_code_2_rounded), text: 'Etiquetas'),
            Tab(icon: Icon(Icons.campaign_rounded), text: 'Marketing (31)'),
            Tab(icon: Icon(Icons.auto_awesome_rounded), text: 'IA & BI'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_busy)
            const LinearProgressIndicator(
              color: OmniTheme.neonCyan,
              backgroundColor: Color(0xFF1A1A1A),
            ),
          if (_statusMsg != null)
            Container(
              width: double.infinity,
              color: const Color(0xFF111111),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                _statusMsg!,
                style: const TextStyle(color: OmniTheme.neonCyan, fontSize: 12),
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _buildWebrtcTab(p.driver.id),
                _buildWeatherTab(),
                _buildHardwareTab(),
                _buildMarketingTab(),
                _buildAiBiTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF111111),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1A1A1A)),
        ),
        child: child,
      );

  Widget _neonBtn(String label, VoidCallback onPressed, IconData icon) =>
      ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: OmniTheme.neonCyan,
          foregroundColor: const Color(0xFF050505),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
        onPressed: _busy ? null : onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );

  Widget _buildWebrtcTab(String userId) {
    return ListView(
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chamada WebRTC (Comprador ↔ Dono/Suporte)',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              const Text(
                'Inicia sinalização em tempo real no Firebase RTDB (webrtc_calls) e dispara alerta FCM.',
                style: TextStyle(color: Color(0xFF8A92A6), fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _orderCodeCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Código do Pedido (opcional)',
                  hintText: 'Ex: NXD-20261219-A1B2C3',
                  hintStyle: TextStyle(color: Color(0xFF555D70)),
                  labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                children: [
                  _neonBtn('Ligar Áudio', () => _runAction(() async {
                    final r = await _ext.createSupportCall(
                      callerId: userId,
                      callType: 'audio',
                      orderCode: _orderCodeCtrl.text.trim(),
                    );
                    if (r['success'] == true) await OmniSoundService.playSuccess();
                    setState(() {
                      if (r['success'] == true && r['data'] is Map) {
                        _callRes = Map<String, dynamic>.from(r['data']);
                        _statusMsg = 'Chamada ${_callRes?['call_id']} criada no RTDB.';
                      } else {
                        _statusMsg = (r['error'] ?? 'Falha ao iniciar chamada.').toString();
                      }
                    });
                  }), Icons.phone_in_talk_rounded),
                  _neonBtn('Ligar Vídeo', () => _runAction(() async {
                    final r = await _ext.createSupportCall(
                      callerId: userId,
                      callType: 'video',
                      orderCode: _orderCodeCtrl.text.trim(),
                    );
                    setState(() {
                      if (r['success'] == true && r['data'] is Map) {
                        _callRes = Map<String, dynamic>.from(r['data']);
                        _statusMsg = 'Chamada de vídeo ${_callRes?['call_id']} criada.';
                      } else {
                        _statusMsg = (r['error'] ?? 'Falha ao iniciar vídeo.').toString();
                      }
                    });
                  }), Icons.videocam_rounded),
                  if (_callRes?['call_id'] != null)
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _runAction(() async {
                                final id = _callRes!['call_id'].toString();
                                final r = await _ext.endWebrtcCall(callId: id);
                                setState(() {
                                  if (r['success'] == true) {
                                    _callRes = null;
                                    _statusMsg = 'Chamada $id encerrada.';
                                  } else {
                                    _statusMsg = (r['error'] ?? 'Falha ao encerrar chamada.').toString();
                                  }
                                });
                              }),
                      icon: const Icon(Icons.call_end_rounded, size: 18, color: OmniTheme.rose500),
                      label: const Text('Encerrar', style: TextStyle(color: OmniTheme.rose500)),
                    ),
                ],
              ),
              if (_callRes?['call_id'] != null) ...[
                const SizedBox(height: 12),
                Text(
                  'ID: ${_callRes!['call_id']} | Path: ${_callRes!['rtdb_path'] ?? ''}',
                  style: const TextStyle(color: OmniTheme.neonCyan, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWeatherTab() {
    return ListView(
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Curadoria Climática & Logística Sensível',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tempCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Temperatura (°C)',
                        labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _rainCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Chuva (mm)',
                        labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _latCtrl,
                      keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Latitude (Open-Meteo ao vivo)',
                        labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _lonCtrl,
                      keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Longitude (Open-Meteo ao vivo)',
                        labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _neonBtn('Gerar Sugestões Sazonais', () => _runAction(() async {
                final lat = double.tryParse(_latCtrl.text.trim());
                final lon = double.tryParse(_lonCtrl.text.trim());
                final useLive = lat != null && lon != null;
                final r = await _ext.fetchWeatherRecommendations(
                  lat: lat,
                  lon: lon,
                  tempC: useLive ? null : (double.tryParse(_tempCtrl.text) ?? 24.0),
                  rainMm: double.tryParse(_rainCtrl.text) ?? 0.0,
                );
                setState(() {
                  if (r['success'] == true && r['data'] is Map) {
                    _weatherRes = Map<String, dynamic>.from(r['data']);
                    _statusMsg = 'Curadoria climática atualizada (${_weatherRes?['source'] ?? 'ok'}).';
                  } else {
                    _statusMsg = (r['error'] ?? 'Falha ao consultar clima.').toString();
                  }
                });
              }), Icons.cloud_sync_rounded),
              if (_weatherRes != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Gatilho: ${_weatherRes!['weather_trigger']} (${_weatherRes!['temp_c']}°C)',
                  style: const TextStyle(color: OmniTheme.neonCyan, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Categorias: ${(_weatherRes!['categories'] as List? ?? []).join(', ')}',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  'Alerta Logístico: ${(_weatherRes!['logistics_alerts'] as List? ?? []).join(' ')}',
                  style: const TextStyle(color: Color(0xFF8A92A6), fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHardwareTab() {
    return ListView(
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'EAN-13, QR Code & Etiqueta Térmica',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _recipientCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Nome do Destinatário',
                  labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                ),
              ),
              TextField(
                controller: _addressCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Endereço de Entrega',
                  labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                ),
              ),
              TextField(
                controller: _eanCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Código EAN-13 (opcional)',
                  labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                ),
              ),
              const SizedBox(height: 12),
              _neonBtn('Gerar Etiqueta / QR', () => _runAction(() async {
                final recipient = _recipientCtrl.text.trim();
                final ean = _eanCtrl.text.trim();
                if (recipient.isEmpty) {
                  setState(() => _statusMsg = 'Informe o nome do destinatário.');
                  return;
                }
                if (ean.isNotEmpty && !DropshippingExtendedService.validateEan13(ean)) {
                  setState(() => _statusMsg = 'Código EAN-13 inválido (verifique o dígito verificador).');
                  return;
                }
                final r = await _ext.buildShippingLabel(
                  orderCode: _orderCodeCtrl.text.trim(),
                  recipientName: recipient,
                  address: _addressCtrl.text.trim(),
                  ean13: ean,
                );
                setState(() {
                  if (r['success'] == true && r['data'] is Map) {
                    _labelRes = Map<String, dynamic>.from(r['data']);
                    _statusMsg = 'Payload de etiqueta gerado.';
                  } else {
                    _statusMsg = (r['error'] ?? 'Falha ao gerar etiqueta.').toString();
                  }
                });
              }), Icons.print_rounded),
              if (_labelRes != null) ...[
                const SizedBox(height: 10),
                Text(
                  'EAN-13 válido: ${_labelRes!['ean13_valid'] == true ? "SIM" : "NÃO/N/A"}',
                  style: const TextStyle(color: OmniTheme.neonCyan, fontWeight: FontWeight.bold),
                ),
                Text(
                  'QR Deep Link: ${_labelRes!['qr_deep_link'] ?? ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMarketingTab() {
    return ListView(
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Marketing Multicanal (${_channels.length} Canais)',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _channels.map((ch) {
                  final id = (ch['id'] ?? '').toString();
                  final name = (ch['name'] ?? id).toString();
                  final selected = _selectedChannels.contains(id);
                  return FilterChip(
                    selected: selected,
                    label: Text(name, style: const TextStyle(fontSize: 11)),
                    selectedColor: OmniTheme.neonCyan,
                    checkmarkColor: const Color(0xFF050505),
                    backgroundColor: const Color(0xFF1A1A1A),
                    labelStyle: TextStyle(
                      color: selected ? const Color(0xFF050505) : Colors.white70,
                    ),
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedChannels.add(id);
                        } else {
                          _selectedChannels.remove(id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              _neonBtn('Enfileirar Campanha (${_selectedChannels.length})', () => _runAction(() async {
                final r = await _ext.dispatchMarketingCampaign(
                  channelIds: _selectedChannels.toList(),
                  title: _aiTitleCtrl.text.trim().isEmpty
                      ? 'Oferta Nexus Super Dropshipping'
                      : _aiTitleCtrl.text.trim(),
                  copy: (_aiRes?['body'] ?? 'Confira os lançamentos com frete rastreável.').toString(),
                );
                setState(() {
                  _statusMsg = r['success'] == true
                      ? 'Campanha ${r['data']?['campaign']?['campaign_id']} enfileirada.'
                      : (r['error'] ?? 'Ação restrita ao dono autenticado.').toString();
                });
              }), Icons.send_rounded),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAiBiTab() {
    return ListView(
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Copy IA + Script TTS Opcional',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              TextField(
                controller: _aiTitleCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Nome do Produto',
                  labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                ),
              ),
              TextField(
                controller: _aiPriceCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Preço de Venda (R\$)',
                  labelStyle: TextStyle(color: Color(0xFF8A92A6)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                title: const Text('Destacar frete grátis na copy', style: TextStyle(color: Colors.white)),
                value: _aiFreeShipping,
                onChanged: (v) => setState(() => _aiFreeShipping = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                title: const Text('Habilitar síntese de voz TTS', style: TextStyle(color: Colors.white)),
                value: _aiVoice,
                onChanged: (v) => setState(() => _aiVoice = v),
              ),
              _neonBtn('Gerar Copy IA', () => _runAction(() async {
                final r = await _ext.generateAiCopy(
                  productTitle: _aiTitleCtrl.text.trim().isEmpty
                      ? 'Produto Destaque'
                      : _aiTitleCtrl.text.trim(),
                  salePrice: double.tryParse(_aiPriceCtrl.text) ?? 0.0,
                  freeShipping: _aiFreeShipping,
                  weatherTrigger: (_weatherRes?['weather_trigger'] ?? '').toString(),
                  enableTtsVoice: _aiVoice,
                );
                setState(() {
                  if (r['success'] == true && r['data'] is Map) {
                    _aiRes = Map<String, dynamic>.from(r['data']);
                    _statusMsg = 'Copy promocional IA pronta (${_aiRes?['source'] ?? 'ok'}).';
                  } else {
                    _statusMsg = (r['error'] ?? 'Falha ao gerar copy IA.').toString();
                  }
                });
              }), Icons.auto_awesome_rounded),
              if (_aiRes != null) ...[
                const SizedBox(height: 10),
                Text(
                  (_aiRes!['body'] ?? '').toString(),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'BI Executivo & Auditoria (Admin)',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _neonBtn('Carregar Métricas BI', () => _runAction(() async {
                    final r = await _ext.fetchBiSummary();
                    setState(() {
                      if (r['success'] == true && r['data'] is Map) {
                        _biRes = Map<String, dynamic>.from(r['data']);
                        _statusMsg = 'BI atualizado.';
                      } else {
                        _statusMsg = (r['error'] ?? 'Autentique-se como dono para acessar BI.').toString();
                      }
                    });
                  }), Icons.analytics_rounded),
                  _neonBtn('Exportar CSV', () => _runAction(() async {
                    final r = await _ext.exportOrdersCsv();
                    setState(() {
                      if (r['success'] == true && r['data'] is Map) {
                        final fname = r['data']['filename'] ?? 'nexus_orders.csv';
                        final rows = r['data']['row_count'] ?? 0;
                        _csvPreviewInfo = 'Arquivo: $fname ($rows pedidos)';
                        _statusMsg = 'CSV gerado com proteção contra injeção de fórmulas.';
                      } else {
                        _statusMsg = (r['error'] ?? 'Autentique-se como dono para exportar CSV.').toString();
                      }
                    });
                  }), Icons.download_rounded),
                  _neonBtn('Logs de Auditoria', () => _runAction(() async {
                    final r = await _ext.listAuditLogs(limit: 10);
                    setState(() {
                      if (r['success'] == true && r['data']?['logs'] is List) {
                        _auditLogs = (r['data']['logs'] as List)
                            .whereType<Map>()
                            .map((e) => Map<String, dynamic>.from(e))
                            .toList();
                        _statusMsg = '${_auditLogs.length} registros de auditoria carregados.';
                      } else {
                        _statusMsg = (r['error'] ?? 'Acesso restrito à auditoria do dono.').toString();
                      }
                    });
                  }), Icons.history_rounded),
                ],
              ),
              if (_biRes != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Pedidos: ${_biRes!['total_orders'] ?? 0} | GMV: R\$ ${_biRes!['gmv_total'] ?? 0} | Lucro: R\$ ${_biRes!['net_profit_total'] ?? 0}',
                  style: const TextStyle(color: OmniTheme.neonCyan, fontSize: 12),
                ),
              ],
              if (_csvPreviewInfo != null) ...[
                const SizedBox(height: 6),
                Text(_csvPreviewInfo!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
              if (_auditLogs.isNotEmpty) ...[
                const SizedBox(height: 8),
                ..._auditLogs.take(5).map((log) => Text(
                      '${log['created_at'] ?? ''} • ${log['actor_id'] ?? ''} → ${log['action_name'] ?? ''}',
                      style: const TextStyle(color: Color(0xFF8A92A6), fontSize: 11),
                    )),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
