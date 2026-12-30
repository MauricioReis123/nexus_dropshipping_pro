import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/dropshipping_contracts.dart';
import '../config/omni_theme.dart';
import '../providers/omni_driver_provider.dart';
import '../services/dropshipping_core_service.dart';
import '../services/sound_service.dart';
import 'dropshipping_extended_hub_screen.dart';

/// Vitrine & Checkout Nexus Super Dropshipping (Flutter)
/// Preserva a paleta Neon Luxuoso (#00FFCC / #050505 / #111111) e opera
/// sobre os mesmos contratos SQL / Firebase RTDB / FCM do `handler-dropshipping.php` + `produto.php`.
class DropshippingStorefrontScreen extends StatefulWidget {
  const DropshippingStorefrontScreen({super.key});

  @override
  State<DropshippingStorefrontScreen> createState() =>
      _DropshippingStorefrontScreenState();
}

class _DropshippingStorefrontScreenState
    extends State<DropshippingStorefrontScreen> {
  final _searchCtrl = TextEditingController();
  final _taxIdCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  String _selectedSupplier = 'ALL';
  String _selectedGateway = 'mercadopago';
  String _sortBy = 'relevance';
  bool _onlyFreeShipping = false;
  bool _loading = false;
  String? _statusMsg;
  String? _aliTokenState;
  String? _cjTokenState;

  List<DropshippingProduct> _products = [];
  bool _initialized = false;

  DropshippingCoreService get _core => context.read<DropshippingCoreService>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadCatalog();
        _loadOwnerTokenHealth();
      });
    }
  }

  Future<void> _loadOwnerTokenHealth() async {
    final p = context.read<OmniDriverProvider>();
    if (!p.isAuthorizedAppOwner) return;
    try {
      final aliRes = await p.backend.dropGetTokenStatus('aliexpress');
      final cjRes = await p.backend.dropGetTokenStatus('cj_dropshipping');
      if (!mounted) return;
      setState(() {
        if (aliRes['success'] == true) {
          _aliTokenState = (aliRes['data']?['status']?['state'] ?? aliRes['data']?['state'] ?? '').toString();
        }
        if (cjRes['success'] == true) {
          _cjTokenState = (cjRes['data']?['status']?['state'] ?? cjRes['data']?['state'] ?? '').toString();
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _taxIdCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshAliTokenAndReload() async {
    final p = context.read<OmniDriverProvider>();
    if (!p.isAuthorizedAppOwner) {
      setState(() {
        _statusMsg =
            'Apenas o dono (WP-Admin) pode renovar o token da AliExpress.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _statusMsg = 'Executando refreskTokenAliexpress no servidor...';
    });
    try {
      final refRes = await _core.refreskTokenAliexpress(force: true);
      final st = refRes['data']?['status'] ?? refRes['status'];
      if (st is Map && mounted) {
        setState(() {
          _aliTokenState = (st['state'] ?? '').toString();
        });
      }
      if (refRes['success'] == true) {
        await _loadCatalog(forceLive: true);
      } else {
        final authUrl = (refRes['authorize_url'] ??
                refRes['data']?['authorize_url'] ??
                '')
            .toString();
        final errMsg = (refRes['error'] ??
                'Falha ao renovar token AliExpress.')
            .toString();
        if (mounted) {
          setState(() {
            _statusMsg = authUrl.isNotEmpty
                ? '$errMsg\nReautorize via OAuth oficial: $authUrl'
                : errMsg;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMsg = 'Erro ao chamar refreskTokenAliexpress: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) {
      final clean = v.replaceAll(',', '.').trim();
      return double.tryParse(clean) ?? 0.0;
    }
    return 0.0;
  }

  int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? 0;
    return 0;
  }

  Future<void> _loadCatalog({bool forceLive = false}) async {
    setState(() {
      _loading = true;
      _statusMsg = null;
    });
    try {
      final res = await _core.searchCatalog(
        query: _searchCtrl.text.trim(),
        supplierCode: _selectedSupplier == 'ALL'
            ? 'all'
            : _selectedSupplier.toLowerCase(),
        freeShipping: _onlyFreeShipping,
        live: forceLive,
      );
      final data = res['data'] is Map ? res['data'] as Map : const {};
      final aliSt = data['ali_token_status'];
      final cjSt = data['cj_token_status'];
      if (aliSt is Map && (aliSt['state'] ?? '').toString().isNotEmpty) {
        _aliTokenState = aliSt['state'].toString();
      }
      if (cjSt is Map && (cjSt['state'] ?? '').toString().isNotEmpty) {
        _cjTokenState = cjSt['state'].toString();
      }

      final supplierErrors = data['supplier_errors'] is Map
          ? (data['supplier_errors'] as Map)
          : const {};
      final rawList = data['items'] ?? data['products'];

      if (res['success'] == true && rawList is List) {
        if (rawList.isEmpty) {
          _products = [];
          if (supplierErrors.isNotEmpty) {
            final details = supplierErrors.entries
                .map((e) => '${e.key}: ${e.value}')
                .join(' | ');
            _statusMsg = 'Nenhum produto retornado. Diagnóstico: $details';
          } else {
            _statusMsg =
                'Nenhum produto encontrado para esta busca. Tente outro termo ou verifique os fornecedores ativos no Painel do Dono.';
          }
        } else {
          _products = rawList.whereType<Map>().map((m) {
            final cost = _toDouble(
              m['cost_min'] ?? m['precoCusto'] ?? m['targetSalePrice'] ?? m['custo'],
            );
            final pricing = DropshippingCoreService.calculateLandedPrice(
              costBase: cost,
              countryCode: 'BR',
            );
            final rawSale = m['sale_price_min'] ?? m['precoVenda'] ?? m['preco'];
            final sale = rawSale != null && _toDouble(rawSale) > 0
                ? _toDouble(rawSale)
                : pricing['sale_price']!;
            final rawTax = m['tax_ddp_amount'];
            final taxDdp =
                rawTax != null ? _toDouble(rawTax) : (pricing['tax_ddp'] ?? 0.0);
            final ddpIncluded = m.containsKey('ddp_tax_included')
                ? (m['ddp_tax_included'] == true || m['ddp_tax_included'] == 1)
                : true;
            final rating = _toDouble(m['rating'] ?? m['avaliacao'] ?? m['score']);
            final orders = _toInt(m['orders_count'] ?? m['vendas'] ?? m['orders']);
            final fsRaw = m['is_free_shipping'] ?? m['frete_gratis'];
            final fs = fsRaw == true || fsRaw == 1 || fsRaw == '1';
            final shipFee = _toDouble(m['shipping_fee'] ?? m['preco_frete']);
            var img = (m['main_image_url'] ??
                    m['image'] ??
                    m['imagemUrl'] ??
                    m['itemMainPic'] ??
                    m['productImage'] ??
                    '')
                .toString();
            if (img.startsWith('//')) img = 'https:$img';
            final rawSkus = m['skus'];
            final skus = rawSkus is List
                ? rawSkus
                    .whereType<Map>()
                    .map((s) => Map<String, dynamic>.from(s))
                    .toList()
                : const <Map<String, dynamic>>[];
            return DropshippingProduct(
              id: (m['external_product_id'] ??
                      m['id'] ??
                      m['itemId'] ??
                      m['pid'] ??
                      '')
                  .toString(),
              supplierCode: (m['supplier_code'] ??
                      m['source'] ??
                      'aliexpress')
                  .toString()
                  .toLowerCase(),
              avatarNome: (m['avatar_nome'] ??
                      m['nome_avatar'] ??
                      'GLOBHUBALI')
                  .toString(),
              title: (m['title'] ?? m['nome'] ?? m['productNameEn'] ?? 'Produto')
                  .toString(),
              imageUrl: img,
              costPrice: cost,
              salePrice: sale,
              taxDdpAmount: taxDdp,
              taxDdpIncludedInSalePrice: ddpIncluded,
              currency: (m['currency_sale'] ?? m['currency'] ?? 'BRL').toString(),
              rating: rating,
              ordersCount: orders,
              freeShipping: fs,
              shippingFee: shipFee,
              winningScore: (m['winning_score'] as num?)?.toDouble() ??
                  DropshippingCoreService.computeWinningScore(
                    rating: rating,
                    orders: orders,
                    freeShipping: fs,
                    marginPct: pricing['margin_pct'] ?? 35.0,
                  ),
              skuId: (m['sku_id'] ?? '').toString(),
              description: (m['description'] ?? '').toString(),
              skus: skus,
            );
          }).toList();
          if (supplierErrors.isNotEmpty) {
            final details = supplierErrors.entries
                .map((e) => '${e.key}: ${e.value}')
                .join(' | ');
            _statusMsg = 'Aviso de fornecedor: $details';
          }
        }
      } else {
        _products = [];
        final errText = (res['error'] ?? res['message'] ?? '').toString().trim();
        final codeText = (res['code'] ?? '').toString().trim();
        if (errText.isNotEmpty) {
          _statusMsg = codeText == 'PHP_SERVER_UNREACHABLE'
              ? 'Backend inacessível: $errText'
              : errText;
        } else {
          _statusMsg =
              'Backend não retornou lista de produtos. Verifique se class-omni-dropshipping-pro.php está em C:\\laragon\\www\\servshop\\wp-content\\plugins\\omni-multidropshipping-core\\includes\\integrations\\ e se o servidor WordPress/Laragon está online.';
        }
      }
    } catch (e) {
      _products = [];
      _statusMsg = 'Falha de conexão ao consultar o catálogo: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _checkout(BuildContext ctx) async {
    final address = _addressCtrl.text.trim();
    final taxId = _taxIdCtrl.text.trim();
    if (address.length < 8) {
      setState(() {
        _statusMsg = 'Informe o endereço completo de entrega antes de finalizar.';
      });
      return;
    }
    if (taxId.replaceAll(RegExp(r'\D'), '').length < 11) {
      setState(() {
        _statusMsg = 'Informe um CPF (11 dígitos) ou CNPJ (14 dígitos) válido para desembaraço DDP.';
      });
      return;
    }
    final p = context.read<OmniDriverProvider>();
    final res = await _core.createOrder(
      userId: p.driver.id,
      paymentGateway: _selectedGateway,
      shippingAddress: {'raw': address},
      buyerTaxId: taxId,
    );
    if (res['success'] == true) {
      await OmniSoundService.playSuccess();
      if (ctx.mounted) {
        Navigator.of(ctx).maybePop();
        setState(() {
          _statusMsg =
              'Pedido ${res['data']?['order']?['order_code']} criado via $_selectedGateway e sincronizado no Firebase RTDB!';
        });
      }
    } else {
      setState(() {
        _statusMsg = (res['error'] ?? 'Falha ao criar pedido.').toString();
      });
    }
  }

  void _openCartSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111111),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: _core,
        builder: (ctx, _) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Carrinho Nexus (${_core.cartItemCount})',
                    style: const TextStyle(
                      color: OmniTheme.neonCyan,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              if (_core.cart.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'Seu carrinho está vazio.',
                      style: TextStyle(color: OmniTheme.slate400),
                    ),
                  ),
                )
              else ...[
                ..._core.cart.asMap().entries.map((entry) {
                  final i = entry.key;
                  final item = entry.value;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      item.product.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${item.product.avatarNome} • R\$ ${item.unitPrice.toStringAsFixed(2)} + Frete R\$ ${item.shippingFee.toStringAsFixed(2)}',
                      style: const TextStyle(
                          color: OmniTheme.slate400, fontSize: 11),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline,
                              color: OmniTheme.rose500, size: 18),
                          onPressed: () => _core.updateCartQuantity(
                            i,
                            -1,
                            userId: context.read<OmniDriverProvider>().driver.id,
                          ),
                        ),
                        Text(
                          '${item.quantity}',
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline,
                              color: OmniTheme.neonCyan, size: 18),
                          onPressed: () => _core.updateCartQuantity(
                            i,
                            1,
                            userId: context.read<OmniDriverProvider>().driver.id,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(color: Color(0xFF222222)),
                _summaryRow('Subtotal', _core.cartSubtotal),
                _summaryRow('Frete Estimado', _core.cartShippingTotal),
                _summaryRow(
                  _core.allCartTaxesIncluded
                      ? 'Impostos DDP (já inclusos)'
                      : 'Impostos DDP (Remessa Conforme)',
                  _core.cartTaxDdpTotal,
                ),
                _summaryRow('Total Final', _core.cartGrandTotal, highlight: true),
                const SizedBox(height: 10),
                const Text(
                  'Forma de Pagamento',
                  style: TextStyle(color: OmniTheme.slate400, fontSize: 11),
                ),
                const SizedBox(height: 6),
                StatefulBuilder(
                  builder: (gwCtx, setGwState) => Wrap(
                    spacing: 6,
                    children: [
                      for (final gw in const [
                        ('mercadopago', 'Mercado Pago'),
                        ('pix', 'Pix'),
                        ('stripe', 'Stripe'),
                        ('paypal', 'PayPal'),
                      ])
                        ChoiceChip(
                          selected: _selectedGateway == gw.$1,
                          selectedColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.22),
                          label: Text(gw.$2, style: const TextStyle(fontSize: 11)),
                          onSelected: (_) {
                            setState(() => _selectedGateway = gw.$1);
                            setGwState(() {});
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _addressCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Endereço de Entrega',
                    hintText: 'Rua, número, cidade, UF, CEP',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _taxIdCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'CPF/CNPJ (exigido para alfândega DDP)',
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _checkout(ctx),
                    icon: const Icon(Icons.shopping_bag_rounded),
                    label: Text(
                      'Finalizar Pedido (${_selectedGateway.toUpperCase()})',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  void _openOrdersSheet() {
    final userId = context.read<OmniDriverProvider>().driver.id;
    _core.listOrders(userId: userId);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111111),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: _core,
        builder: (ctx, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Meus Pedidos (${_core.orders.length})',
                      style: const TextStyle(
                        color: OmniTheme.neonCyan,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
                if (_core.orders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Nenhum pedido encontrado.',
                        style: TextStyle(color: OmniTheme.slate400),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _core.orders.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: Color(0xFF222222)),
                      itemBuilder: (_, idx) {
                        final o = _core.orders[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${o['order_code'] ?? 'Pedido'} • ${o['status'] ?? ''}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            'Gateway: ${o['payment_gateway'] ?? ''} • ${o['created_at'] ?? ''}',
                            style: const TextStyle(
                              color: OmniTheme.slate400,
                              fontSize: 11,
                            ),
                          ),
                          trailing: Text(
                            'R\$ ${((o['total_amount'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(2)}',
                            style: OmniTheme.monoStyle(
                              fontSize: 12,
                              color: OmniTheme.neonCyan,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openProductDetailSheet(DropshippingProduct prod) {
    var selectedSkuIdx = 0;
    var qty = 1;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111111),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final hasSkus = prod.skus.isNotEmpty;
          final activeSku = hasSkus ? prod.skus[selectedSkuIdx] : null;
          final displayPrice =
              (activeSku?['price'] as num?)?.toDouble() ?? prod.salePrice;
          final skuId = (activeSku?['sku_id'] ?? prod.skuId).toString();
          final skuImg = (activeSku?['image'] ?? prod.imageUrl).toString();
          final skuStock = (activeSku?['stock'] as num?)?.toInt();
          final variantLabel = activeSku != null
              ? (activeSku['properties'] is Map
                  ? (activeSku['properties'] as Map).values.join(' / ')
                  : (activeSku['label'] ?? skuId).toString())
              : 'Padrão';
          final cleanDesc = prod.description
              .replaceAll(RegExp(r'<[^>]*>'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OmniPillBadge(
                          text: prod.avatarNome,
                          color: OmniTheme.neonCyan,
                          fontSize: 9.5,
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.white),
                        ),
                      ],
                    ),
                    if (skuImg.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Image.network(
                            skuImg,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                              child: Icon(Icons.inventory_2_rounded,
                                  color: OmniTheme.slate500, size: 48),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      prod.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${prod.rating > 0 ? "★ ${prod.rating.toStringAsFixed(1)}" : "Novo"} • ${prod.ordersCount} pedidos • Score IA ${prod.winningScore.toStringAsFixed(0)}/100',
                      style: const TextStyle(
                        color: OmniTheme.neonEmerald,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'R\$ ${displayPrice.toStringAsFixed(2)}${prod.taxDdpIncludedInSalePrice && prod.taxDdpAmount > 0 ? " (DDP incluso)" : ""}',
                      style: OmniTheme.monoStyle(
                        fontSize: 18,
                        color: OmniTheme.neonCyan,
                      ),
                    ),
                    if (skuStock != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Estoque informado: $skuStock',
                        style: const TextStyle(
                            color: OmniTheme.slate400, fontSize: 11),
                      ),
                    ],
                    if (hasSkus) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Variações / SKU',
                        style: TextStyle(
                          color: OmniTheme.slate300,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var i = 0; i < prod.skus.length; i++)
                            ChoiceChip(
                              selected: selectedSkuIdx == i,
                              selectedColor:
                                  OmniTheme.alpha(OmniTheme.neonCyan, 0.25),
                              label: Text(
                                prod.skus[i]['properties'] is Map
                                    ? (prod.skus[i]['properties'] as Map)
                                        .values
                                        .join(' / ')
                                    : (prod.skus[i]['sku_id'] ?? 'SKU ${i + 1}')
                                        .toString(),
                                style: const TextStyle(fontSize: 11),
                              ),
                              onSelected: (_) =>
                                  setModal(() => selectedSkuIdx = i),
                            ),
                        ],
                      ),
                    ],
                    if (cleanDesc.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        cleanDesc,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OmniTheme.slate300,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline,
                              color: OmniTheme.rose500),
                          onPressed: () {
                            if (qty > 1) setModal(() => qty--);
                          },
                        ),
                        Text(
                          '$qty',
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline,
                              color: OmniTheme.neonCyan),
                          onPressed: () => setModal(() => qty++),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              _core.addToCart(
                                product: prod,
                                skuId: skuId.isNotEmpty ? skuId : prod.id,
                                variantLabel: variantLabel,
                                quantity: qty,
                                userId: context
                                    .read<OmniDriverProvider>()
                                    .driver
                                    .id,
                              );
                              Navigator.pop(ctx);
                              setState(() {
                                _statusMsg =
                                    'Adicionado $qty× ${prod.title} ($variantLabel) ao carrinho.';
                              });
                            },
                            icon: const Icon(Icons.add_shopping_cart_rounded),
                            label: const Text('Adicionar ao Carrinho'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _summaryRow(String label, double value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: highlight ? Colors.white : OmniTheme.slate400,
              fontWeight: highlight ? FontWeight.w900 : FontWeight.w600,
              fontSize: highlight ? 14 : 12,
            ),
          ),
          Text(
            'R\$ ${value.toStringAsFixed(2)}',
            style: OmniTheme.monoStyle(
              fontSize: highlight ? 14 : 12,
              color: highlight ? OmniTheme.neonCyan : Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();
    final coreWatch = context.watch<DropshippingCoreService>();
    final visible = _products.where((prod) {
      if (_onlyFreeShipping && !prod.freeShipping) return false;
      if (_selectedSupplier != 'ALL') {
        final sel = _selectedSupplier.toUpperCase();
        final av = prod.avatarNome.toUpperCase();
        final sc = prod.supplierCode.toUpperCase();
        final isAliAlias = (sel == 'GLOBHUBALI' || sel == 'ALIEXPRESS') &&
            (av == 'GLOBHUBALI' || sc == 'ALIEXPRESS');
        final isCjAlias = (sel == 'LOGIXC4' || sel == 'CJ_DROPSHIPPING' || sel == 'C4_DROPSHIPPING') &&
            (av == 'LOGIXC4' || sc == 'CJ_DROPSHIPPING' || sc == 'C4_DROPSHIPPING');
        if (!isAliAlias && !isCjAlias && av != sel && sc != sel) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (_sortBy) {
      case 'price_asc':
        visible.sort((a, b) => a.salePrice.compareTo(b.salePrice));
        break;
      case 'price_desc':
        visible.sort((a, b) => b.salePrice.compareTo(a.salePrice));
        break;
      case 'orders_desc':
        visible.sort((a, b) => b.ordersCount.compareTo(a.ordersCount));
        break;
      case 'score_desc':
        visible.sort((a, b) => b.winningScore.compareTo(a.winningScore));
        break;
      default:
        break;
    }

    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text(
          'Nexus Super Dropshipping',
          style: TextStyle(
            color: OmniTheme.neonCyan,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Meus Pedidos',
            onPressed: _openOrdersSheet,
            icon: const Icon(Icons.receipt_long_rounded,
                color: OmniTheme.neonCyan),
          ),
          IconButton(
            tooltip: 'Hub Estendido (WebRTC, Clima, Marketing, IA)',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DropshippingExtendedHubScreen(),
              ),
            ),
            icon: const Icon(Icons.hub_rounded, color: OmniTheme.neonCyan),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                onPressed: _openCartSheet,
                icon: const Icon(Icons.shopping_cart_rounded,
                    color: OmniTheme.neonCyan),
              ),
              if (coreWatch.cartItemCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: OmniTheme.neonRose,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${coreWatch.cartItemCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _loadCatalog(),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Buscar em AliExpress, CJ e fornecedores ativos...',
                    prefixIcon: Icon(Icons.search_rounded,
                        color: OmniTheme.neonCyan),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _loading ? null : _loadCatalog,
                child: const Text('Buscar'),
              ),
            ],
          ),
          if (p.isAuthorizedAppOwner &&
              ((_aliTokenState ?? '').isNotEmpty || (_cjTokenState ?? '').isNotEmpty)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if ((_aliTokenState ?? '').isNotEmpty)
                  OmniPillBadge(
                    text: 'ALI TOKEN: ${_aliTokenState!.toUpperCase()}',
                    color: _aliTokenState == 'valid'
                        ? OmniTheme.neonEmerald
                        : OmniTheme.amber400,
                    fontSize: 9,
                  ),
                if ((_cjTokenState ?? '').isNotEmpty)
                  OmniPillBadge(
                    text: 'CJ TOKEN: ${_cjTokenState!.toUpperCase()}',
                    color: _cjTokenState == 'valid'
                        ? OmniTheme.neonEmerald
                        : OmniTheme.amber400,
                    fontSize: 9,
                  ),
                ActionChip(
                  avatar: const Icon(Icons.refresh_rounded,
                      size: 14, color: OmniTheme.neonCyan),
                  label: const Text(
                    'Renovar AliExpress',
                    style: TextStyle(fontSize: 10, color: OmniTheme.neonCyan),
                  ),
                  backgroundColor: const Color(0xFF111111),
                  side: BorderSide(
                    color: OmniTheme.alpha(OmniTheme.neonCyan, 0.45),
                  ),
                  onPressed: _loading ? null : _refreshAliTokenAndReload,
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final sup in <String>{
                  'ALL',
                  'GLOBHUBALI',
                  'LOGIXC4',
                  ..._products.map((prod) => prod.avatarNome.toUpperCase()).where((s) => s.isNotEmpty),
                  ...DropshippingSupplierIds.all.map((id) => id.toUpperCase()),
                })
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: _selectedSupplier == sup,
                      selectedColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.22),
                      label: Text(
                        sup,
                        style: const TextStyle(fontSize: 10.5),
                      ),
                      onSelected: (_) {
                        setState(() => _selectedSupplier = sup);
                        _loadCatalog(forceLive: sup != 'ALL');
                      },
                    ),
                  ),
                FilterChip(
                  selected: _onlyFreeShipping,
                  selectedColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.22),
                  label: const Text('Frete Grátis',
                      style: TextStyle(fontSize: 11)),
                  onSelected: (v) {
                    setState(() => _onlyFreeShipping = v);
                    _loadCatalog();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Icon(Icons.sort_rounded, size: 15, color: OmniTheme.slate400),
                const SizedBox(width: 6),
                for (final sOpt in const [
                  ('relevance', 'Relevância'),
                  ('price_asc', 'Menor preço'),
                  ('price_desc', 'Maior preço'),
                  ('orders_desc', 'Mais vendidos'),
                  ('score_desc', 'Score IA'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: _sortBy == sOpt.$1,
                      selectedColor: OmniTheme.alpha(OmniTheme.amber400, 0.20),
                      label: Text(sOpt.$2, style: const TextStyle(fontSize: 10.5)),
                      onSelected: (_) => setState(() => _sortBy = sOpt.$1),
                    ),
                  ),
              ],
            ),
          ),
          if (_statusMsg != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: OmniTheme.neonCardDecoration(
                color: const Color(0xFF111111),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _statusMsg!,
                    style: const TextStyle(color: OmniTheme.slate300, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _loadCatalog(forceLive: true),
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text('Tentar novamente', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: OmniTheme.neonCyan),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemCount: visible.length,
              itemBuilder: (_, idx) {
                final prod = visible[idx];
                final fav = _core.favorites.contains(prod.compositeId);
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _openProductDetailSheet(prod),
                  child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: OmniTheme.neonCardDecoration(
                    color: const Color(0xFF111111),
                    radius: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          OmniPillBadge(
                            text: prod.avatarNome,
                            color: OmniTheme.neonCyan,
                            fontSize: 8.5,
                          ),
                          InkWell(
                            onTap: () => _core.toggleFavorite(prod.compositeId),
                            child: Icon(
                              fav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: fav
                                  ? OmniTheme.neonRose
                                  : OmniTheme.slate400,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0A0A),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: prod.imageUrl.isNotEmpty
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    prod.imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.inventory_2_rounded,
                                      color: OmniTheme.slate500,
                                    ),
                                  ),
                                )
                              : const Icon(
                                  Icons.inventory_2_rounded,
                                  color: OmniTheme.slate500,
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        prod.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        prod.rating > 0
                            ? 'Score IA: ${prod.winningScore.toStringAsFixed(0)}/100 • ★ ${prod.rating.toStringAsFixed(1)}'
                            : 'Score IA: ${prod.winningScore.toStringAsFixed(0)}/100 • Novo',
                        style: const TextStyle(
                          color: OmniTheme.neonEmerald,
                          fontSize: 9.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'R\$ ${prod.salePrice.toStringAsFixed(2)}${prod.freeShipping ? " • Frete grátis" : (prod.shippingFee > 0 ? " + R\$ ${prod.shippingFee.toStringAsFixed(2)}" : "")}',
                        style: OmniTheme.monoStyle(
                          fontSize: 12.5,
                          color: OmniTheme.neonCyan,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        height: 30,
                        child: ElevatedButton(
                          onPressed: () => _core.addToCart(
                            product: prod,
                            skuId: prod.skuId.isNotEmpty ? prod.skuId : prod.id,
                            userId: context.read<OmniDriverProvider>().driver.id,
                          ),
                          child: const Text(
                            'ADICIONAR',
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                );
              },
            ),
        ],
      ),
    );
  }
}
