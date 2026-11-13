import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/servico_perfil_fisico.dart';
import 'package:strider/modelos/dados_fisicos.dart';
import 'package:strider/repositorio_sincronizacao.dart';
import 'repositorio_sincronizacao_test.dart' as api;

void main() {
  test(
    'dados físicos confirmados sobrevivem offline e não atravessam contas',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final temp = await Directory.systemTemp.createTemp('strider_physical_');
      await databaseFactory.setDatabasesPath(temp.path);
      SharedPreferences.setMockInitialValues({});
      ServicoArmazenamento.identificarUsuario = () => api.usuario;
      bool offline = false;
      const body = {
        'weight_kg': 70.5,
        'height_cm': 175,
        'age_years': 35,
        'gender': 'nao_informado',
      };
      final c = await api.cliente(
        api.mock((r) async {
          if (offline) throw const SocketException('offline');
          if (r.url.path.endsWith('strider_ensure_profile')) {
            return api.resposta(null);
          }
          if (r.url.path.endsWith('strider_sync_page')) {
            return api.resposta({
              'profile': api.perfil(1),
              'runs': [],
              'physical_profile': body,
            });
          }
          return api.resposta(body);
        }),
      );
      try {
        final service = ServicoPerfilFisico(cliente: c);
        await service.salvar(
          const DadosFisicos(
            pesoKg: 70.5,
            alturaCm: 175,
            idade: 35,
            genero: 'nao_informado',
          ),
        );
        expect(
          (await ServicoArmazenamento.carregarDados())['fisico']['weight_kg'],
          70.5,
        );
        final snapshot = await RepositorioSupabase(c).recuperar();
        expect(snapshot.perfil['fisico'], body);
        offline = true;
        expect((await service.carregar())!.pesoKg, 70.5);
        ServicoArmazenamento.identificarUsuario = () => null;
        expect((await ServicoArmazenamento.carregarDados())['fisico'], isNull);
        await expectLater(service.carregar(), throwsA(isA<SocketException>()));
      } finally {
        await c.dispose();
        await ServicoArmazenamento.fechar();
        ServicoArmazenamento.identificarUsuario = () => null;
        await temp.delete(recursive: true);
      }
    },
  );
}
