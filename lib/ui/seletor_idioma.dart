import 'package:flutter/material.dart';

import '../l10n/texto_strider.dart';
import 'idioma_strider.dart';
import 'strider_ui.dart';

class AcessoIdioma extends StatelessWidget {
  const AcessoIdioma({super.key, this.semCartao = false});
  final bool semCartao;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<IdiomaStrider>(
    valueListenable: IdiomaStrider.atual,
    builder: (context, idioma, _) {
      final item = ListTile(
        leading: semCartao
            ? const Icon(
                Icons.language_rounded,
                size: 23,
                color: StriderUI.activeText,
              )
            : const BadgeRelevo(
                child: Icon(
                  Icons.language_rounded,
                  color: StriderUI.activeText,
                ),
              ),
        title: const TextoStrider('Idioma'),
        subtitle: idioma == IdiomaStrider.sistema
            ? const TextoStrider('Idioma do celular')
            : Text(idioma.nome),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(
          context,
        ).push<void>(MaterialPageRoute(builder: (_) => const _TelaIdioma())),
      );
      return semCartao
          ? item
          : PremiumCard(padding: EdgeInsets.zero, child: item);
    },
  );
}

class _TelaIdioma extends StatefulWidget {
  const _TelaIdioma();

  @override
  State<_TelaIdioma> createState() => _TelaIdiomaState();
}

class _TelaIdiomaState extends State<_TelaIdioma> {
  bool _salvando = false;

  Future<void> _escolher(IdiomaStrider idioma) async {
    if (_salvando || idioma == IdiomaStrider.atual.value) return;
    setState(() => _salvando = true);
    var salvo = false;
    try {
      salvo = await IdiomaStrider.selecionar(idioma);
    } on Exception {
      salvo = false;
    }
    if (!mounted) return;
    setState(() => _salvando = false);
    if (!salvo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider(
            'Não foi possível salvar o idioma. Tente novamente.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Idioma')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const TextoStrider('Escolha o idioma do Strider.'),
        const SizedBox(height: 14),
        ValueListenableBuilder<IdiomaStrider>(
          valueListenable: IdiomaStrider.atual,
          builder: (context, ativo, _) => Column(
            children: [
              for (final idioma in IdiomaStrider.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PremiumCard(
                    accent: ativo == idioma
                        ? StriderUI.activeText
                        : StriderUI.primary,
                    padding: EdgeInsets.zero,
                    child: Semantics(
                      selected: ativo == idioma,
                      child: ListTile(
                        leading: SizedBox(
                          width: 36,
                          child: Center(
                            widthFactor: 1,
                            child: ExcludeSemantics(
                              child: Text(
                                idioma.icone,
                                style: const TextStyle(fontSize: 23),
                              ),
                            ),
                          ),
                        ),
                        title: idioma == IdiomaStrider.sistema
                            ? const TextoStrider('Idioma do celular')
                            : Text(idioma.nome),
                        trailing: ativo == idioma
                            ? const Icon(
                                Icons.check_circle_outline,
                                color: StriderUI.activeText,
                              )
                            : const Icon(Icons.circle_outlined),
                        onTap: _salvando ? null : () => _escolher(idioma),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
