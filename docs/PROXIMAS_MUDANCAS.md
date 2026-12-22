# Próximas mudanças do Strider

## RP (recorde pessoal)

**Primeira versão no código.** Acompanhar 400 m, 1 km, 5 km e 10 km. Incluir 21,1 km e 42,195 km em uma etapa posterior.

- Em cada atividade a pé elegível, procurar o trecho contínuo mais rápido de cada distância completa. Usar o tempo decorrido entre as passagens pelo início e fim do trecho, incluindo paradas nesse intervalo. A primeira marca aparece no perfil como referência; superá-la por tempo dispara a celebração. Uma atividade pode bater vários RPs.
- Em **Perfil → Recordes pessoais**, mostrar a melhor marca por distância, tempo, ritmo, data e acesso à atividade. No Feed, mostrar um selo original em dourado fosco com **RP** e uma animação breve ao celebrar o recorde. Quando houver vários RPs, o card pode mostrar **2 RPs**, por exemplo.
- Em **Detalhes da atividade**, listar os RPs da corrida, a marca anterior e a melhora. Destacar no mapa o início e o fim do trecho quando ele estiver disponível para a pessoa que está visualizando, respeitando as regras de compartilhamento da rota.
- O celular guarda os horários dos pontos aceitos nas novas gravações. Rotas antigas sem horários não recebem uma marca estimada. A importação de RP do relógio fica pendente.
- Referências [Melhores Esforços no Strava](https://support.strava.com/en-us/articles/15401661-how-do-best-efforts-work-for-running-on-strava), [Primeira marca e resultados da atividade](https://support.strava.com/en-us/articles/15402021-your-activity-s-top-results) e [Qualidade de GPS](https://support.strava.com/en-us/articles/15402001-troubleshooting-best-efforts).

## Corrida livre e ranking

- Ao tocar no botão de iniciar, abrir o seletor com **Corrida livre** já selecionada. A pessoa confirma para começar ou troca para outra modalidade antes de iniciar.
- **Corrida livre** registra corrida, caminhada ou trechos alternados na mesma atividade. **Ciclismo** continua disponível no seletor. Caminhadas anteriores mantêm a modalidade já gravada no histórico.
- O Ranking abre em **Global · Mensal · Maior Distância** e soma a distância elegível das atividades a pé, incluindo caminhadas já registradas. A aba **Clãs** mostra os totais coletivos desde a entrada dos integrantes no clã.
- Corridas livres elegíveis importadas de um relógio contam no Ranking mesmo com a publicação privada por padrão. O placar recebe somente os totais. Atividades ocultadas ficam fora.

## Mapa real ao salvar atividade

- Na tela **Salvar atividade**, mostrar automaticamente o **mapa real** quando houver um percurso disponível. Remover dessa tela o seletor entre **Mapa real** e **Só traçado**.
- Preservar as regras atuais de visibilidade da atividade e a proteção do início e do fim do percurso quando ele for compartilhado.

## Treino concluído

- Aplicar o verde Strider aos ícones das métricas na tela **Treino concluído**.

## Descoberta e entrada em clãs

- A aba **Clãs** inclui **Explorar clãs** perto das ações de criação e dos clãs do usuário.
- A busca por nome e os filtros **Todos**, **De quem sigo** e **Dos meus seguidores** consultam o diretório no servidor. A ordenação por proximidade usa cidade e bairro informados manualmente. Também é possível ordenar por tamanho ou nome.
- A ficha mostra descrição, região e integrantes. Quem gerencia o clã pode preencher a região e a descrição em **Identidade do clã**.
- A ficha usa o fluxo de entrada existente, com solicitação pendente e aprovação ou recusa pelo dono do clã.

## Troféus no Perfil

- **Perfil → Troféus** abre os mesmos cartões de **Início → Suas Conquistas**, com filtros, contador, troféus conquistados em destaque e os bloqueados escurecidos.
- O atalho **Estante de troféus** abre a tela de prateleiras a partir de **Troféus**. Os acessos existentes à Estante e a **Suas Conquistas** continuam disponíveis.

## Bordas e ícones

- Remover os contornos decorativos mais fortes dos cartões e controles, com prioridade para **Início**, **Ranking**, **Duelos** e **Notificações e Atividades**. Quando um contorno ajudar a identificar um controle ou estado, usar uma linha discreta.
- Manter os itens visualmente separados por espaçamento, contraste de fundo ou divisores sutis. Preservar a área de toque e a abertura das informações de cada item.
- Usar o verde Strider como cor principal da maioria dos ícones. Aplicá-lo também ao ícone da ação de adicionar ou concluir a corrida e aos ícones das métricas em **Treino concluído**. Manter as cores que identificam estados específicos, como ouro, prata e bronze no ranking.

## Trilha, rotas e conquistas locais

**Adiado.** Retomar Trilha, Explorar percursos, rotas personalizadas, importação de GPX e conquistas locais quando o Strider estiver mais robusto e tiver mais usuários.

- **Modalidade Trilha.** Incluir no seletor com um ícone verde de montanha e caminhante. Usar o gravador GPS existente e dar destaque ao mapa, à distância, ao tempo em movimento, ao desnível e ao perfil de elevação. As atividades de trilha ficam fora do ranking geral.
- **Explorar percursos.** Permitir buscar por bairro, ponto no mapa ou localização atual autorizada, com raio ajustável. Filtrar por modalidade, distância, dificuldade, terreno e desnível. Começar com percursos revisados em uma região piloto, como a Zona Sul do Rio, usando o entorno da Lagoa, Leblon e Gávea como exemplos de busca.
- **Ficha de trilha ou rota.** Apresentar nome, mapa, foto quando disponível, distância do percurso, distância até o início, duração estimada, ganho de elevação, tipo de terreno e percurso (circuito, ida e volta ou ponto a ponto). Na dificuldade, explicar o que pesa na avaliação, como subida, piso e exigência técnica. Mostrar acesso, restrições e data da última revisão quando houver fonte confiável. Usar fotos próprias, autorizadas ou licenciadas. Se não houver foto, usar uma prévia do mapa.
- **Minhas rotas.** Permitir selecionar Corrida, Caminhada, Ciclismo ou Trilha, marcar e mover pontos no mapa, estimar distância e duração por trecho, salvar e abrir no gravador. Usar o Mapbox Directions para testar o encaixe em caminhos mapeados, com perfil a pé ou de bicicleta. Indicar os trechos desenhados manualmente e os tempos estimados. Guardar as rotas como privadas por padrão.
- **Sugestões e popularidade.** Começar pelo catálogo revisado. Com volume suficiente, indicar percursos populares a partir de dados agregados de atividades elegíveis. Oferecer a opção de sugerir rotas com base em uma região habitual aproximada, com autorização da pessoa, sem inferir nem divulgar endereço residencial.
- **Conquistas locais.** Testar em circuitos ou trechos públicos validados. Proposta inicial de título mensal por dias distintos com percurso completo e GPS válido, com um crédito por pessoa, percurso e dia. A participação na disputa é opcional e a página do percurso mostra a classificação local sem expor horários ou rotas individuais. Para trilhas, priorizar conquistas de conclusão e exploração.
- **Ordem sugerida.** Modalidade Trilha e catálogo piloto primeiro. Depois, editor de rotas. Popularidade agregada e conquistas locais entram após validar cobertura dos percursos e quantidade de atividades.

Referências: [Rotas sugeridas do Strava](https://support.strava.com/en-us/articles/15401756-how-do-community-routes-on-strava-work), [Editor de rotas do Strava](https://support.strava.com/en-us/articles/15401971-how-do-i-create-and-manage-routes-on-the-strava-website), [Local Legends do Strava](https://www.strava.com/local-legends-mobile?hl=en-GB), [Busca de trilhas do AllTrails](https://support.alltrails.com/hc/en-gb/articles/360035317691-How-to-search-for-trails), [Mapbox Directions](https://docs.mapbox.com/api/navigation/directions/), [Políticas do Google Places para fotos e atribuição](https://developers.google.com/maps/documentation/places/web-service/policies).

### Como abastecer o catálogo de percursos

- Começar por uma região piloto. Guardar a linha GPS e o ponto de início de cada percurso, bairro e cidade, modalidades indicadas, fonte, permissão de uso e data de revisão. A busca por raio usa o ponto de início, inclusive para percursos que atravessam mais de um bairro.
- Abastecer o catálogo público com percursos registrados no Strider e cedidos com autorização, parceiros locais e dados abertos ou oficiais com licença verificada. Usar o Mapbox para montar trajetos planejados sobre caminhos mapeados e revisar em campo os que forem publicados no catálogo. Em regiões sem catálogo, oferecer criação de rota e importação de GPX.
- Permitir importação manual de GPX elegível em **Minhas rotas**, com visibilidade privada por padrão e sem importar horários ou dados de desempenho para o editor. O Strava oferece exportação GPX, mas sua política restringe coleta em massa e redistribuição. O catálogo público do Strider usa percursos próprios ou licenciados para esse fim.

Fontes: [Exportação de rotas do Strava](https://support.strava.com/en-us/articles/15401749-how-do-i-follow-a-route-on-strava), [Política da API do Strava](https://www.strava.com/legal/api_policy) e [Licença do OpenStreetMap](https://www.openstreetmap.org/copyright).

## Convite de duelo por link

- O botão **Gerar link de convite** usa folha com **Copiar link** e **Compartilhar**. O app mantém o duelo pendente durante a autenticação e oferece **Agora não** no convite aberto.
- A página está em `web/convite/index.html`. Hospedá-la em um endereço HTTPS do Strider e usar a URL completa em `STRIDER_DUEL_INVITE_PAGE`. No iOS, o CI inclui o domínio no entitlement quando a variável estiver preenchida. No Android, oferecer o mesmo endereço como variável de ambiente do Gradle e como `--dart-define=STRIDER_DUEL_INVITE_PAGE=...` no Flutter.
- No host, publicar os arquivos `/.well-known/apple-app-site-association` e `/.well-known/assetlinks.json` com a identidade de distribuição dos dois apps. O Android precisa do certificado de assinatura da Play Store. No iOS, conferir o entitlement também no perfil de distribuição. Usar no app o caminho final mantido pelo host, incluindo a barra final quando aplicável.
- A página já está publicada no GitHub Pages do Strider. Novos convites usam esse endereço por padrão e oferecem **Abrir no Strider**. O endereço antigo continua aceito para convites compartilhados antes da mudança. Para abertura direta no sistema, falta publicar os arquivos de associação na raiz de um domínio autorizado e configurar a assinatura.

## Status

Primeira rodada implementada no código. Corrida livre pré-selecionada, mapa real ao salvar e ajustes de bordas e ícones. **Perfil → Troféus** também foi atualizado. **Explorar clãs** e o total de atividades a pé no **Ranking** estão no código e a migração de produção 202612010066 já foi aplicada. A migração 202612010067 do RP foi aplicada e as funções de Feed e Detalhes foram verificadas em produção. O IPA 46 foi inspecionado e veio sem o aplicativo Watch. Falta incluir e conferir o relógio no próximo IPA assinado.
