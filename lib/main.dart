import 'package:flutter/material.dart';
import 'mapa/configuracao_mapbox.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'telas/tela_splash.dart';
import 'ui/strider_ui.dart';
import 'servico_armazenamento.dart';
import 'repositorio_sincronizacao.dart';
import 'sincronizacao_app.dart';
import 'convites_strider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ConfiguracaoMapbox.iniciar();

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
  runApp(const SincronizacaoApp(child: MyApp()));
  ConvitesStrider.iniciar();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strider',
      debugShowCheckedModeBanner: false,
      theme: StriderUI.theme,
      home: const TelaSplash(),
    );
  }
}
