import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:strider/repositorio_sincronizacao.dart';

const usuario = '11111111-1111-4111-8111-111111111111';
Map<String, dynamic> perfil(int revisao) => {
  'user_id': usuario,
  'revision': revisao,
  'moedas': 120,
  'nivel': 1,
  'xp': 180,
  'km_total': 5,
  'corridas': 26,
  'nome': 'Ana',
  'avatar': '🏃',
  'moldura_equipada': 'Padrao',
  'molduras_compradas': ['Padrao'],
};
Map<String, dynamic> corrida(int i) => {
  'user_id': usuario,
  'id': 'run-$i',
  'recorded_at': '2026-11-01T10:00:00Z',
  'distancia_km': 5,
  'segundos_totais': 1500,
  'rota': [],
};
Future<SupabaseClient> cliente(http.Client httpClient) async {
  final c = SupabaseClient(
    'https://strider.test',
    'chave-apenas-de-teste',
    httpClient: httpClient,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final exp =
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000;
  final jwt = base64Url
      .encode(
        utf8.encode(
          jsonEncode({'exp': exp, 'sub': usuario, 'role': 'authenticated'}),
        ),
      )
      .replaceAll('=', '');
  await c.auth.recoverSession(
    jsonEncode({
      'access_token': 'header.$jwt.signature',
      'expires_at': exp,
      'expires_in': 3600,
      'refresh_token': 'mock',
      'token_type': 'bearer',
      'user': {
        'id': usuario,
        'aud': 'authenticated',
        'role': 'authenticated',
        'app_metadata': {},
        'user_metadata': {},
        'created_at': '2026-01-01T00:00:00Z',
      },
    }),
  );
  return c;
}

http.Response resposta(Object? v) => http.Response(
  jsonEncode(v),
  200,
  headers: {'content-type': 'application/json'},
);

http.Client mock(Future<http.Response> Function(http.Request) handler) =>
    MockClient((request) async {
      final response =
          (request.url.path.endsWith('strider_activity_details') ||
              request.url.path.endsWith('strider_hidden_activities'))
          ? resposta([])
          : await handler(request);
      return http.Response.bytes(
        response.bodyBytes,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    });

void main() {
  test(
    'metadados privados usam RPC autenticada e não alteram recompensas',
    () async {
      Map? payload;
      final c = await cliente(
        mock((r) async {
          payload = jsonDecode(r.body) as Map;
          return resposta(null);
        }),
      );
      try {
        await RepositorioSupabase(c).enviar(usuario, 'activity', 'op', {
          'id': 'run-1',
          'details': {
            'title': 'Treino',
            'private_notes': 'Só minha',
            'activity_type': 'walk',
            'media': [],
          },
        });
        expect(payload?['p_expected_user'], usuario);
        expect(payload?['p_data']['details']['private_notes'], 'Só minha');
        expect(payload?['p_data']['details']['media'], isEmpty);
      } finally {
        await c.dispose();
      }
    },
  );

  test(
    'sincronização preserva prestígio, carreira e base visual confirmados',
    () async {
      final c = await cliente(
        mock((r) async {
          if (r.url.path.endsWith('strider_ensure_profile')) {
            return resposta(null);
          }
          return resposta({
            'profile': {
              ...perfil(8),
              'km_total': 2250,
              'prestige': 2,
              'prestige_base_km': 2250,
            },
            'runs': [],
          });
        }),
      );
      try {
        final snapshot = await RepositorioSupabase(c).recuperar();
        expect(snapshot.perfil['kmTotal'], 2250.0);
        expect(snapshot.perfil['prestigioBaseKm'], 2250.0);
        expect(snapshot.perfil['prestigio'], 2);
        expect(snapshot.perfil['moedas'], 120);
      } finally {
        await c.dispose();
      }
    },
  );
  test(
    'SDK real pagina por cursor e converte dados e pace sem perder precisão de tipos',
    () async {
      var paginas = 0;
      final c = await cliente(
        mock((request) async {
          if (request.url.path.endsWith('strider_ensure_profile')) {
            return resposta(null);
          }
          final body = jsonDecode(request.body) as Map;
          paginas++;
          if (paginas == 1) {
            expect(body['p_before_date'], isNull);
            return resposta({
              'profile': perfil(1),
              'runs': List.generate(25, corrida),
            });
          }
          expect(body['p_before_id'], 'run-24');
          expect(body['p_before_date'], '2026-11-01T10:00:00Z');
          return resposta({
            'profile': perfil(1),
            'runs': [corrida(25)],
          });
        }),
      );
      try {
        final foto = await RepositorioSupabase(c).recuperar();
        expect(paginas, 2);
        expect(foto.corridas, hasLength(26));
        expect(foto.perfil['kmTotal'], isA<double>());
        expect(foto.corridas.first['paceMedio'], '5\'00"/km');
      } finally {
        await c.dispose();
      }
    },
  );
  test(
    'mudança de revisão entre páginas reinicia a leitura e descarta página antiga',
    () async {
      var paginas = 0;
      final c = await cliente(
        mock((r) async {
          if (r.url.path.endsWith('strider_ensure_profile')) {
            return resposta(null);
          }
          paginas++;
          if (paginas == 1) {
            return resposta({
              'profile': perfil(1),
              'runs': List.generate(25, corrida),
            });
          }
          if (paginas == 2) {
            return resposta({
              'profile': perfil(2),
              'runs': [corrida(25)],
            });
          }
          expect((jsonDecode(r.body) as Map)['p_before_id'], isNull);
          return resposta({
            'profile': perfil(2),
            'runs': [corrida(99)],
          });
        }),
      );
      try {
        final foto = await RepositorioSupabase(c).recuperar();
        expect(paginas, 3);
        expect(foto.corridas.single['id'], 'run-99');
      } finally {
        await c.dispose();
      }
    },
  );
  test(
    'RPC inclui proprietário esperado e rejeição de perfil não é tratada como falha de rede',
    () async {
      final c = await cliente(
        mock((r) async {
          expect(r.url.path, endsWith('strider_apply_operation'));
          final body = jsonDecode(r.body) as Map;
          expect(body['p_expected_user'], usuario);
          expect(body['p_kind'], 'profile');
          return http.Response(
            jsonEncode({
              'code': '22023',
              'message': 'Invalid profile',
              'details': null,
              'hint': null,
            }),
            400,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      try {
        await expectLater(
          RepositorioSupabase(c).enviar(
            usuario,
            'profile',
            '22222222-2222-4222-8222-222222222222',
            {'frame': 'Neon'},
          ),
          throwsA(isA<OperacaoRejeitada>()),
        );
      } finally {
        await c.dispose();
      }
    },
  );
}
