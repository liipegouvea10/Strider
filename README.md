# Strider

Aplicativo Flutter de corrida com Supabase, Mapbox, recursos sociais e compras nativas via RevenueCat.

## Verificação local

```sh
flutter pub get
flutter analyze
flutter test
```

## Configuração de execução

- Supabase: configuração pública em `lib/main.dart`; segredos de backend pertencem aos Secrets do Supabase, nunca ao aplicativo.
- Mapbox: copie `config/mapbox.example.json` para `config/mapbox.local.json` e preencha o token público. O arquivo local é ignorado pelo Git.
- RevenueCat Android: configuração pública em `config/revenuecat.android.json`. Para iOS, forneça `RC_IOS_PUBLIC_KEY` como Dart define no ambiente de compilação.

Exemplo Android, após configurar o token Mapbox local:

```sh
flutter run --dart-define-from-file=config/revenuecat.android.json --dart-define-from-file=config/mapbox.local.json
```

Chaves de upload Android, credenciais de lojas, arquivos JSON de contas de serviço, certificados e segredos privados não devem ser versionados.

## Banco e funções

As alterações de banco estão em `supabase/migrations`, incluindo a separação Honra/Cristais e os detalhes privados das atividades. Parte das migrações já foi aplicada ao projeto existente pelo painel; confira o histórico antes de reaplicá-las. Testes SQL usam transações e rollback conforme cada arquivo. As funções estão em `supabase/functions`.

## Codemagic

1. Conecte a conta GitHub ao Codemagic e autorize o acesso a este repositório. Em repositórios privados, a integração precisa de permissão explícita no GitHub.
2. Adicione o aplicativo Flutter e selecione a branch desejada.
3. Configure tokens públicos de execução como Dart defines e credenciais de assinatura no armazenamento seguro do Codemagic.
4. Execute as verificações acima antes de compilar. Para publicação, configure separadamente assinatura Android/iOS e credenciais das lojas.

Nenhuma credencial privada nem arquivo APK/AAB/IPA faz parte do repositório. Ter o código no GitHub não substitui as configurações de acesso e assinatura do Codemagic.
