import 'package:strider/l10n/texto_strider.dart';
import '../ui/botao_seguir.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:share_plus/share_plus.dart';
import '../servico_feed.dart';
import '../servico_social.dart';

class TelaContatos extends StatefulWidget {
  const TelaContatos({super.key, required this.service});
  final ServicoFeed service;
  @override
  State<TelaContatos> createState() => _TelaContatosState();
}

class _TelaContatosState extends State<TelaContatos> {
  bool busy = false, settings = false;
  bool? visivel;
  bool avisar = false;
  String? mensagem;
  List<Contact> contatos = [];
  Map<String, Map<String, dynamic>> matches = {};
  final ocupados = <String>{};
  @override
  void initState() {
    super.initState();
    preferencia();
  }

  Future<void> preferencia() async {
    try {
      final p = await widget.service.pagina('strider_social_profile', {
        'p_id': widget.service.owner,
      });
      if (mounted) setState(() => visivel = p['discoverable'] == true);
      final enabled = await widget.service.chamar(
        'strider_contact_alerts_enabled',
      );
      if (mounted) setState(() => avisar = enabled == true);
    } catch (e) {
      if (mounted) setState(() => mensagem = ServicoSocial.erro(e));
    }
  }

  Iterable<String> hashes(Contact c) => c.emails
      .map((e) => e.address.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .map((e) => sha256.convert(utf8.encode(e)).toString());
  Future<void> consultar() async {
    setState(() {
      busy = true;
      mensagem = null;
      settings = false;
    });
    try {
      final status = await FlutterContacts.permissions.request(
        PermissionType.read,
      );
      if (status != PermissionStatus.granted &&
          status != PermissionStatus.limited) {
        if (mounted) {
          setState(() {
            mensagem = 'Permita a leitura da agenda para encontrar corredores.';
            settings = status == PermissionStatus.permanentlyDenied;
            contatos = [];
            matches = {};
          });
        }
        return;
      }
      final agenda = await FlutterContacts.getAll(
        properties: {ContactProperty.email},
      );
      final chaves = agenda.expand(hashes).toSet().toList();
      final encontrados = <String, Map<String, dynamic>>{};
      if (avisar && chaves.isEmpty) {
        await widget.service.chamar('strider_watch_contacts', {
          'p_hashes': <String>[],
          'p_replace': true,
        });
      }
      for (int i = 0; i < chaves.length; i += 200) {
        if (avisar) {
          await widget.service.chamar('strider_watch_contacts', {
            'p_hashes': chaves.sublist(i, math.min(i + 200, chaves.length)),
            'p_replace': i == 0,
          });
        }
        final lista = await widget.service.chamar('strider_match_contacts', {
          'p_hashes': chaves.sublist(i, math.min(i + 200, chaves.length)),
        });
        for (final m in lista) {
          encontrados[m['hash']] = Map<String, dynamic>.from(m);
        }
      }
      if (mounted) {
        setState(() {
          contatos = agenda;
          matches = encontrados;
          if (agenda.isEmpty) mensagem = 'Nenhum contato disponível.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => mensagem = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> agir(BuildContext origem, Map<String, dynamic>? pessoa) async {
    final id = pessoa?['id'] as String?;
    if (ocupados.contains(id)) return;
    if (id != null) setState(() => ocupados.add(id));
    try {
      if (pessoa == null) {
        final box = origem.findRenderObject() as RenderBox;
        await SharePlus.instance.share(
          ShareParams(
            text:
                'Corra comigo no Strider! https://play.google.com/store/apps/details?id=com.felipegouvea.strider',
            sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      } else {
        final novo = pessoa['following'] != true;
        if (!novo &&
            !await confirmarDeixarDeSeguir(
              origem,
              nome: pessoa['name'],
              avatar: pessoa['avatar'],
              moldura: pessoa['frame'],
            )) {
          return;
        }
        if (!mounted) return;
        await widget.service.seguir(id!, novo);
        if (mounted) setState(() => pessoa['following'] = novo);
      }
    } catch (e) {
      if (mounted) setState(() => mensagem = ServicoSocial.erro(e));
    } finally {
      if (mounted && id != null) setState(() => ocupados.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Encontrar contatos')),
    body: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: contatos.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            children: [
              SwitchListTile(
                title: const TextoStrider(
                  'Permitir que me encontrem pelo e-mail',
                ),
                value: visivel ?? false,
                onChanged: busy || visivel == null
                    ? null
                    : (v) async {
                        setState(() => busy = true);
                        try {
                          await widget.service.chamar(
                            'strider_contact_preference',
                            {'p_enabled': v},
                          );
                          if (mounted) setState(() => visivel = v);
                        } catch (e) {
                          if (mounted) {
                            setState(() => mensagem = ServicoSocial.erro(e));
                          }
                        } finally {
                          if (mounted) setState(() => busy = false);
                        }
                      },
              ),
              const TextoStrider(
                'O Strider compara os e-mails da agenda por hash com corredores que ativaram a descoberta. Os nomes ficam no aparelho.',
              ),
              SwitchListTile(
                title: const TextoStrider('Avisar quando contatos entrarem'),
                subtitle: const TextoStrider(
                  'Opcional. Salva somente hashes por 90 dias; apenas contatos que permitem ser encontrados.',
                ),
                value: avisar,
                onChanged: busy
                    ? null
                    : (value) async {
                        if (!value) {
                          try {
                            await widget.service.chamar(
                              'strider_watch_contacts',
                              {'p_hashes': <String>[], 'p_replace': true},
                            );
                          } catch (e) {
                            if (mounted) {
                              setState(() => mensagem = ServicoSocial.erro(e));
                            }
                            return;
                          }
                        }
                        if (mounted) setState(() => avisar = value);
                        if (value && mounted) {
                          await consultar();
                          try {
                            final enabled = await widget.service.chamar(
                              'strider_contact_alerts_enabled',
                            );
                            if (mounted) {
                              setState(() => avisar = enabled == true);
                            }
                          } catch (_) {
                            if (mounted) setState(() => avisar = false);
                          }
                        }
                      },
              ),
              FilledButton(
                onPressed: busy ? null : consultar,
                child: const TextoStrider('Buscar na minha agenda'),
              ),
              if (settings)
                TextButton(
                  onPressed: FlutterContacts.permissions.openSettings,
                  child: const TextoStrider('Abrir configurações'),
                ),
              if (busy) const LinearProgressIndicator(),
              if (mensagem != null) Text(mensagem!),
            ],
          );
        }
        final c = contatos[i - 1];
        final p = hashes(c).map((h) => matches[h]).nonNulls.firstOrNull;
        return ListTile(
          title: Text(c.displayName ?? 'Contato'),
          subtitle: p == null ? null : Text(p['name']),
          trailing: p == null
              ? TextButton(
                  onPressed: () => agir(context, p),
                  child: const TextoStrider('Convidar'),
                )
              : BotaoSeguir(
                  following: p['following'] == true,
                  onTap: ocupados.contains(p['id'])
                      ? null
                      : () => agir(context, p),
                ),
        );
      },
    ),
  );
}
