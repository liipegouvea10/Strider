import 'package:flutter/material.dart';

enum DestinoStri {
  inicio,
  corrida,
  semana,
  atividades,
  planilhas,
  proximoTreino,
  feed,
  duelos,
  criarDuelo,
  historicoDuelos,
  clas,
  criarCla,
  ranking,
  perfil,
  editarPerfil,
  amigos,
  patentes,
  trofeus,
  molduras,
  loja,
  planos,
  notificacoes,
  configuracoes,
  dadosFisicos,
  privacidade,
  login,
}

class TopicoStri {
  const TopicoStri(
    this.grupo,
    this.titulo,
    this.icone,
    this.destino,
    this.busca,
    this.passos,
  );
  final String grupo, titulo, busca;
  final IconData icone;
  final DestinoStri destino;
  final List<String> passos;
}

const guiaStrider = [
  TopicoStri(
    'Início',
    'Painel Início',
    Icons.home_outlined,
    DestinoStri.inicio,
    'inicio home tela inicial menu painel atalhos boas vindas',
    [
      'Início abre o Feed. A loja, o Stri e as notificações ficam no topo.',
      'Use a barra inferior para abrir Início, Duelos, Ranking ou Perfil. O botão verde inicia uma atividade.',
    ],
  ),
  TopicoStri(
    'Corridas e GPS',
    'Iniciar uma corrida',
    Icons.directions_run,
    DestinoStri.corrida,
    'gps correr registrar caminhada pedal bicicleta pausar retomar parar finalizar salvar offline sem internet coach voz tts',
    [
      'Abra o Strider Live GPS pelo botão de corrida no centro da barra inferior.',
      'Libere o acesso à localização e toque em Iniciar corrida. Durante a sessão, use os controles para pausar ou retomar.',
      'Finalize e salve. Se estiver sem conexão, a atividade fica no aparelho até a sincronização.',
    ],
  ),
  TopicoStri(
    'Corridas e GPS',
    'Minhas atividades e sincronização',
    Icons.route_outlined,
    DestinoStri.atividades,
    'corrida atividade sumiu nao apareceu dados sincronizar importar historico salvo salvou mapa rota pace ritmo parcial elevacao calorias offline apagar excluir corrida relogio strider watch wear os apple watch',
    [
      'Abra uma atividade para ver o mapa, ritmo, tempo e parciais disponíveis.',
      'Se a corrida foi salva offline, volte a ficar online e confira o status de sincronização no Início.',
      'Para excluir uma atividade da sua lista, deslize o card e confirme.',
    ],
  ),
  TopicoStri(
    'Corridas e GPS',
    'Sua Semana e mês',
    Icons.insights_outlined,
    DestinoStri.semana,
    'estatisticas semana mes mensal quilometragem total desempenho grafico resumo suas corridas',
    [
      'No Perfil, toque em Sua semana.',
      'Use o seletor de período para ver distância, tempo, ritmo, calorias e atividades do intervalo.',
    ],
  ),
  TopicoStri(
    'Planilhas',
    'Montar uma planilha',
    Icons.calendar_month_outlined,
    DestinoStri.planilhas,
    'planilha calendario objetivo meta montar 5k 10k maratona folego rotina escolher horario manha tarde noite alterar planilha',
    [
      'No Perfil, abra Planilhas Strider. Ao criar uma planilha, escolha seu objetivo, os dias disponíveis e o horário.',
      'Confira a agenda antes de ativar. A criação da planilha depende do acesso liberado na conta.',
    ],
  ),
  TopicoStri(
    'Planilhas',
    'Próximo treino e feedback',
    Icons.play_circle_outline,
    DestinoStri.proximoTreino,
    'meu treino de hoje proximo treino qual treino dificuldade pesado leve parcial remarcar reagendar perdi faltei feedback retomada plano',
    [
      'Abra o próximo treino para ver as etapas e iniciar o GPS guiado.',
      'Depois de salvar, confira Planejado × Realizado e registre como foi o esforço.',
      'Se houver uma proposta de ajuste, confira Antes e Depois e confirme se quiser aplicá-la.',
    ],
  ),
  TopicoStri(
    'Comunidade',
    'Feed e publicações',
    Icons.dynamic_feed_outlined,
    DestinoStri.feed,
    'feed publicar postar post fotos video comentar curtidas compartilhar corrida seguindo explorar',
    [
      'Em Início, use Explorar ou Seguindo para escolher o que quer ver no Feed.',
      'Toque na caixa de publicação para escrever ou anexar mídia. Para publicar uma corrida existente, abra a atividade e use a opção de publicação.',
    ],
  ),
  TopicoStri(
    'Comunidade',
    'Denunciar ou bloquear',
    Icons.flag_outlined,
    DestinoStri.feed,
    'denunciar denuncia reportar bloquear ofensa ofendeu ofensas xingaram xingou assedio ameaca me xingaram maldosa moderacao abuso',
    [
      'Abra o menu de opções da publicação ou do comentário que quer denunciar.',
      'Escolha Denunciar e use a ação de bloqueio quando quiser ocultar o conteúdo daquele usuário.',
    ],
  ),
  TopicoStri(
    'Comunidade',
    'Encontrar e seguir corredores',
    Icons.person_search_outlined,
    DestinoStri.amigos,
    'buscar procurar achar procurar corredor seguir seguindo seguidores amigos contato rede corredores encontrar usuario',
    [
      'Abra Encontrar corredores e digite o nome da pessoa.',
      'Use Descobrir, Seguidores ou Seguindo e toque no nome para abrir o perfil.',
    ],
  ),
  TopicoStri(
    'Duelos e clãs',
    'Arena e convites de duelo',
    Icons.bolt_outlined,
    DestinoStri.duelos,
    'duelo duelos arena convite codigo entrar aceitar recusar cancelado enfrentar desafio amigos desafiar',
    [
      'Abra Duelos para ver vagas abertas e seus confrontos.',
      'Use o convite recebido ou a opção de entrada por código quando aplicável. Ao aceitar, a tela do confronto mostra o prazo e o placar.',
    ],
  ),
  TopicoStri(
    'Duelos e clãs',
    'Lançar um desafio',
    Icons.flash_on_outlined,
    DestinoStri.criarDuelo,
    'criar duelo novo duelo montar duelo publicar arena lancar desafio convidar duelo duração modalidades',
    [
      'Escolha o tipo e a duração do confronto.',
      'Revise e publique na Arena ou use o convite direto disponível.',
    ],
  ),
  TopicoStri(
    'Duelos e clãs',
    'Histórico e resultados dos duelos',
    Icons.history,
    DestinoStri.historicoDuelos,
    'historico de duelos resultados vitoria derrota empate resultado do duelo confrontos finalizados',
    [
      'Em Duelos, abra Histórico de Duelos para encontrar confrontos concluídos.',
      'Escolha um período e toque no duelo para conferir o resultado.',
    ],
  ),
  TopicoStri(
    'Duelos e clãs',
    'Entrar em um clã e usar o chat',
    Icons.shield_outlined,
    DestinoStri.clas,
    'cla clas grupo equipe guilda participar membros sair do cla solicitacao entrar convidar convite chat mensagem placar',
    [
      'No Perfil, abra Clãs para explorar equipes ou consultar o placar coletivo.',
      'Na tela do clã, confira Placar e Membros. O chat e os avisos ficam nos ícones do cabeçalho, conforme sua participação.',
    ],
  ),
  TopicoStri(
    'Duelos e clãs',
    'Criar um clã',
    Icons.group_add_outlined,
    DestinoStri.criarCla,
    'novo cla montar equipe criar grupo criar equipe',
    ['Preencha o formulário do clã e revise os dados antes de criar.'],
  ),
  TopicoStri(
    'Duelos e clãs',
    'Ranking e Liga PRO',
    Icons.leaderboard_outlined,
    DestinoStri.ranking,
    'ranking classificacao melhores liga pro filtro ranking classificacao pro',
    [
      'Abra Ranking e use os filtros para ver o período e a categoria que deseja.',
      'A Liga PRO depende de um plano compatível ativo.',
    ],
  ),
  TopicoStri(
    'Perfil e conquistas',
    'Meu perfil',
    Icons.person_outline,
    DestinoStri.perfil,
    'perfil meu perfil conta foto pessoal galeria perfil progresso atividades trofeus compartilhar perfil',
    [
      'Abra Perfil para ver progresso, atividades e troféus.',
      'No Perfil também ficam as planilhas, as molduras e os clãs.',
    ],
  ),
  TopicoStri(
    'Perfil e conquistas',
    'Editar perfil',
    Icons.edit_outlined,
    DestinoStri.editarPerfil,
    'editar mudar alterar avatar foto nome miniatura recortar equipar moldura perfil',
    [
      'Abra Editar perfil para mudar seu nome, foto ou moldura disponível.',
      'Confira a prévia e salve quando estiver satisfeito.',
    ],
  ),
  TopicoStri(
    'Perfil e conquistas',
    'Patentes e prestígio',
    Icons.military_tech_outlined,
    DestinoStri.patentes,
    'patente patentes nivel subir de nivel prestigio evolucao estrela aspirante elite lenda progresso distancia',
    [
      'A galeria mostra sua patente atual, as metas de quilometragem e os níveis de prestígio.',
      'Ao chegar a 1.000 km na jornada, confira no Perfil se a opção de prestígio está disponível.',
    ],
  ),
  TopicoStri(
    'Perfil e conquistas',
    'Estante de troféus',
    Icons.emoji_events_outlined,
    DestinoStri.trofeus,
    'trofeu trofeus estante colecao medalhas conquista conquistas raridade desbloquear desafio',
    [
      'Abra a Estante de troféus pela Início ou pelo Perfil.',
      'Toque em um troféu para ver o requisito de desbloqueio ou os detalhes da conquista.',
    ],
  ),
  TopicoStri(
    'Perfil e conquistas',
    'Molduras de conquista',
    Icons.crop_square_outlined,
    DestinoStri.molduras,
    'moldura molduras borda foto avatar bloqueada equipar cor molduras gratis moldura km',
    [
      'Confira as molduras de conquista na Loja Strider. A distância exigida aparece nas molduras bloqueadas.',
      'As molduras exclusivas ficam no pacote separado da loja.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Loja Strider e molduras exclusivas',
    Icons.shopping_bag_outlined,
    DestinoStri.loja,
    'loja comprar molduras exclusivas pacote pagamento compra avulso preco',
    [
      'Abra a Loja Strider para ver os planos, o pacote de molduras e as planilhas.',
      'O preço e a disponibilidade da compra aparecem na sua loja de aplicativos.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Planos PRO e restaurar compras',
    Icons.workspace_premium_outlined,
    DestinoStri.planos,
    'planos pro assinatura assinar cancelar assinatura plano pro 1 pro 2 pagar restaurar compras recibo pagamento',
    [
      'A tela de Planos compara os benefícios disponíveis e mostra o preço da loja.',
      'Em Gerenciar assinatura e termos, você pode restaurar compras ou abrir o gerenciamento da loja de aplicativos.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Notificações e atividades',
    Icons.notifications_outlined,
    DestinoStri.notificacoes,
    'notificacao notificacoes alerta alertas lembrete push ativar sino convites seguidores avisos',
    [
      'Use o sino na Início para abrir as notificações e filtrar os avisos.',
      'Para receber no celular, ative Receber notificações no celular e confira a permissão do aparelho.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Configurações e conta',
    Icons.settings_outlined,
    DestinoStri.configuracoes,
    'configuracao configuracoes excluir conta apagar conta deletar conta encerrar sair termos suporte preferencias',
    [
      'No Perfil, abra a engrenagem de Configurações para gerenciar a conta, acessar informações legais ou sair.',
      'Para excluir a conta, use a opção correspondente e confira a confirmação antes de prosseguir.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Meus dados físicos',
    Icons.monitor_weight_outlined,
    DestinoStri.dadosFisicos,
    'peso altura dados fisicos idade genero calorias metabolismo',
    [
      'Em Meus dados físicos, você pode conferir e atualizar as informações usadas pelo aplicativo.',
      'Os dados desta tela são privados.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Política de privacidade',
    Icons.privacy_tip_outlined,
    DestinoStri.privacidade,
    'privacidade dados pessoais gps compartilhamento dados politica privacidade',
    [
      'A política explica como o Strider usa e armazena dados da conta, atividades e localização.',
    ],
  ),
  TopicoStri(
    'Loja e conta',
    'Entrar com e-mail',
    Icons.login,
    DestinoStri.login,
    'login entrar email gmail codigo otp autenticacao cadastro cadastrar registrar conta entrar conta',
    [
      'Informe o e-mail e solicite o código de acesso.',
      'Confira sua caixa de entrada e digite o código mais recente na tela de entrada.',
    ],
  ),
];
