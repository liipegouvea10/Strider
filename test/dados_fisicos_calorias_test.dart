import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/dados_fisicos.dart';
import 'package:strider/calorias_corrida.dart';
import 'package:strider/servico_perfil_fisico.dart';
import 'package:strider/telas/tela_acesso_perfil.dart';
import 'package:strider/telas/tela_dados_fisicos.dart';
import 'package:strider/ui/strider_ui.dart';

const perfil = DadosFisicos(
  pesoKg: 70,
  alturaCm: 175,
  idade: 35,
  genero: 'nao_informado',
);

class PerfilFalso extends ServicoPerfilFisico {
  DadosFisicos? valor;
  bool falhar = false;
  @override
  Future<DadosFisicos?> carregar() async {
    if (falhar) throw Exception('offline');
    return valor;
  }

  @override
  Future<void> salvar(DadosFisicos p) async {
    if (falhar) throw Exception('offline');
    valor = p;
  }
}

void main() {
  test(
    'dados invalidam NaN, idade fracionária, números fora dos limites e gênero desconhecido',
    () {
      expect(perfil.valido, isTrue);
      expect(
        DadosFisicos.fromMap({...perfil.toMap(), 'age_years': 35.5}),
        isNull,
      );
      expect(
        DadosFisicos.fromMap({...perfil.toMap(), 'weight_kg': double.nan}),
        isNull,
      );
      expect(DadosFisicos.fromMap({...perfil.toMap(), 'height_cm': 0}), isNull);
      expect(
        DadosFisicos.fromMap({...perfil.toMap(), 'gender': 'desconhecido'}),
        isNull,
      );
    },
  );
  test('MET adulto usa velocidade e fórmula dimensional correta', () {
    expect(CaloriasCorrida.metAdulto(10), 9.3);
    expect(
      CaloriasCorrida.taxaKcalMin(perfil, 10)! * 30,
      closeTo(341.775, .0001),
    );
    expect(CaloriasCorrida.taxaKcalMin(perfil, 0), isNull);
    expect(CaloriasCorrida.taxaKcalMin(perfil, double.nan), isNull);
    expect(
      CaloriasCorrida.taxaKcalMin(
        const DadosFisicos(
          pesoKg: 140,
          alturaCm: 175,
          idade: 35,
          genero: 'feminino',
        ),
        10,
      ),
      closeTo(CaloriasCorrida.taxaKcalMin(perfil, 10)! * 2, .0001),
    );
  });
  test('idade seleciona referência 60+ sem aplicar o MET60 à base 3,5', () {
    const p = DadosFisicos(
      pesoKg: 70,
      alturaCm: 170,
      idade: 60,
      genero: 'masculino',
    );
    expect(CaloriasCorrida.taxaKcalMin(p, 5.7936384), closeTo(8.0325, .00001));
    expect(CaloriasCorrida.taxaKcalMin(p, 11.265408), closeTo(14.931, .00001));
    expect(
      CaloriasCorrida.taxaKcalMin(
        const DadosFisicos(
          pesoKg: 70,
          alturaCm: 170,
          idade: 18,
          genero: 'feminino',
        ),
        10,
      ),
      isNull,
    );
  });
  test(
    'contador não duplica segundos, não acumula pausa e reinicia por treino',
    () {
      final e = CaloriasCorrida();
      e.atualizar(segundosAtivos: 60, distanciaKm: 1 / 6, perfil: perfil);
      final antes = e.kcal;
      e.atualizar(segundosAtivos: 60, distanciaKm: 1 / 6, perfil: perfil);
      expect(e.kcal, antes);
      e.atualizar(segundosAtivos: 90, distanciaKm: .25, perfil: perfil);
      expect(e.kcal, closeTo(antes * 1.5, .00001));
      e.atualizar(segundosAtivos: 91, distanciaKm: .25, perfil: perfil);
      expect(e.kcal, greaterThan(antes));
      e.reiniciar();
      expect(e.kcal, 0);
      e.atualizar(segundosAtivos: 60, distanciaKm: 0, perfil: perfil);
      expect(e.kcal, 0);
      e.atualizar(segundosAtivos: 120, distanciaKm: 1, perfil: null);
      expect(e.kcal, 0);
    },
  );
  testWidgets('gate libera perfil concluído e segura perfil ausente', (
    tester,
  ) async {
    final service = PerfilFalso()..valor = perfil;
    await tester.pumpWidget(
      MaterialApp(
        home: TelaAcessoPerfil(
          service: service,
          destino: const Text('Dashboard de teste'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard de teste'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: TelaAcessoPerfil(
          key: const ValueKey('novo'),
          service: PerfilFalso(),
          destino: const Text('Dashboard de teste'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TelaDadosFisicos), findsOneWidget);
    expect(find.text('Dashboard de teste'), findsNothing);
  });
  testWidgets(
    'formulário valida, aceita vírgula, salva e só então libera destino',
    (tester) async {
      final service = PerfilFalso();
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaAcessoPerfil(
            service: service,
            destino: const Text('Dashboard de teste'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final e in [
        ('Peso (kg)', '70,5'),
        ('Altura (cm)', '175'),
        ('Idade', '35'),
      ]) {
        await tester.enterText(find.widgetWithText(TextFormField, e.$1), e.$2);
      }
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prefiro não informar').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('SALVAR E CONTINUAR'));
      await tester.tap(find.text('SALVAR E CONTINUAR'));
      await tester.pumpAndSettle();
      expect(service.valor!.pesoKg, 70.5);
      expect(find.text('Dashboard de teste'), findsOneWidget);
    },
  );
  testWidgets('falha de leitura não ignora onboarding nem abre Dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TelaAcessoPerfil(
          service: PerfilFalso()..falhar = true,
          destino: const Text('Dashboard de teste'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('TENTAR NOVAMENTE'), findsOneWidget);
    expect(find.text('Dashboard de teste'), findsNothing);
  });
}
