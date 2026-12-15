# Animação por quilômetro

A tela de GPS exibe uma celebração a cada quilômetro inteiro da distância já
validada pelo rastreamento. Não há alteração nos filtros GPS, nas parciais, no
cronômetro, no coach de voz, na pontuação ou no salvamento da atividade.

- Cada marco é apresentado uma vez por corrida. Pausar e retomar não o repete.
- Recuperar uma gravação local começa após os quilômetros já registrados.
- Animações normais duram 3,8 segundos. Múltiplos de cinco duram 4,6 segundos,
  com um aro mais destacado, marcas externas e mensagens especiais.
- O corredor pode dispensar tocando na animação ou no botão de fechar.
- Em segundo plano não há apresentação visual. Ao voltar, aparece somente o
  marco novo mais recente, evitando uma sequência sobre os controles da corrida.
- Durante pausa, salvamento e telas sobrepostas, a celebração fica oculta.
- As frases usam o catálogo existente em português, inglês e espanhol. Os
  conjuntos se alternam sem limite de quilometragem e sem requisições externas.
- Reduzir movimento mantém o desenho estático pelo mesmo tempo de leitura.
- O número 1 mantém o vetor aprovado na prévia, inclusive em números compostos.

Implementação: `lib/ui/celebracao_quilometros.dart`, com controle de marcos em
`lib/modelos/marcos_quilometro.dart` e integração em `lib/telas/tela_gps.dart`.

Validação automatizada cobre limites inteiros, duplicação, recuperação, novo
treino, segundo plano, encerramento do widget, múltiplos de cinco, traduções,
telas pequenas, paisagem e texto ampliado. O teste em aparelho durante corrida
real continua sendo necessário para confirmar fluidez e consumo no dispositivo.
