import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import 'cadastro_model.dart';
import 'cadastro_repository.dart';

class CadastroForm extends StatefulWidget {
  const CadastroForm({
    super.key,
    required this.tipo,
    required this.repository,
    required this.original,
    required this.onCancel,
    required this.onSaved,
  });

  final CadastroTipo tipo;
  final CadastroRepository repository;
  final Map<String, dynamic>? original;
  final VoidCallback onCancel;
  final VoidCallback onSaved;

  @override
  State<CadastroForm> createState() => _CadastroFormState();
}

class _CadastroFormState extends State<CadastroForm> {
  final _form = GlobalKey<FormState>();
  final _controls = <String, TextEditingController>{};
  bool _saving = false;
  bool _blocked = false;
  bool _ativo = true;
  String? _error;

  bool get _edit => podeEditar(widget.repository.empresa.perfil);
  bool get _admin => podeAdministrar(widget.repository.empresa.perfil);

  @override
  void initState() {
    super.initState();
    _ativo = widget.original?['sn_ativo'] != false;
    for (final campo in widget.tipo.campos) {
      _controls[campo.coluna] = TextEditingController(
        text: exibirCampo(campo, widget.original?[campo.coluna]),
      );
    }
  }

  @override
  void dispose() {
    for (final control in _controls.values) {
      control.dispose();
    }
    super.dispose();
  }

  bool _canEdit(CampoCadastro campo) =>
      _edit && (campo.tipo != CampoTipo.dinheiro || _admin);

  TextInputType _keyboard(CampoTipo tipo) {
    return switch (tipo) {
      CampoTipo.dinheiro => const TextInputType.numberWithOptions(
        decimal: true,
      ),
      CampoTipo.cpf ||
      CampoTipo.documento ||
      CampoTipo.cep => TextInputType.number,
      CampoTipo.telefone || CampoTipo.whatsapp => TextInputType.phone,
      CampoTipo.email => TextInputType.emailAddress,
      CampoTipo.nascimento => TextInputType.datetime,
      CampoTipo.observacao => TextInputType.multiline,
      _ => TextInputType.text,
    };
  }

  Future<void> _save() async {
    if (_saving ||
        _blocked ||
        !_edit ||
        !(_form.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.salvar(
        tipo: widget.tipo,
        entradas: {
          for (final entry in _controls.entries) entry.key: entry.value.text,
        },
        original: widget.original,
        ativo: _ativo,
      );
      if (mounted) {
        widget.onSaved();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = mensagemCadastro(error, salvando: true);
          // Em uma resposta ambígua, não repetir um INSERT às cegas.
          const known = {'23505', '23514', '22001', '22003', '22P02', '23502'};
          _blocked =
              error is! FormatException &&
              !(error is PostgrestException && known.contains(error.code));
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _field(CampoCadastro campo) {
    final readOnly = !_canEdit(campo) || _saving || _blocked;
    return TextFormField(
      controller: _controls[campo.coluna],
      readOnly: readOnly,
      keyboardType: _keyboard(campo.tipo),
      textCapitalization: campo.tipo == CampoTipo.uf
          ? TextCapitalization.characters
          : TextCapitalization.none,
      minLines: campo.tipo == CampoTipo.observacao ? 3 : 1,
      maxLines: campo.tipo == CampoTipo.observacao ? 5 : 1,
      decoration: InputDecoration(
        labelText: campo.obrigatorio ? '${campo.rotulo} *' : campo.rotulo,
        hintText: campo.tipo == CampoTipo.nascimento ? 'DD/MM/AAAA' : null,
        helperText: campo.tipo == CampoTipo.dinheiro
            ? 'Vazio: sem limite definido. Zero: sem crédito disponível.'
            : null,
        helperMaxLines: 2,
      ),
      validator: (value) {
        if (!_canEdit(campo)) {
          return null;
        }
        if (widget.original != null &&
            value == exibirCampo(campo, widget.original?[campo.coluna])) {
          return null;
        }
        return validarCampo(campo, value ?? '');
      },
    );
  }

  List<Widget> _section(String title, List<CampoCadastro> fields) {
    if (fields.isEmpty) {
      return const [];
    }
    return [
      const SizedBox(height: 20),
      Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 720
              ? 3
              : width >= 460
              ? 2
              : 1;
          final fieldWidth = (width - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 16,
            children: [
              for (final campo in fields)
                SizedBox(
                  width:
                      campo.tipo == CampoTipo.observacao ||
                          campo.tipo == CampoTipo.dinheiro
                      ? width
                      : fieldWidth,
                  child: _field(campo),
                ),
            ],
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tipo = widget.tipo;
    final original = widget.original;
    final title = original == null
        ? 'Novo cadastro — ${tipo.singular}'
        : _edit
        ? 'Editar ${tipo.singular.toLowerCase()}'
        : 'Consultar ${tipo.singular.toLowerCase()}';
    final addressNames = camposEndereco.map((c) => c.coluna).toSet();
    final contactNames = camposContato.map((c) => c.coluna).toSet();
    final principal = tipo.campos
        .where(
          (c) =>
              !addressNames.contains(c.coluna) &&
              !contactNames.contains(c.coluna) &&
              c.tipo != CampoTipo.dinheiro &&
              c.tipo != CampoTipo.observacao,
        )
        .toList();
    final contato = tipo.campos
        .where((c) => contactNames.contains(c.coluna))
        .toList();
    final endereco = tipo.campos
        .where((c) => addressNames.contains(c.coluna))
        .toList();
    final financeiro = tipo.campos
        .where((c) => c.tipo == CampoTipo.dinheiro)
        .toList();
    final obs = tipo.campos
        .where((c) => c.tipo == CampoTipo.observacao)
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar à lista',
          icon: const Icon(Icons.arrow_back),
          onPressed: _saving ? null : widget.onCancel,
        ),
        title: Text(title),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Form(
                key: _form,
                child: Card(
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.repository.empresa.nome,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _edit
                              ? 'Campos com * são obrigatórios.'
                              : 'Modo de consulta — alterações não permitidas.',
                        ),
                        ..._section('Identificação', principal),
                        ..._section('Contato', contato),
                        ..._section('Endereço', endereco),
                        ..._section('Crédito', financeiro),
                        ..._section('Informações adicionais', obs),
                        if (original != null) ...[
                          const SizedBox(height: 16),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              _ativo ? 'Cadastro ativo' : 'Cadastro inativo',
                            ),
                            subtitle: Text(
                              _admin
                                  ? 'A alteração de situação será aplicada ao salvar.'
                                  : 'A situação só pode ser alterada pelo administrador.',
                            ),
                            value: _ativo,
                            onChanged: _admin && !_saving && !_blocked
                                ? (value) => setState(() => _ativo = value)
                                : null,
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          MessageBox(_error!, error: true),
                        ],
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            if (_edit)
                              FilledButton.icon(
                                onPressed: _saving || _blocked ? null : _save,
                                icon: const Icon(Icons.save_outlined),
                                label: Text(_saving ? 'Salvando...' : 'Salvar'),
                              ),
                            OutlinedButton(
                              onPressed: _saving ? null : widget.onCancel,
                              child: Text(_edit ? 'Cancelar' : 'Voltar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
