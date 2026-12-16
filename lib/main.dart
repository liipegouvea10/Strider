import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'mapa/configuracao_mapbox.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'telas/tela_splash.dart';
import 'ui/strider_ui.dart';
import 'ui/idioma_strider.dart';
import 'ui/moldura_premium.dart';
import 'l10n/texto_strider.dart';
import 'servico_armazenamento.dart';
import 'repositorio_sincronizacao.dart';
import 'sincronizacao_app.dart';
import 'convites_strider.dart';
import 'social/servico_push.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ConfiguracaoMapbox.iniciar();
  LicenseRegistry.addLicense(() async* {
    for (final family in ['BarlowCondensed', 'PlusJakartaSans']) {
      yield LicenseEntryWithLineBreaks([
        family,
      ], await rootBundle.loadString('assets/fonts/sport/$family-OFL.txt'));
    }
  });

  await Supabase.initialize(
    authOptions: const FlutterAuthClientOptions(
      persistSession: true,
      autoRefreshToken: true,
    ),
    url: 'https://kmocmybjhlcqxwujfbsq.supabase.co',
    publishableKey: 'sb_publishable_gsfObncawnN8hiJEf6hwqQ_MkAxUahN',
  );

  ServicoArmazenamento.identificarUsuario = () =>
      Supabase.instance.client.auth.currentUser?.id;
  ServicoArmazenamento.remoto = RepositorioSupabase(Supabase.instance.client);
  await IdiomaStrider.carregar();
  await PreferenciaMovimentoMolduras.carregar();
  runApp(const SincronizacaoApp(child: AmbienteMolduras(child: MyApp())));
  ConvitesStrider.iniciar();
  ServicoPush.iniciar();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<IdiomaStrider>(
      valueListenable: IdiomaStrider.atual,
      builder: (context, idioma, home) => MaterialApp(
        title: 'Strider',
        debugShowCheckedModeBanner: false,
        theme: StriderUI.theme,
        locale: idioma.locale,
        supportedLocales: IdiomaStrider.suportados,
        localizationsDelegates: const [
          IdiomaInterface.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: home,
      ),
      child: const TelaSplash(),
    );
  }
}
