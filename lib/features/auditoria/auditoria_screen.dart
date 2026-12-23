import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_theme.dart';
import '../auth/session_controller.dart';
import '../empresa/empresa_acesso.dart';
import 'auditoria_model.dart';
import 'auditoria_repository.dart';

class AuditoriaScreen extends StatefulWidget {
  const AuditoriaScreen({
    super.key,
    required this.controller,
    required this.empresa,
    required this.onBack,
  });
  final SessionController controller;
  final EmpresaAcesso empresa;
  final VoidCallback onBack;

  @override
  State<AuditoriaScreen> createState() => _AuditoriaScreenState();
}

class _AuditoriaScreenState extends State<AuditoriaScreen> {
  late final AuditoriaRepository _api;
  final _inicio = TextEditingController();
  final _fim = TextEditingController();
  final _outroUsuario = TextEditingController();
  String _tabela = '';
  String _responsavel = '';
  String _acao = '';
  Map<String, String> _nomes = {};
  late FiltroAuditoria _filtro;
  late FiltroAuditoria _principal;
  List<String?> _cursores = [null];
  PaginaAuditoria? _pagina;
  bool _carregando = false;
  String? _erro;
  String? _erroFiltro;

  @override
  void initState() {
    super.initState();
    _api = AuditoriaRepository(
      widget.controller,
      widget.empresa,
      widget.controller.session?.user.id ?? '',
    );
    final hoje = hojeAuditoria();
    _inicio.text = dataAuditoria(hoje.subtract(const Duration(days: 6)));
    _fim.text = dataAuditoria(hoje);
    _filtro = FiltroAuditoria.periodo(inicio: _inicio.text, fim: _fim.text);
    _principal = _filtro;
    if (_api.sessaoValida) {
      _carregar(_filtro, [null], atualizarNomes: true);
    }
  }

  @override
  void dispose() {
    _inicio.dispose();
    _fim.dispose();
    _outroUsuario.dispose();
    super.dispose();
  }

