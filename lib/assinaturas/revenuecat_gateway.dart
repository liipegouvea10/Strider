import '../servico_armazenamento.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class ProdutoAssinatura {
  const ProdutoAssinatura({
    required this.plano,
    required this.preco,
    required this.id,
  });
  final String plano, preco, id;
}

class SituacaoAssinatura {
  const SituacaoAssinatura({
    required this.renovacaoDesativada,
    required this.venceEm,
    required this.podeMudarParaPro2,
  });

  final bool renovacaoDesativada, podeMudarParaPro2;
  final DateTime? venceEm;
}

enum ResultadoCompra { confirmadaNaLoja, cancelada, pendente }

abstract interface class GatewayAssinatura {
  Future<List<ProdutoAssinatura>> produtos();
  Future<ResultadoCompra> comprar(String plano, {bool upgrade = false});
  Future<SituacaoAssinatura?> situacao(String plano);
  Future<void> restaurar();
  Future<void> atualizar();
  Future<void> gerenciar();
}

/// A fila impede trocar o App User ID durante uma compra/restauração.
class GatewayRevenueCat implements GatewayAssinatura {
  GatewayRevenueCat._();
  static final instance = GatewayRevenueCat._();
  static const _androidKey = String.fromEnvironment('RC_ANDROID_PUBLIC_KEY');
  static const _iosKey = String.fromEnvironment('RC_IOS_PUBLIC_KEY');
  static const _offering = String.fromEnvironment(
    'RC_OFFERING_ID',
    defaultValue: 'default',
  );
  static const pacotes = {
    'pro1': String.fromEnvironment(
      'RC_PRO1_PACKAGE_ID',
      defaultValue: 'strider_pro1_monthly',
    ),
    'pro2': String.fromEnvironment(
      'RC_PRO2_PACKAGE_ID',
      defaultValue: 'strider_pro2_monthly',
    ),
    'pro3': String.fromEnvironment(
      'RC_LEGEND_PACKAGE_ID',
      defaultValue: 'strider_legend_monthly',
    ),
  };
  Future<void> _fila = Future.value();
  final Map<String, Package> _packages = {};

  String? _catalogUser;
  bool _listenerRegistrado = false;
  DateTime? _ultimaReconciliacao;
  void _observarCliente() {
    if (_listenerRegistrado) return;
    _listenerRegistrado = true;
    Purchases.addCustomerInfoUpdateListener((info) {
      final user = _client.auth.currentUser?.id;
      if (user == null) return;
      final now = DateTime.now();
      if (_ultimaReconciliacao != null &&
          now.difference(_ultimaReconciliacao!).inSeconds < 15) {
        return;
      }
      _ultimaReconciliacao = now;
      // CustomerInfo is a refresh signal; only the verified server grants access.
      _serial(() async {
        if (_client.auth.currentUser?.id != user) return;
        try {
          await atualizar();
          _mesmaConta(user);
          await ServicoArmazenamento.sincronizar();
        } catch (_) {
          /* Pending reconciliation can retry on resume/restore. */
        }
      });
    });
  }

  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  String get _key =>
      defaultTargetPlatform == TargetPlatform.iOS ? _iosKey : _androidKey;
  bool get configurado =>
      _mobile &&
      _key.startsWith(
        defaultTargetPlatform == TargetPlatform.iOS ? 'appl_' : 'goog_',
      );
  SupabaseClient get _client => Supabase.instance.client;
  Future<T> _serial<T>(Future<T> Function() action) {
    final next = _fila.then((_) => action());
    _fila = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  void _mesmaConta(String user) {
    if (_client.auth.currentUser?.id != user) {
      throw StateError('Sua conta mudou. Entre novamente antes de continuar.');
    }
  }

  Future<void> _identificar(String user) async {
    if (!configurado) {
      throw StateError('Assinaturas ainda não estão disponíveis nesta versão.');
    }
    _mesmaConta(user);
    if (!await Purchases.isConfigured) {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.warn : LogLevel.error);
      await Purchases.configure(PurchasesConfiguration(_key)..appUserID = user);
    } else if (await Purchases.appUserID != user) {
      await Purchases.logIn(user);
    }
    _mesmaConta(user);
    _observarCliente();
  }

  /// Nunca restaura compras automaticamente nem usa e-mail como identidade.
  Future<void> sincronizarIdentidade() => _serial(() async {
    if (!configurado) return;
    final user = _client.auth.currentUser?.id;
    _packages.clear();

    _catalogUser = null;
    if (user != null) {
      await _identificar(user);
    } else if (await Purchases.isConfigured && !await Purchases.isAnonymous) {
      await Purchases.logOut();
    }
  });
  Future<void> _catalogo(String user) async {
    final offerings = await Purchases.getOfferings();
    _mesmaConta(user);
    final offering = offerings.all[_offering];
    _packages.clear();
    for (final entry in pacotes.entries) {
      final matches =
          offering?.availablePackages
              .where(
                (p) =>
                    p.identifier == entry.value &&
                    p.storeProduct.subscriptionPeriod == 'P1M',
              )
              .toList() ??
          <Package>[];
      if (matches.length == 1) _packages[entry.key] = matches.single;
    }
    _catalogUser = user;
  }

