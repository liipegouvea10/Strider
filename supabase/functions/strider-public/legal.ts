const contato = "liipegouvea10@gmail.com";

const exclusao = `Strider — Solicitar exclusão da conta e dos dados

É possível solicitar a exclusão mesmo sem o aplicativo instalado.

1. Envie um e-mail para ${contato} com o assunto “Excluir minha conta Strider”.
2. Informe o e-mail da conta Strider. De preferência, envie a solicitação a partir desse endereço. Se for necessário, o suporte confirmará que a conta é sua.
3. Você receberá uma resposta por e-mail sobre a solicitação. Nunca envie senhas ou códigos de acesso.

Pelo aplicativo: Perfil > Configurações da Conta > Excluir Minha Conta Permanentemente.

A exclusão remove a conta, o perfil, históricos, rotas, progresso e mídias associadas no serviço. Resultados compartilhados podem permanecer anonimizados. Identificadores técnicos de transações podem permanecer sem vínculo com o perfil para evitar créditos duplicados e tratar reembolsos. Cópias locais em outros aparelhos podem precisar ser apagadas nesses aparelhos.

Se você tem uma assinatura, gerencie a renovação na App Store ou no Google Play. A exclusão da conta Strider não cancela a assinatura da loja.
`;

const privacidade = `Política de Privacidade — Strider

Contato e responsável pelo aplicativo: Felipe Gouvêa (${contato}).

Conta e atividade
O e-mail autentica a conta pelo Supabase. Nome, avatar, atividades, mídia e progresso permitem usar o perfil e os recursos comunitários. Durante um treino iniciado pelo usuário, o GPS pode continuar registrando localização em segundo plano. O histórico pode ser guardado no aparelho e sincronizado com o Supabase. O Mapbox fornece o mapa e recebe solicitações da área visualizada. Quando o serviço de clima está habilitado, uma posição aproximada pode ser usada para consultar condições meteorológicas na OpenWeather. Peso, altura, idade e gênero são mantidos privados para estimar calorias. Quando houver importação de treino de relógio compatível, a atividade pode incluir rota, duração, distância, parciais, energia e dados cardíacos fornecidos pelo dispositivo.

Comunidade e notificações
Publicações e interações são exibidas conforme sua visibilidade. O conteúdo do chat do clã é destinado a seus integrantes. Denúncias são tratadas pelo responsável pelo app. A descoberta opcional por contatos usa hashes de e-mail, com validade de 90 dias. Os nomes dos contatos ficam no aparelho. Quando habilitados, Firebase Cloud Messaging e APNs processam identificadores do dispositivo e avisos para entregar notificações. Nos ajustes do aparelho é possível revogar permissões.

Compras
Google Play e App Store processam compras. RevenueCat recebe o identificador da conta Strider e dados da transação para validar compras e restaurações. O Strider não recebe o número do cartão.

Controle e exclusão
Treinos e publicações podem ficar no dispositivo até a sincronização. A conta e seus dados podem ser excluídos nas configurações do app ou por solicitação neste endereço:
https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/excluir-conta

A exclusão não cancela assinaturas da loja. Recibos técnicos podem ser mantidos sem vínculo com o perfil para prevenir créditos duplicados e tratar reembolsos. Resultados compartilhados podem permanecer anonimizados. Para pedir acesso, correção ou exclusão, fale com ${contato}.
`;

const termos = `Termos de Uso da Comunidade — Strider

Use o Strider para registrar atividades reais e interagir com respeito. É proibido publicar ou enviar assédio, ameaças, discurso de ódio, exploração ou sexualização de menores, conteúdo sexual explícito, violência gráfica, spam, fraude e dados pessoais de terceiros sem autorização. Publique apenas conteúdo que você tem direito de compartilhar.

Denuncie violações pelos recursos do aplicativo ou escreva para ${contato}. Você pode bloquear outros usuários. O Strider analisa denúncias e pode remover conteúdo, suspender ou excluir contas que violem estas regras.

Duelos, patentes e estatísticas dependem das regras do aplicativo. Distância, ritmo e calorias são estimativas de treino. Assinaturas e reembolsos são gerenciados pela loja onde você comprou. Para dúvidas ou para contestar uma decisão de moderação, escreva para ${contato}.
`;

export const paginasLegais: Readonly<Record<string, string>> = {
  "excluir-conta": exclusao,
  "privacidade": privacidade,
  "termos": termos,
};
