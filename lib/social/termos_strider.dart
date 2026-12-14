import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const baseLegalStrider =
    'https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public';

String chaveTermosComunidade(String conta) =>
    'strider_termos_comunidade_v1_$conta';

Future<void> abrirPaginaLegal(BuildContext context, String rota) async {
  try {
    if (await launchUrl(
      Uri.parse('$baseLegalStrider/$rota'),
      mode: LaunchMode.externalApplication,
    )) {
      return;
    }
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: TextoStrider('Não foi possível abrir a página.')),
    );
  }
}

Future<bool> aceitarTermosComunidade(
  BuildContext context,
  String? conta,
) async {
  if (conta == null) return false;
  final prefs = await SharedPreferences.getInstance();
  final chave = chaveTermosComunidade(conta);
  if (prefs.getBool(chave) == true) return true;
  if (!context.mounted) return false;
  final aceitou = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: const TextoStrider('Termos da comunidade'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Para publicar ou enviar mensagens, aceite as regras da comunidade. '
            'Assédio, discriminação, ameaças, fraude, spam e conteúdo ilegal ou '
            'inadequado são proibidos. Você pode denunciar conteúdo e bloquear corredores.',
          ),
          TextButton(
            onPressed: () => abrirPaginaLegal(dialog, 'termos'),
            child: const TextoStrider('Ler os Termos de Uso'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const TextoStrider('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const TextoStrider('Aceitar e continuar'),
        ),
      ],
    ),
  );
  return aceitou == true && await prefs.setBool(chave, true);
}
