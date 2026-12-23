import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'produto_model.dart';
import 'produto_repository.dart';

enum ProdutoFormTipo { produto, fornecedor, preco }

class ProdutoForm extends StatefulWidget {
  const ProdutoForm({
    super.key,
    required this.repo,
    required this.tipo,
    required this.onVoltar,
    required this.onSalvo,
    this.original,
    this.produto,
    required this.marcas,
    required this.categorias,
    required this.fornecedores,
    this.fornecedoresVinculados = const [],
  });

  final ProdutoRepository repo;
  final ProdutoFormTipo tipo;
  final ProdutoRow? original;
  final int? produto;
  final List<ProdutoRow> marcas, categorias, fornecedores;
  final List<ProdutoRow> fornecedoresVinculados;
  final VoidCallback onVoltar;
  final ValueChanged<int> onSalvo;

  @override
  State<ProdutoForm> createState() => _ProdutoFormState();
}

class _ProdutoFormState extends State<ProdutoForm> {
  final _form = GlobalKey<FormState>();
  final _campos = <String, TextEditingController>{};
  int? _marca, _categoria, _fornecedor;
  bool _ativo = true, _encomenda = true, _gravando = false, _bloqueado = false;
  String _tipoPreco = 'NORMAL';
  String? _erro;

  @override
  void initState() {
    super.initState();
    final original = widget.original;
    _marca = original?['cd_marca'] as int?;
    _categoria = original?['cd_categoria'] as int?;
    _fornecedor = original?['cd_fornecedor'] as int?;
    _ativo = original?['sn_ativo'] != false;
    _encomenda = original?['sn_permite_encomenda'] != false;
  }

  TextEditingController _c(String nome, [String padrao = '']) =>
      _campos.putIfAbsent(
        nome,
        () => TextEditingController(
          text: widget.original?[nome]?.toString() ?? padrao,
        ),
      );

  String _t(String nome, [String padrao = '']) => _c(nome, padrao).text;
  bool get _admin => produtoPodeAdministrar(widget.repo.empresa.perfil);

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _campo(
    String nome,
    String titulo, {
    bool requerido = false,
    String? dica,
    String padrao = '',
    int linhas = 1,
    String? Function(String)? validar,
    TextInputType? teclado,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: _c(nome, padrao),
      enabled: !_gravando && !_bloqueado,
      maxLines: linhas,
      keyboardType: teclado,
      decoration: InputDecoration(labelText: titulo, helperText: dica),
      validator: (v) {
        if (requerido && (v == null || v.trim().isEmpty)) {
          return 'Campo obrigatório.';
        }
        return validar?.call(v ?? '');
      },
    ),
  );

  String? _numero(
    String s, {
    bool obrigatorio = false,
    bool aceitaZero = false,
  }) {
    try {
      valorProduto(s, obrigatorio: obrigatorio, aceitaZero: aceitaZero);
      return null;
    } on FormatException catch (e) {
      return e.message;
    }
  }

