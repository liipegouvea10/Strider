# Primeira build iOS do Strider

O código atualizado gera duas opções manuais no Codemagic.

- `ios-verificar` compila para iOS sem assinatura. O ZIP resultante valida a compilação, mas não pode ser instalado pelo TestFlight.
- `ios-testflight` gera um IPA assinado e o envia ao App Store Connect para teste interno. Não solicita revisão beta externa nem publicação na App Store.

## Identidade

O identificador proposto é `com.felipegouvea.strider`. A Live Activity usa `com.felipegouvea.strider.StriderLiveActivity`.
Se já existir um cadastro do Strider na Apple, use o Bundle ID desse cadastro nas três ocorrências do YAML, antes da compilação. O script ajusta o projeto Xcode e as extensões durante a build.

## Conta Apple e assinatura

1. Cadastrar o aplicativo no App Store Connect com o mesmo Bundle ID, caso ainda não exista.
2. Conectar a chave da conta Apple ao Codemagic em Team integrations / Developer Portal, usando o nome `strider-apple`. Os e-mails das duas contas podem ser diferentes.
3. Adicionar/fazer o fetch do certificado Apple Distribution e dos perfis App Store do app e da extensão em Code signing identities. O perfil do aplicativo precisa da capacidade Push Notifications.
4. Criar o grupo de variáveis `strider_ios`. Adicionar `MAPBOX_ACCESS_TOKEN` como variável protegida. Adicionar a chave pública `RC_IOS_PUBLIC_KEY` quando a integração de compras Apple estiver configurada.
5. Para notificações no iOS, adicionar `FIREBASE_PROJECT_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_IOS_APP_ID` e `FIREBASE_IOS_API_KEY` do aplicativo iOS do Firebase. Configurar também a chave APNs no Firebase. As configurações Android não substituem as de iOS.
6. Selecionar a branch com as atualizações e iniciar o workflow `ios-testflight`.
7. Depois do processamento da Apple, selecionar a build no grupo de testes internos do TestFlight e adicionar o usuário da conta Apple.

A chave privada `.p8`, certificados e perfis ficam nas integrações protegidas do Codemagic, fora do Git. O JSON de configurações é criado apenas na máquina de compilação dentro de `build/ci`, sem imprimir seus valores no log.

## Validações e limitações

A preparação pode ser validada no Windows com `python scripts/ci/test_preparar_ios.py`. A compilação nativa iOS só é validada quando o workflow macOS termina. Não há IPA instalável antes de configurar e executar a assinatura.

As compras iOS e notificações iOS dependem de seus cadastros próprios. O código continua abrindo o app se essas integrações ainda não estiverem configuradas, mas esses recursos não estão validados por uma compilação sem assinatura.

Documentação do serviço

- https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/
- https://docs.codemagic.io/yaml-code-signing/signing-ios/
- https://docs.codemagic.io/yaml-publishing/app-store-connect/
