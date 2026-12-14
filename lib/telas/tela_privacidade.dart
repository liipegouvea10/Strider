import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';

class TelaPrivacidade extends StatelessWidget {
  const TelaPrivacidade({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Política de Privacidade')),
    body: const SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: SelectionArea(
          child: Text(
            'PRIVACIDADE NO STRIDER\n\n'
            'Dados da conta\n'
            'O Strider usa seu e-mail para autenticação e armazena nome, avatar ou foto, '
            'molduras, patentes e prestígio para oferecer suas funcionalidades.\n\n'
            'Corridas e localização\n'
            'Com sua permissão, o gravador GPS usa a localização para registrar a rota, '
            'distância, duração e ritmo dos treinos. O histórico é salvo no aparelho e, '
            'quando há uma conta conectada, sincronizado com o Supabase. '
            'Você pode gerenciar as permissões nos ajustes do aparelho.\n\n'
            'Clima e medalhas\n'
            'Durante um treino iniciado por você, a localização pode continuar sendo usada em segundo plano. '
            'Ao iniciar e concluir, uma posição aproximada em grade de cerca de 2 km pode ser enviada '
            'pelo Supabase à OpenWeather para consultar chuva e trovoada. A rota completa não é enviada '
            'a esse provedor. O servidor associa a observação ao treino para validar medalhas. '
            'Sem conexão ou sem clima confirmado, a corrida é salva normalmente e nenhuma condição '
            'climática é inventada. As conquistas por horário usam o fuso registrado ao concluir o treino.\n\n'
            'Dados de relógios compatíveis\n'
            'Quando você sincroniza uma atividade de um relógio pareado, o Strider pode receber rota, '
            'distância, duração, parciais, energia e dados cardíacos fornecidos pelo dispositivo.\n\n'
            'Dados físicos e calorias\n'
            'Peso, altura, idade e gênero são privados e usados para preparar estimativas de gasto energético. '
            'Você pode atualizá-los em Perfil > Meus dados físicos. Eles não aparecem no feed ou nos rankings '
            'e são removidos ao excluir a conta. As kcal são aproximações, não medições clínicas.\n\n'
            'Fotos e comunidade\n'
            'O acesso à câmera ou galeria ocorre quando você escolhe enviar uma imagem. '
            'Nome, avatar, fotos de equipe, participações e estatísticas podem aparecer '
            'nos clãs, rankings e duelos para outros usuários conectados. '
            'Stories ficam visíveis por 24 horas; a limpeza da mídia é processada '
            'periodicamente pelo servidor.\n\n'
            'Feed e seguidores\n'
            'A publicação de uma corrida é opcional e usa as métricas do treino salvo. '
            'Você escolhe publicar para conexões mútuas ou para a comunidade conectada, '
            'com legenda, foto e cidade opcional. Curtidas e comentários ficam visíveis '
            'a quem pode acessar a publicação. Seguir é imediato. A descoberta pela agenda é opcional e compara hashes de e-mails com contas que autorizaram ser encontradas. Os nomes da agenda ficam no aparelho. '
            'O Explorar mostra publicações públicas recentes da comunidade, incluindo textos, fotos e vídeos opcionais de até 15 segundos. '
            'A aba Seguindo inclui as suas publicações e as de corredores que você segue, respeitando a visibilidade de cada postagem. '
            'Denúncias são registradas para análise. Você pode bloquear corredores e gerenciar os bloqueios nas configurações. '
            'O traçado é opcional: a miniatura remove as extremidades '
            'e não contém coordenadas, mas o desenho ainda pode tornar a rota reconhecível. '
            'Links temporários de fotos já gerados podem continuar válidos por até 60 segundos '
            'após uma mudança de amizade.\n\n'
            'Armazenamento e compartilhamento\n'
            'O Supabase fornece autenticação, banco de dados e armazenamento de mídia. '
            'O Mapbox fornece a visualização do mapa e recebe solicitações dos recursos da região exibida. '
            'A gravação e o cálculo da corrida continuam sendo feitos pelo Strider com a localização autorizada. '
            'As opções de atribuição e privacidade do provedor estão disponíveis no próprio mapa. '
            'Ao compartilhar um convite, você escolhe o aplicativo e o destinatário; '
            'esse aplicativo passa a tratar o conteúdo compartilhado segundo sua própria política.\n\n'
            'Notificações e contatos\n'
            'A central registra seguidores, atividades públicas e convites para sua conta. '
            'Quando você autoriza notificações no celular e o serviço está configurado, '
            'Firebase Cloud Messaging e Apple APNs recebem o identificador técnico do aparelho '
            'e o conteúdo do aviso para entregar convites de duelo. Você pode revogar a permissão '
            'nos ajustes do aparelho. Ao sair da conta, o Strider tenta remover esse registro. '
            'A opção de avisar quando contatos entrarem é separada e voluntária: somente hashes '
            'de e-mails são enviados ao Supabase, com validade de 90 dias e limpeza periódica; '
            'os nomes da sua agenda ficam no aparelho. Apenas corredores que permitem ser encontrados '
            'podem gerar esses avisos. Desativar a opção remove os hashes da conta.\n\n'
            'Compras digitais\n'
            'As compras digitais são processadas pela App Store ou pelo Google Play. '
            'O RevenueCat recebe o identificador da sua conta Strider e os dados de assinatura '
            'e transações do pacote de molduras das lojas para verificar compras, restaurações e vigência dos benefícios. '
            'O Strider não coleta os dados do seu cartão. O cancelamento da renovação '
            'é feito nas configurações da loja em que você assinou.\n\n'
            'Exclusão da conta\n'
            'Em Perfil > Configurações da Conta, você pode solicitar a exclusão permanente. '
            'A exclusão não cancela assinaturas da App Store ou do Google Play; '
            'gerencie a renovação diretamente na loja. '
            'É necessária conexão à internet. O processo remove a autenticação, perfil, '
            'histórico de corridas, rotas, progresso e suas mídias do serviço e '
            'limpa os dados dessa conta neste aparelho. Outros aparelhos podem conservar '
            'cópias locais até que seus dados sejam removidos neles. '
            'Confrontos dos outros participantes podem permanecer sem a identificação '
            'da conta excluída. Equipes com outros membros recebem um novo responsável; '
            'equipes vazias são removidas. Duelos em andamento afetados pela exclusão são cancelados.\n\n'
            'Recibos técnicos de compras\n'
            'Após a exclusão, identificadores técnicos de transações podem permanecer sem vínculo '
            'com o perfil excluído para impedir créditos duplicados e tratar reembolsos. '
            'Esses registros não mantêm nome, e-mail, fotos ou rotas.\n\n'
            'Dados de visitante e cópias\n'
            'O modo visitante mantém dados somente no aparelho. A exclusão de uma conta '
            'não apaga dados de visitantes ou de outras contas. Imagens já compartilhadas '
            'ou salvas por terceiros ficam fora do controle do Strider.\n\n'
            'Contato sobre privacidade\n'
            'Para dúvidas ou solicitações sobre seus dados pessoais, entre em contato '
            'pelo e-mail liipegouvea10@gmail.com.',
            style: TextStyle(
              fontSize: 14,
              height: 1.65,
              color: Color(0xFFD0D0D0),
            ),
          ),
        ),
      ),
    ),
  );
}
