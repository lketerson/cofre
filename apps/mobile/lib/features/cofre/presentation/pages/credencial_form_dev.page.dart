import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/componentes.widget.dart';
import '../../../../core/design_system/icones.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/gerador_senha.util.dart';
import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/state/base.state.dart';
import '../../../credenciais/domain/entities/campo_credencial.entity.dart';
import '../../../credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import '../../../credenciais/domain/repositories/credencial.repository.interface.dart';
import '../../../credenciais/presentation/controllers/salvar_credencial.cubit.dart';

/// Formulário provisório de dev (ADR-029): nome, origem, usuário e senha FICTÍCIOS. Os textos vivem só nos
/// controllers dos campos; o cubit recebe `ValorSecreto` e devolve apenas o ID. Outros campos da credencial
/// editada são preservados.
class CredencialFormDevPage extends StatefulWidget {
  const CredencialFormDevPage({super.key, required this.repositorio, this.id});

  final RepositorioCredencialInterface repositorio;
  final String? id;

  @override
  State<CredencialFormDevPage> createState() => _CredencialFormDevPageState();
}

class _CredencialFormDevPageState extends State<CredencialFormDevPage> {
  final _nome = TextEditingController();
  final _origem = TextEditingController(text: 'https://exemplo.test');
  final _usuario = TextEditingController();
  final _senha = TextEditingController();
  final _gerador = GeradorSenha(FonteAleatoriaSegura());
  bool _mostrarSenha = false;
  List<CampoCredencial> _outros = const [];
  String? _idUsuario;
  String? _idSenha;
  bool _pronto = false;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final id = widget.id;
    if (id != null) {
      try {
        final c = await widget.repositorio.obter(id);
        if (c == null) throw StateError('ausente');
        _nome.text = c.nome;
        _origem.text = c.origensPermitidas.join(',');
        final outros = <CampoCredencial>[];
        for (final campo in c.campos) {
          if (campo.tipo == TipoCampoCredencial.usuario && _idUsuario == null) {
            _idUsuario = campo.id;
            _usuario.text = campo.segredo.usar(utf8.decode);
            campo.segredo.descartar();
          } else if (campo.tipo == TipoCampoCredencial.senha && _idSenha == null) {
            _idSenha = campo.id;
            _senha.text = campo.segredo.usar(utf8.decode);
            campo.segredo.descartar();
          } else {
            outros.add(campo);
          }
        }
        _outros = outros;
      } on Object {
        if (mounted) setState(() => _falhou = true);
        return;
      }
    }
    if (mounted) setState(() => _pronto = true);
  }

  @override
  void dispose() {
    for (final c in _outros) {
      c.segredo.descartar();
    }
    _nome.dispose();
    _origem.dispose();
    _usuario.dispose();
    _senha.dispose();
    super.dispose();
  }

  CampoCredencial _campo(String? id, TipoCampoCredencial tipo, String rotulo, String texto) => CampoCredencial(
    id: id ?? '${tipo.name}-${DateTime.now().microsecondsSinceEpoch}',
    tipo: tipo,
    rotulo: rotulo,
    segredo: ValorSecreto(Uint8List.fromList(utf8.encode(texto))),
  );

  void _salvar(BuildContext context) {
    final campos = [
      ..._outros,
      _campo(_idUsuario, TipoCampoCredencial.usuario, 'Usuário', _usuario.text),
      _campo(_idSenha, TipoCampoCredencial.senha, 'Senha', _senha.text),
    ];
    _outros = const [];
    context.read<SalvarCredencialCubit>().salvar(
      id: widget.id,
      nome: _nome.text,
      origensPermitidas: _origem.text.split(',').map((o) => o.trim()).where((o) => o.isNotEmpty).toList(),
      campos: campos,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SalvarCredencialCubit, EstadoBase<String>>(
      listener: (context, estado) {
        if (estado is EstadoSucesso<String>) Navigator.of(context).pop(true);
      },
      builder: (context, estado) {
        final salvando = estado is EstadoCarregando<String>;
        return Scaffold(
          appBar: AppBar(title: Text(widget.id == null ? 'Nova credencial' : 'Editar credencial')),
          body: _falhou
              ? const EstadoCentral(
                  topo: Icon(IconesCofre.warningCircle, size: 40),
                  titulo: 'Credencial indisponível.',
                  texto: 'Volte e abra a lista de novo.',
                )
              : !_pronto
              ? const Center(
                  child: Orbe(variante: VarianteOrbe.trabalhando, rotulo: 'Abrindo a credencial'),
                )
              // O rodapé fica no corpo, e não no bottomNavigationBar, para subir junto com o teclado.
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.all(context.medidas.margem),
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: context.medidas.secao,
                            children: [
                              TextField(
                                key: const Key('campo-origem'),
                                controller: _origem,
                                keyboardType: TextInputType.url,
                                decoration: const InputDecoration(
                                  labelText: 'Site',
                                  helperText: 'Endereço https. Mais de um? Separe por vírgula.',
                                ),
                              ),
                              TextField(
                                key: const Key('campo-nome'),
                                controller: _nome,
                                decoration: const InputDecoration(labelText: 'Nome'),
                              ),
                              TextField(
                                key: const Key('campo-usuario'),
                                controller: _usuario,
                                autocorrect: false,
                                decoration: const InputDecoration(labelText: 'Usuário ou e-mail'),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: context.medidas.titulo,
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('campo-senha'),
                                      controller: _senha,
                                      obscureText: !_mostrarSenha,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      decoration: InputDecoration(
                                        labelText: 'Senha',
                                        helperText: 'A senha fica só no celular.',
                                        suffixIcon: IconButton(
                                          key: const Key('botao-mostrar-senha'),
                                          tooltip: _mostrarSenha ? 'Ocultar senha' : 'Mostrar senha',
                                          icon: Icon(_mostrarSenha ? IconesCofre.eyeSlash : IconesCofre.eye),
                                          onPressed: () => setState(() => _mostrarSenha = !_mostrarSenha),
                                        ),
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    key: const Key('botao-gerar-senha'),
                                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                                    onPressed: () => _senha.text = _gerador.gerar(),
                                    icon: const Icon(IconesCofre.arrowsClockwise),
                                    label: const Text('Gerar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (estado is EstadoErro<String>)
                            Padding(
                              padding: EdgeInsets.only(top: context.medidas.secao),
                              child: const AvisoBanner(
                                key: Key('erro-salvar'),
                                icone: IconesCofre.warningCircle,
                                titulo: 'Dados inválidos ou cofre bloqueado.',
                                texto: 'Confira o site (https) e tente de novo.',
                                tom: TomCofre.critico,
                              ),
                            ),
                        ],
                      ),
                    ),
                    RodapeAcoes(
                      children: [
                        FilledButton(
                          key: const Key('botao-salvar'),
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                          onPressed: salvando ? null : () => _salvar(context),
                          child: Text(salvando ? 'Salvando…' : 'Salvar'),
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }
}