  Widget _selecao(
    String tipo,
    String titulo,
    List<ProdutoRow> opcoes,
    int? atual,
    ValueChanged<int?> alterar, {
    bool opcional = false,
    bool travado = false,
  }) {
    final valores =
        opcoes
            .where((r) => r['sn_ativo'] == true || r['cd_$tipo'] == atual)
            .toList()
          ..sort(
            (a, b) => a['nm_$tipo'].toString().toLowerCase().compareTo(
              b['nm_$tipo'].toString().toLowerCase(),
            ),
          );
    final encontrado = valores.any((r) => r['cd_$tipo'] == atual);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<int>(
        initialValue: atual ?? (opcional ? 0 : null),
        isExpanded: true,
        decoration: InputDecoration(labelText: titulo),
        items: [
          if (opcional)
            const DropdownMenuItem(value: 0, child: Text('Sem categoria')),
          for (final r in valores)
            DropdownMenuItem(
              value: r['cd_$tipo'] as int,
              child: Text(
                '${r['nm_$tipo']}${r['sn_ativo'] == true ? '' : ' (inativo)'}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (!encontrado && atual != null)
            DropdownMenuItem(
              value: atual,
              child: Text('Código $atual (indisponível)'),
            ),
        ],
        onChanged: _gravando || _bloqueado || travado
            ? null
            : (v) => setState(() => alterar(v == 0 ? null : v)),
        validator: (v) =>
            !opcional && v == null ? 'Selecione uma opção.' : null,
      ),
    );
  }

  Future<void> _salvar() async {
    if (_gravando || _bloqueado || !_form.currentState!.validate()) return;
    setState(() {
      _erro = null;
      _gravando = true;
    });
    try {
      var id = widget.produto ?? 0;
      switch (widget.tipo) {
        case ProdutoFormTipo.produto:
          if (_marca == null) {
            throw const FormatException('Selecione uma marca.');
          }
          final dados = <String, dynamic>{
            'cd_marca': _marca,
            'cd_categoria': _categoria,
            'nm_produto': _t('nm_produto').trim(),
            'ds_produto': textoOpcional(_t('ds_produto')),
            'cd_referencia': textoOpcional(_t('cd_referencia')),
            'nr_codigo_barras': textoOpcional(_t('nr_codigo_barras')),
            'qt_estoque_minimo': estoqueMinimoProduto(
              _t('qt_estoque_minimo', '0'),
            ),
            'vl_preco_sugerido': valorProduto(_t('vl_preco_sugerido')),
            'sn_permite_encomenda': _encomenda,
            if (_admin) 'sn_ativo': _ativo,
          };
          id = await widget.repo.salvarProduto(dados, widget.original);
        case ProdutoFormTipo.fornecedor:
          if (_fornecedor == null) {
            throw const FormatException('Selecione um fornecedor.');
          }
          await widget.repo.salvarFornecedor(id, {
            if (widget.original == null) 'cd_fornecedor': _fornecedor,
            'cd_referencia_fornecedor': textoOpcional(
              _t('cd_referencia_fornecedor'),
            ),
            'vl_custo_referencia': valorProduto(
              _t('vl_custo_referencia'),
              aceitaZero: true,
            ),
            'ds_observacao': textoOpcional(_t('ds_observacao')),
            if (_admin) 'sn_ativo': _ativo,
          }, widget.original);
        case ProdutoFormTipo.preco:
          final dados = dadosPrecoProduto(
            tipo: _tipoPreco,
            valor: _t('vl_preco'),
            inicio: _t('dt_inicio'),
            fim: _tipoPreco == 'NORMAL' ? '' : _t('dt_fim'),
            observacao: _t('ds_observacao'),
          );
          await widget.repo.registrarPreco(id, dados);
      }
      if (mounted) {
        widget.onSalvo(id);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _erro = e.message);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = mensagemProduto(e);
          _bloqueado = true; // Não repetir gravação de resultado incerto.
        });
      }
    } finally {
      if (mounted) setState(() => _gravando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = switch (widget.tipo) {
      ProdutoFormTipo.produto =>
        widget.original == null ? 'Novo produto' : 'Editar produto',
      ProdutoFormTipo.fornecedor =>
        widget.original == null ? 'Vincular fornecedor' : 'Editar vínculo',
      ProdutoFormTipo.preco => 'Registrar preço',
    };
    final fornecedorDisponivel = widget.fornecedores
        .where(
          (r) =>
              r['cd_fornecedor'] == _fornecedor ||
              !widget.fornecedoresVinculados.any(
                (v) => v['cd_fornecedor'] == r['cd_fornecedor'],
              ),
        )
        .toList();
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          if (widget.tipo == ProdutoFormTipo.produto) ...[
            _campo('nm_produto', 'Nome do produto *', requerido: true),
            _selecao(
              'marca',
              'Marca *',
              widget.marcas,
              _marca,
              (v) => _marca = v,
            ),
            _selecao(
              'categoria',
              'Categoria',
              widget.categorias,
              _categoria,
              (v) => _categoria = v,
              opcional: true,
            ),
            _campo('cd_referencia', 'Referência do produto'),
            _campo('nr_codigo_barras', 'Código de barras'),
            _campo('ds_produto', 'Descrição', linhas: 3),
            _campo(
              'qt_estoque_minimo',
              'Estoque mínimo *',
              padrao: '0',
              dica: 'Zero desativa o alerta de reposição.',
              requerido: true,
              teclado: TextInputType.number,
              validar: (s) {
                try {
                  estoqueMinimoProduto(s);
                  return null;
                } on FormatException catch (e) {
                  return e.message;
                }
              },
            ),
            _campo(
              'vl_preco_sugerido',
              'Preço sugerido (R\$)',
              dica: 'Não define o preço vigente.',
              teclado: const TextInputType.numberWithOptions(decimal: true),
              validar: (s) => _numero(s),
            ),
            SwitchListTile(
              title: const Text('Permite encomenda'),
              contentPadding: EdgeInsets.zero,
              value: _encomenda,
              onChanged: _gravando || _bloqueado
                  ? null
                  : (v) => setState(() => _encomenda = v),
            ),
          ],
          if (widget.tipo == ProdutoFormTipo.fornecedor) ...[
            _selecao(
              'fornecedor',
              'Fornecedor *',
              fornecedorDisponivel,
              _fornecedor,
              (v) => _fornecedor = v,
              travado: widget.original != null,
            ),
            _campo('cd_referencia_fornecedor', 'Referência no fornecedor'),
            _campo(
              'vl_custo_referencia',
              'Custo de referência (R\$)',
              dica: 'Cotação opcional; não altera o custo médio do estoque.',
              teclado: const TextInputType.numberWithOptions(decimal: true),
              validar: (s) => _numero(s, aceitaZero: true),
            ),
            _campo('ds_observacao', 'Observações', linhas: 3),
          ],
          if (widget.tipo != ProdutoFormTipo.preco && _admin)
            SwitchListTile(
              title: const Text('Ativo'),
              contentPadding: EdgeInsets.zero,
              value: _ativo,
              onChanged: _gravando || _bloqueado
                  ? null
                  : (v) => setState(() => _ativo = v),
            ),
          if (widget.tipo == ProdutoFormTipo.preco) ...[
            DropdownButtonFormField<String>(
              initialValue: _tipoPreco,
              decoration: const InputDecoration(labelText: 'Tipo de preço'),
              items: const [
                DropdownMenuItem(value: 'NORMAL', child: Text('Normal')),
                DropdownMenuItem(
                  value: 'PROMOCIONAL',
                  child: Text('Promocional'),
                ),
              ],
              onChanged: _gravando || _bloqueado
                  ? null
                  : (v) => setState(() => _tipoPreco = v ?? 'NORMAL'),
            ),
            const SizedBox(height: 14),
            _campo(
              'vl_preco',
              'Valor de venda (R\$) *',
              requerido: true,
              teclado: const TextInputType.numberWithOptions(decimal: true),
              validar: (s) => _numero(s, obrigatorio: true),
            ),
            const Text(
              'Datas e horários de Brasília (UTC−3). Formato DD/MM/AAAA HH:MM.',
            ),
            const SizedBox(height: 8),
            _campo(
              'dt_inicio',
              'Início${_tipoPreco == 'NORMAL' ? '' : ' *'}',
              dica: _tipoPreco == 'NORMAL'
                  ? 'Vazio: inicia no horário do banco ao salvar.'
                  : 'Início inclusivo.',
              requerido: _tipoPreco == 'PROMOCIONAL',
            ),
            if (_tipoPreco == 'PROMOCIONAL')
              _campo(
                'dt_fim',
                'Fim *',
                dica: 'Fim exclusivo; o banco volta ao preço aplicável.',
                requerido: true,
              ),
            _campo('ds_observacao', 'Observações', linhas: 2),
            const MessageBox(
              'O histórico não pode ser editado ou excluído. Para mudar o preço normal, registre um novo preço.',
            ),
          ],
          if (_erro != null) ...[
            const SizedBox(height: 12),
            MessageBox(_erro!, error: true),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _gravando || _bloqueado ? null : _salvar,
                icon: _gravando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: const Text('Salvar'),
              ),
              OutlinedButton(
                onPressed: _gravando ? null : widget.onVoltar,
                child: Text(_bloqueado ? 'Voltar e atualizar' : 'Cancelar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