  @override
  Future<List<ProdutoAssinatura>> produtos() => _serial(() async {
    if (!configurado) return [];
    final user = _client.auth.currentUser?.id;
    if (user == null) return [];
    final options = await _client.rpc(
      'strider_iap_options',
      params: {
        'p_platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
    _mesmaConta(user);
    if (options is! Map || options['enabled'] != true) return [];
    await _identificar(user);
    await _catalogo(user);
    return _packages.entries
        .where((entry) => entry.key != 'pro3')
        .map(
          (e) => ProdutoAssinatura(
            plano: e.key,
            preco: e.value.storeProduct.priceString,
            id: e.value.storeProduct.identifier,
          ),
        )
        .toList();
  });
  @override
  Future<SituacaoAssinatura?> situacao(String plano) => _serial(() async {
    final user = _client.auth.currentUser?.id;
    if (!configurado || user == null) return null;
    await _identificar(user);
    await Purchases.invalidateCustomerInfoCache();
    final info = await Purchases.getCustomerInfo();
    _mesmaConta(user);
    final entitlement = _assinaturaAtiva(info, plano);
    if (entitlement == null) return null;
    final pro1 = _catalogUser == user ? _packages['pro1'] : null;
    return SituacaoAssinatura(
      renovacaoDesativada:
          !entitlement.willRenew && entitlement.unsubscribeDetectedAt != null,
      venceEm: DateTime.tryParse(entitlement.expirationDate ?? ''),
      podeMudarParaPro2:
          plano == 'pro1' &&
          defaultTargetPlatform == TargetPlatform.android &&
          pro1 != null &&
          _packages.containsKey('pro2') &&
          mudancaAndroidParaPro2(info, pro1.storeProduct.identifier) != null,
    );
  });

  @override
  Future<ResultadoCompra> comprar(
    String plano, {
    bool upgrade = false,
  }) => _serial(() async {
    if (plano != 'pro1' && plano != 'pro2') {
      throw StateError('Plano indisponível para novas assinaturas.');
    }
    final user = _client.auth.currentUser?.id;
    if (user == null) throw StateError('Entre na sua conta para assinar.');
    final options = await _client.rpc(
      'strider_iap_options',
      params: {
        'p_platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
    _mesmaConta(user);
    if (options is! Map || options['enabled'] != true) {
      throw StateError('As assinaturas estão temporariamente indisponíveis.');
    }
    await _identificar(user);
    if (upgrade) await Purchases.invalidateCustomerInfoCache();
    // Evita abrir uma segunda assinatura enquanto o webhook da primeira chega.
    final current = await Purchases.getCustomerInfo();
    _mesmaConta(user);
    if (!upgrade && current.activeSubscriptions.isNotEmpty) {
      throw StateError(
        'Você já possui uma assinatura. Atualize o status ou gerencie pela loja.',
      );
    }
    if (upgrade || _catalogUser != user || !_packages.containsKey(plano)) {
      await _catalogo(user);
    }
    final package = _packages[plano];
    if (package == null) {
      throw StateError('Este plano não está disponível na loja.');
    }
    StoreProductChangeInfo? mudanca;
    if (upgrade) {
      final pro1 = _packages['pro1'];
      if (plano == 'pro2' &&
          defaultTargetPlatform == TargetPlatform.android &&
          pro1 != null) {
        mudanca = mudancaAndroidParaPro2(current, pro1.storeProduct.identifier);
      }
      if (mudanca == null) {
        throw StateError(
          'A loja não confirmou um PRO 1 elegível para a troca.',
        );
      }
    }
    try {
      await Purchases.purchase(
        PurchaseParams.package(package, productChangeInfo: mudanca),
      );
      _mesmaConta(user);
      return ResultadoCompra.confirmadaNaLoja;
    } on PlatformException catch (e) {
      if (e.code ==
          PurchasesErrorCode.purchaseCancelledError.index.toString()) {
        return ResultadoCompra.cancelada;
      }
      if (e.code == PurchasesErrorCode.paymentPendingError.index.toString()) {
        return ResultadoCompra.pendente;
      }
      throw StateError(
        'A loja não conseguiu concluir a compra. Verifique sua conta e tente novamente.',
      );
    }
  });
  @override
  Future<void> restaurar() => _serial(() async {
    final user = _client.auth.currentUser?.id;
    if (user == null) throw StateError('Entre na sua conta para restaurar.');
    await _identificar(user);
    await Purchases.restorePurchases();
    _mesmaConta(user);
  });
  @override
  Future<void> atualizar() async {
    final user = _client.auth.currentUser?.id;
    if (user == null) throw StateError('Entre na sua conta.');
    await _client.functions.invoke(
      'strider-billing',
      body: {'action': 'refresh'},
    );
    _mesmaConta(user);
  }

  static const produtoPacote = 'strider_frames_pack';
  static const produtoPlanilhas = 'strider_training_pack';
  Future<String?> precoPacote() =>
      _precoAvulso(produtoPacote, 'strider_frame_sales_enabled');
  Future<String?> precoPlanilhas() =>
      _precoAvulso(produtoPlanilhas, 'strider_training_sales_enabled');
  Future<String?> _precoAvulso(String id, String flag) => _serial(() async {
    final user = _client.auth.currentUser?.id;
    if (!configurado || user == null) return null;
    if (await _client.rpc(flag) != true) return null;
    await _identificar(user);
    final produtos = await Purchases.getProducts([
      id,
    ], productCategory: ProductCategory.nonSubscription);
    _mesmaConta(user);
    return produtos.where((p) => p.identifier == id).firstOrNull?.priceString;
  });
  Future<ResultadoCompra> comprarPacote() =>
      _comprarAvulso(produtoPacote, 'strider_frame_sales_enabled');
  Future<ResultadoCompra> comprarPlanilhas() =>
      _comprarAvulso(produtoPlanilhas, 'strider_training_sales_enabled');
  Future<ResultadoCompra> _comprarAvulso(
    String id,
    String flag,
  ) => _serial(() async {
    final user = _client.auth.currentUser?.id;
    if (user == null || !configurado) {
      throw StateError('Entre na sua conta para adquirir o pacote.');
    }
    if (await _client.rpc(flag) != true) {
      throw StateError('Pacote indisponível.');
    }

    await _identificar(user);
    // Reconsulta o produto para evitar usar preço/conta de uma sessão anterior.
    final products = await Purchases.getProducts([
      id,
    ], productCategory: ProductCategory.nonSubscription);
    _mesmaConta(user);
    if (products.length != 1 || products.single.identifier != id) {
      throw StateError('Produto indisponível na loja.');
    }
    try {
      await Purchases.purchase(PurchaseParams.storeProduct(products.single));
      _mesmaConta(user);
      // Nenhum crédito local: o webhook do servidor confirma a transação.
      return ResultadoCompra.confirmadaNaLoja;
    } on PlatformException catch (e) {
      if (e.code ==
          PurchasesErrorCode.purchaseCancelledError.index.toString()) {
        return ResultadoCompra.cancelada;
      }
      if (e.code == PurchasesErrorCode.paymentPendingError.index.toString()) {
        return ResultadoCompra.pendente;
      }
      throw StateError(
        'A loja não conseguiu concluir a compra do pacote. Tente novamente.',
      );
    }
  });

  @override
  Future<void> gerenciar() => _serial(() async {
    final user = _client.auth.currentUser?.id;
    if (user == null) throw StateError('Entre na sua conta.');
    await _identificar(user);
    final info = await Purchases.getCustomerInfo();
    _mesmaConta(user);
    final url = urlGerenciamentoNativo(
      info.managementURL,
      defaultTargetPlatform,
    );
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw StateError('Não foi possível abrir as assinaturas da loja.');
    }
  });
}

EntitlementInfo? _assinaturaAtiva(CustomerInfo info, String plano) {
  final id = switch (plano) {
    'pro1' => 'strider_pro1',
    'pro2' => 'strider_pro2',
    'pro3' => 'strider_legend',
    _ => null,
  };
  final entitlement = info.entitlements.active[id];
  return entitlement?.isActive == true ? entitlement : null;
}

/// Para trocar produtos no Google Play, usa o SKU da assinatura atual.
StoreProductChangeInfo? mudancaAndroidParaPro2(CustomerInfo info, String pro1) {
  final atual = _assinaturaAtiva(info, 'pro1');
  if (atual == null ||
      atual.store != Store.playStore ||
      atual.ownershipType == OwnershipType.familyShared ||
      _assinaturaAtiva(info, 'pro2') != null ||
      _assinaturaAtiva(info, 'pro3') != null ||
      info.activeSubscriptions.length != 1) {
    return null;
  }
  final ativo = info.activeSubscriptions.single;
  final sku = ativo.split(':').first;
  if (sku != pro1.split(':').first ||
      sku != atual.productIdentifier.split(':').first) {
    return null;
  }
  return StoreProductChangeInfo(
    sku,
    replacementMode: StoreReplacementMode.chargeProratedPrice,
  );
}

/// Somente gerenciamento nas lojas; checkout externo não é aceito.
Uri urlGerenciamentoNativo(String? supplied, TargetPlatform platform) {
  final url = Uri.tryParse(supplied ?? '');
  if (url != null &&
      url.scheme == 'https' &&
      url.userInfo.isEmpty &&
      ((url.host == 'apps.apple.com' && url.path == '/account/subscriptions') ||
          (url.host == 'play.google.com' &&
              url.path == '/store/account/subscriptions'))) {
    return url;
  }
  return Uri.parse(
    platform == TargetPlatform.iOS
        ? 'https://apps.apple.com/account/subscriptions'
        : 'https://play.google.com/store/account/subscriptions',
  );
}
