import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/planilhas/evolucao_planilha.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  test(
    'Adesão usa vermelho, laranja e duas intensidades de verde nas transições',
    () {
      for (final percentage in [0, 10, 20, 39]) {
        expect(corProgressoPlanilha(percentage), const Color(0xFFE66D72));
      }
      for (final percentage in [40, 50, 69]) {
        expect(corProgressoPlanilha(percentage), const Color(0xFFF0AA58));
      }
      for (final percentage in [70, 79]) {
        expect(corProgressoPlanilha(percentage), const Color(0xFF72D49E));
      }
      for (final percentage in [80, 90, 100]) {
        expect(corProgressoPlanilha(percentage), StriderUI.activeText);
      }
    },
  );
}
