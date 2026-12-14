import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../convites_strider.dart';
import 'strider_ui.dart';

class ArenaConvitesCard extends StatefulWidget {
  const ArenaConvitesCard({
    super.key,
    required this.onEntrar,
    required this.onCompartilhar,
  });

  final ValueChanged<Uri> onEntrar;
  final Future<void> Function(BuildContext) onCompartilhar;

  @override
  State<ArenaConvitesCard> createState() => _ArenaConvitesCardState();
}

class _ArenaConvitesCardState extends State<ArenaConvitesCard> {
  final _controller = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _sharing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _entrar() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    widget.onEntrar(ConvitesStrider.interpretarCodigo(_controller.text)!);
  }

  Future<void> _compartilhar(BuildContext origin) async {
    setState(() => _sharing = true);
    try {
      await widget.onCompartilhar(origin);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível abrir o compartilhamento. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => PremiumCard(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              FaIcon(FontAwesomeIcons.qrcode, size: 20, color: StriderUI.primary),
              SizedBox(width: 10),
              Expanded(
                child: TextoStrider(
                  'ENTRAR COM CONVITE',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _controller,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.go,
                  onFieldSubmitted: (_) => _entrar(),
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hint: TextoStrider('Digite o código do convite'),
                    hintMaxLines: 2,
                    errorMaxLines: 3,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                  ),
                  validator: (value) =>
                      ConvitesStrider.interpretarCodigo(value ?? '') == null
                      ? 'Informe um código completo ou link válido do Strider.'
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _entrar,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                child: const TextoStrider('ENTRAR'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (origin) => TextButton.icon(
              onPressed: _sharing ? null : () => _compartilhar(origin),
              icon: const Icon(Icons.share_outlined, size: 18),
              label: const TextoStrider(
                'Convidar via WhatsApp',
                style: TextStyle(fontSize: 12),
              ),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                backgroundColor: StriderUI.primary.withValues(alpha: .08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