  Future<void> _carregar(
    FiltroAuditoria filtro,
    List<String?> cursores, {
    bool atualizarNomes = false,
  }) async {
    if (_carregando || !_api.sessaoValida) {
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
      _pagina = null;
      _filtro = filtro;
      _cursores = List.of(cursores);
    });
    try {
      var nomes = _nomes;
      if (atualizarNomes) {
        final usuarios = await _api.usuarios();
        nomes = {for (final u in usuarios) u.codigo: u.nome};
      }
      if (!mounted) {
        return;
      }
      final pagina = await _api.consultar(filtro, antes: cursores.last);
      if (mounted && _api.sessaoValida) {
        setState(() {
          _nomes = nomes;
          _pagina = pagina;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _pagina = null;
          _erro =
              (e is PostgrestException && e.code == '42501') ||
                  !_api.sessaoValida
              ? 'Acesso à auditoria negado. Atualize suas empresas ou entre novamente.'
              : 'Não foi possível consultar a auditoria. Confira a conexão e tente novamente.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _carregando = false);
      }
    }
  }

  void _aplicar() {
    try {
      final filtro = FiltroAuditoria.periodo(
        inicio: _inicio.text,
        fim: _fim.text,
        tabela: _tabela.isEmpty ? null : _tabela,
        acao: _acao.isEmpty ? null : AcaoAuditoria.ler(_acao),
        origem: _responsavel == 'BANCO'
            ? 'BANCO'
            : _responsavel == 'AUTENTICADO'
            ? 'AUTENTICADO'
            : null,
        usuario: _responsavel == 'OUTRO'
            ? _outroUsuario.text
            : _responsavel.isEmpty ||
                  _responsavel == 'BANCO' ||
                  _responsavel == 'AUTENTICADO'
            ? null
            : _responsavel,
      );
      setState(() {
        _erroFiltro = null;
        _principal = filtro;
      });
      _carregar(filtro, [null], atualizarNomes: true);
    } on FormatException catch (e) {
      setState(() => _erroFiltro = e.message);
    }
  }

  void _atalho(DateTime inicio, DateTime fim) {
    _inicio.text = dataAuditoria(inicio);
    _fim.text = dataAuditoria(fim);
    _aplicar();
  }

  void _relacionados(FiltroAuditoria filtro) {
    setState(() => _erroFiltro = null);
    _carregar(filtro, [null]);
  }

  Future<void> _detalhes(EventoAuditoria evento) async {
    if (!_api.sessaoValida || _carregando) {
      return;
    }
    final filtro = await showDialog<FiltroAuditoria>(
      context: context,
      builder: (context) => AnimatedBuilder(
        animation: widget.controller,
        builder: (context, child) => _api.sessaoValida
            ? DetalheEventoAuditoria(evento: evento, nomes: _nomes)
            : AlertDialog(
                title: const Text('Acesso indisponível'),
                content: const Text('Sua sessão ou empresa foi alterada.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fechar'),
                  ),
                ],
              ),
      ),
    );
    if (mounted && filtro != null && _api.sessaoValida) {
      _relacionados(filtro);
    }
  }

  Widget _campoData(String label, TextEditingController controller) =>
      TextField(
        controller: controller,
        enabled: !_carregando,
        keyboardType: TextInputType.datetime,
        decoration: InputDecoration(labelText: label, hintText: 'DD/MM/AAAA'),
      );

  Widget _dropdown(
    String label,
    String valor,
    Map<String, String> opcoes,
    ValueChanged<String?> callback,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label:$valor'),
    initialValue: valor,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final entry in opcoes.entries)
        DropdownMenuItem(
          value: entry.key,
          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: _carregando ? null : callback,
  );

  Widget _painelFiltros() {
    final hoje = hojeAuditoria();
    final responsaveis = <String, String>{
      '': 'Todos',
      'BANCO': 'Operações do banco',
      'AUTENTICADO': 'Usuários autenticados',
      ..._nomes.map(
        (id, nome) => MapEntry(id, '$nome • ${id.substring(0, 8)}'),
      ),
      'OUTRO': 'Outro UUID',
    };
    // Um usuário anteriormente selecionado pode ter tido seu vínculo removido.
    if (!responsaveis.containsKey(_responsavel)) {
      responsaveis[_responsavel] = 'Usuário $_responsavel';
    }
    final tabelas = tabelasAuditoria.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filtros', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton(
                  onPressed: _carregando ? null : () => _atalho(hoje, hoje),
                  child: const Text('Hoje'),
                ),
                OutlinedButton(
                  onPressed: _carregando
                      ? null
                      : () => _atalho(
                          hoje.subtract(const Duration(days: 6)),
                          hoje,
                        ),
                  child: const Text('Últimos 7 dias'),
                ),
                OutlinedButton(
                  onPressed: _carregando
                      ? null
                      : () =>
                            _atalho(DateTime.utc(hoje.year, hoje.month), hoje),
                  child: const Text('Este mês'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                final colunas = c.maxWidth >= 820
                    ? 4
                    : c.maxWidth >= 470
                    ? 2
                    : 1;
                final width = (c.maxWidth - (colunas - 1) * 10) / colunas;
                return Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: [
                    for (final campo in [
                      _campoData('Início', _inicio),
                      _campoData('Fim', _fim),
                      _dropdown('Tabela', _tabela, {
                        '': 'Todas',
                        for (final t in tabelas) t.key: t.value,
                      }, (v) => setState(() => _tabela = v ?? '')),
                      _dropdown('Ação', _acao, {
                        '': 'Todas',
                        for (final a in AcaoAuditoria.values)
                          a.codigo: a.rotulo,
                      }, (v) => setState(() => _acao = v ?? '')),
                      _dropdown(
                        'Responsável',
                        _responsavel,
                        responsaveis,
                        (v) => setState(() => _responsavel = v ?? ''),
                      ),
                    ])
                      SizedBox(width: width, child: campo),
                    if (_responsavel == 'OUTRO')
                      SizedBox(
                        width: c.maxWidth >= 470 ? 2 * width + 10 : width,
                        child: TextField(
                          enabled: !_carregando,
                          controller: _outroUsuario,
                          decoration: const InputDecoration(
                            labelText: 'UUID do responsável',
                          ),
                          autocorrect: false,
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: _carregando ? null : _aplicar,
                      icon: const Icon(Icons.filter_alt_outlined),
                      label: const Text('Aplicar filtros'),
                    ),
                  ],
                );
              },
            ),
            if (_erroFiltro != null) ...[
              const SizedBox(height: 10),
              MessageBox(_erroFiltro!, error: true),
            ],
          ],
        ),
      ),
    );
  }

  String _descricaoFiltros() {
    if (_filtro.operacao != null) {
      return 'Operação ${_filtro.operacao}';
    }
    if (_filtro.transacao != null) {
      return 'Transação #${_filtro.transacao}';
    }
    return [
      '${dataAuditoria(_filtro.inicio!)} a ${dataAuditoria(_filtro.fim!)}',
      if (_filtro.tabela != null) rotuloTabela(_filtro.tabela!),
      if (_filtro.acao != null) _filtro.acao!.rotulo,
      if (_filtro.origem == 'BANCO') 'Banco',
      if (_filtro.origem == 'AUTENTICADO') 'Autenticados',
      if (_filtro.usuario != null) _nomes[_filtro.usuario] ?? _filtro.usuario!,
    ].join(' • ');
  }

  Widget _grupo(List<EventoAuditoria> eventos) {
    final e = eventos.first;
    final transacao = e.operacao == null;
    final id = transacao ? e.transacao : e.operacao!;
    final filtro = transacao
        ? FiltroAuditoria.porTransacao(id)
        : FiltroAuditoria.porOperacao(id);
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  transacao
                      ? 'Transação #$id'
                      : 'Operação ${id.substring(0, 8)}…',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('${eventos.length} nesta página'),
                if (!_filtro.relacionado)
                  TextButton(
                    onPressed: _carregando ? null : () => _relacionados(filtro),
                    child: const Text('Ver relacionados'),
                  ),
              ],
            ),
            const Divider(),
            for (var i = 0; i < eventos.length; i++) ...[
              if (i > 0) const Divider(height: 12),
              LinhaEventoAuditoria(
                evento: eventos[i],
                nomes: _nomes,
                onDetalhes: () => _detalhes(eventos[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final permitido =
        _api.sessaoValida && podeConsultarAuditoria(widget.empresa.perfil);
    final pagina = _pagina;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar',
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Auditoria'),
        actions: [
          if (permitido)
            IconButton(
              tooltip: 'Atualizar auditoria',
              onPressed: _carregando
                  ? null
                  : () => _carregar(_filtro, [null], atualizarNomes: true),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: !permitido
            ? const Center(child: Text('Perfil sem acesso à auditoria.'))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.empresa.nome,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Horário de Brasília • Histórico de alterações, somente consulta.',
                        ),
                        const SizedBox(height: 12),
                        if (!_filtro.relacionado)
                          _painelFiltros()
                        else ...[
                          OutlinedButton.icon(
                            onPressed: _carregando
                                ? null
                                : () => _carregar(_principal, [null]),
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Voltar aos filtros'),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Eventos da referência selecionada, em todas as datas. A paginação continua ativa.',
                          ),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          'Eventos encontrados',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        SelectableText(_descricaoFiltros()),
                        const SizedBox(height: 6),
                        if (_carregando) const LinearProgressIndicator(),
                        if (_erro != null) ...[
                          MessageBox(_erro!, error: true),
                          TextButton(
                            onPressed: _carregando
                                ? null
                                : () => _carregar(
                                    _filtro,
                                    _cursores,
                                    atualizarNomes: true,
                                  ),
                            child: const Text('Tentar novamente'),
                          ),
                        ],
                        if (!_carregando && pagina != null) ...[
                          Text(
                            'Página ${_cursores.length} • ${pagina.eventos.length} eventos • Código decrescente',
                          ),
                          const SizedBox(height: 6),
                          if (pagina.eventos.isEmpty)
                            const MessageBox(
                              'Nenhum evento encontrado para a consulta.',
                            ),
                          if (pagina.eventos.isNotEmpty)
                            const Text(
                              'Grupos podem continuar em outras páginas. Abra os detalhes para ver valores e referências.',
                            ),
                          for (final grupo in pagina.grupos.values)
                            _grupo(grupo),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _cursores.length <= 1
                                    ? null
                                    : () => _carregar(
                                        _filtro,
                                        _cursores.sublist(
                                          0,
                                          _cursores.length - 1,
                                        ),
                                      ),
                                icon: const Icon(Icons.chevron_left),
                                label: const Text('Anterior'),
                              ),
                              FilledButton.icon(
                                onPressed: pagina.proximo == null
                                    ? null
                                    : () => _carregar(_filtro, [
                                        ..._cursores,
                                        pagina.proximo,
                                      ]),
                                icon: const Icon(Icons.chevron_right),
                                label: const Text('Próxima'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class LinhaEventoAuditoria extends StatelessWidget {
  const LinhaEventoAuditoria({
    super.key,
    required this.evento,
    required this.nomes,
    required this.onDetalhes,
  });
  final EventoAuditoria evento;
  final Map<String, String> nomes;
  final VoidCallback onDetalhes;

  @override
  Widget build(BuildContext context) {
    final cor = switch (evento.acao) {
      AcaoAuditoria.inclusao => brandColor,
      AcaoAuditoria.alteracao => Theme.of(context).colorScheme.primary,
      AcaoAuditoria.exclusao => Theme.of(context).colorScheme.error,
    };
    return InkWell(
      onTap: onDetalhes,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              switch (evento.acao) {
                AcaoAuditoria.inclusao => Icons.add_circle_outline,
                AcaoAuditoria.alteracao => Icons.edit_outlined,
                AcaoAuditoria.exclusao => Icons.delete_outline,
              },
              color: cor,
              size: 21,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${evento.acao.rotulo} • ${rotuloTabela(evento.tabela)}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: cor),
                  ),
                  Text('#${evento.codigo} • ${evento.dataLocal}'),
                  Text(evento.responsavel(nomes)),
                  Text(
                    evento.resumoChave,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (evento.campos.isNotEmpty)
                    Text(
                      '${evento.campos.length} campo(s) alterado(s)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Ver detalhes do evento ${evento.codigo}',
              onPressed: onDetalhes,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

class DetalheEventoAuditoria extends StatelessWidget {
  const DetalheEventoAuditoria({
    super.key,
    required this.evento,
    required this.nomes,
  });
  final EventoAuditoria evento;
  final Map<String, String> nomes;

  Widget _campo(String rotulo, String valor) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        SelectableText(valor),
      ],
    ),
  );

  Widget _chaves(String titulo, Map<String, Object?> mapa) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      for (final entry in mapa.entries)
        _campo(entry.key, valorAuditoria(mapa, entry.key)),
    ],
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Evento #${evento.codigo}'),
    content: SizedBox(
      width: 640,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _campo('Ação', '${evento.acao.rotulo} (${evento.acao.codigo})'),
            _campo(
              'Tabela',
              '${rotuloTabela(evento.tabela)} (${evento.tabela})',
            ),
            _campo('Data e hora (Brasília)', evento.dataLocal),
            _campo('Responsável', evento.responsavel(nomes)),
            if (evento.usuario != null)
              _campo('UUID do responsável', evento.usuario!),
            _campo(
              'Origem / papel no banco',
              '${evento.origem} / ${evento.role}',
            ),
            _campo('Transação', evento.transacao),
            _campo('Operação', evento.operacao ?? 'Sem código de operação'),
            const Divider(),
            _chaves('Chave do registro', evento.chave),
            if (evento.chaveAnterior != null)
              _chaves('Chave anterior', evento.chaveAnterior!),
            const Divider(),
            Text(
              'Valores registrados',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'A auditoria registra apenas campos permitidos. Campo não registrado não significa valor nulo nem ausência de alteração.',
            ),
            const SizedBox(height: 8),
            if (evento.camposVisiveis.isEmpty)
              const Text(
                'Não há valores de campos registrados para este evento. Consulte as chaves e referências.',
              ),
            for (final campo in evento.camposVisiveis)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      campo,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    LayoutBuilder(
                      builder: (context, c) {
                        final lado = c.maxWidth >= 360
                            ? (c.maxWidth - 12) / 2
                            : c.maxWidth;
                        return Wrap(
                          spacing: 12,
                          children: [
                            SizedBox(
                              width: lado,
                              child: _campo(
                                'Antes',
                                valorAuditoria(evento.antes, campo),
                              ),
                            ),
                            SizedBox(
                              width: lado,
                              child: _campo(
                                'Depois',
                                valorAuditoria(evento.depois, campo),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const Divider(height: 6),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (evento.operacao != null)
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context)
                        .pop(FiltroAuditoria.porOperacao(evento.operacao!)),
                child: const Text('Eventos da operação'),
              ),
            OutlinedButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pop(FiltroAuditoria.porTransacao(evento.transacao)),
              child: const Text('Eventos da transação'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Fechar'),
      ),
    ],
  );
}
