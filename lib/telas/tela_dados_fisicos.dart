import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../modelos/dados_fisicos.dart';
import '../servico_perfil_fisico.dart';
import '../ui/strider_ui.dart';

class TelaDadosFisicos extends StatefulWidget {
  const TelaDadosFisicos({
    super.key,
    this.inicial,
    this.service,
    this.onConcluido,
  });
  final DadosFisicos? inicial;
  final ServicoPerfilFisico? service;
  final VoidCallback? onConcluido;
  @override
  State<TelaDadosFisicos> createState() => _TelaDadosFisicosState();
}

class _TelaDadosFisicosState extends State<TelaDadosFisicos> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _peso, _altura, _idade;
  String? _genero;
  bool _busy = false;
  String? _erro;
  @override
  void initState() {
    super.initState();
    final p = widget.inicial;
    _peso = TextEditingController(text: p?.pesoKg.toString() ?? '');
    _altura = TextEditingController(text: p?.alturaCm.toString() ?? '');
    _idade = TextEditingController(text: p?.idade.toString() ?? '');
    _genero = p?.genero;
  }

  @override
  void dispose() {
    _peso.dispose();
    _altura.dispose();
    _idade.dispose();
    super.dispose();
  }

  double? _numero(String? s) =>
      double.tryParse((s ?? '').trim().replaceAll(',', '.'));
  Widget _campo(
    String label,
    TextEditingController c,
    double min,
    double max, {
    bool integer = false,
  }) => TextFormField(
    controller: c,
    enabled: !_busy,
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      final n = _numero(value);
      if (n == null ||
          !n.isFinite ||
          n < min ||
          n > max ||
          (integer && n != n.roundToDouble())) {
        return 'Informe um valor entre ${min.toInt()} e ${max.toInt()}.';
      }
      return null;
    },
  );
  Future<void> _salvar() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await (widget.service ?? ServicoPerfilFisico()).salvar(
        DadosFisicos(
          pesoKg: _numero(_peso.text)!,
          alturaCm: _numero(_altura.text)!,
          idade: _numero(_idade.text)!.toInt(),
          genero: _genero!,
        ),
      );
      if (!mounted) return;
      if (widget.onConcluido != null) {
        widget.onConcluido!();
      } else {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _erro =
              'Não foi possível confirmar seus dados. Verifique a conexão e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && widget.onConcluido == null,
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.onConcluido == null,
        title: const TextoStrider('Seu perfil de corrida'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.directions_run_rounded,
                  color: StriderUI.activeText,
                  size: 46,
                ),
                const SizedBox(height: 20),
                const TextoStrider(
                  'CADA CORREDOR\nTEM SEU RITMO.',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 14),
                const TextoStrider(
                  'Vamos preparar suas estimativas de energia. Seus dados são privados e você pode atualizá-los no Perfil.',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 26),
                _campo('Peso (kg)', _peso, 20, 400),
                const SizedBox(height: 16),
                _campo('Altura (cm)', _altura, 80, 250),
                const SizedBox(height: 16),
                _campo('Idade', _idade, 13, 120, integer: true),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _genero,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Gênero'),
                  items: DadosFisicos.generos.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: _busy ? null : (v) => setState(() => _genero = v),
                  validator: (v) => v == null ? 'Escolha uma opção.' : null,
                ),
                const SizedBox(height: 18),
                const TextoStrider(
                  'Kcal são estimativas, não medições. Gênero e altura não alteram a fórmula MET padrão. Para menores de 19 anos, a estimativa de kcal não está disponível.',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
                if (_erro != null) ...[
                  const SizedBox(height: 16),
                  Text(_erro!, style: const TextStyle(color: Colors.redAccent)),
                ],
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _salvar,
                    child: Text(_busy ? 'SALVANDO…' : 'SALVAR E CONTINUAR'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
