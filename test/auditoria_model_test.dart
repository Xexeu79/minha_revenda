import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_revenda/features/auditoria/auditoria_model.dart';
import 'package:minha_revenda/features/auditoria/auditoria_screen.dart';
import 'package:minha_revenda/features/empresa/empresa_acesso.dart';

const uid = '12345678-1234-1234-1234-123456789abc';
const op = 'abcdefab-1234-1234-1234-123456789abc';

Map<String, dynamic> evento({
  String codigo = '2937',
  String? operacao,
  String transacao = '1234',
}) => <String, dynamic>{
  'cd_auditoria_evento': codigo,
  'cd_empresa': '91',
  'cd_usuario': uid,
  'tp_origem': 'AUTENTICADO',
  'nm_role_bd': 'authenticated',
  'nm_tabela': 'usuario_empresa',
  'tp_acao': 'UPDATE',
  'js_chave': <String, Object?>{'cd_empresa': '91', 'cd_usuario': uid},
  'js_chave_anterior': null,
  'ar_campos_alterados': ['sn_ativo', 'tp_perfil', 'nm_privado'],
  'js_antes': <String, Object?>{'sn_ativo': false, 'tp_perfil': 'CONSULTA'},
  'js_depois': <String, Object?>{'sn_ativo': true, 'tp_perfil': 'OPERADOR'},
  'cd_operacao': operacao,
  'nr_transacao': transacao,
  'dt_evento_local': '23/12/2026 15:42:17.298',
};

Map<String, dynamic> resposta(
  List<Map<String, dynamic>> eventos, {
  bool mais = false,
}) => <String, dynamic>{
  'cd_empresa': '91',
  'eventos': eventos,
  'tem_mais': mais,
};

FiltroAuditoria filtro({
  String inicio = '01/12/2026',
  String fim = '23/12/2026',
}) => FiltroAuditoria.periodo(
  inicio: inicio,
  fim: fim,
  hoje: DateTime.utc(2026, 12, 23),
);

void main() {
  test('Somente ADMIN tem acesso à auditoria', () {
    expect(podeConsultarAuditoria(Perfil.admin), isTrue);
    expect(podeConsultarAuditoria(Perfil.consulta), isFalse);
    expect(podeConsultarAuditoria(Perfil.operador), isFalse);
  });

  test('Todas as 49 tabelas auditadas têm rótulos', () {
    expect(tabelasAuditoria.length, 49);
    expect(rotuloTabela('usuario_empresa'), 'Usuários e permissões');
    expect(rotuloTabela('tabela_nova'), 'tabela_nova');
  });

  test('Data de Brasília não depende do fuso do dispositivo', () {
    expect(
      hojeAuditoria(DateTime.utc(2026, 12, 24, 2, 30)),
      DateTime.utc(2026, 12, 23),
    );
    expect(dataAuditoria(DateTime.utc(2026, 1, 2)), '02/01/2026');
    expect(dataSqlAuditoria(DateTime.utc(2026, 1, 2)), '2026-01-02');
  });

  test('Datas inválidas não são normalizadas silenciosamente', () {
    expect(() => lerDataAuditoria('31/02/2026'), throwsFormatException);
    expect(() => lerDataAuditoria('29/02/2025'), throwsFormatException);
    expect(lerDataAuditoria('29/02/2024'), DateTime.utc(2024, 2, 29));
    expect(() => lerDataAuditoria('2026-12-23'), throwsFormatException);
  });

  test('Intervalo invertido, futuro e excessivo são rejeitados', () {
    expect(
      () => filtro(inicio: '23/12/2026', fim: '22/12/2026'),
      throwsFormatException,
    );
    expect(() => filtro(fim: '24/12/2026'), throwsFormatException);
    expect(() => filtro(inicio: '01/01/2025'), throwsFormatException);
    final f = FiltroAuditoria.periodo(
      inicio: '01/01/2024',
      fim: '31/12/2024',
      hoje: DateTime.utc(2026, 12, 23),
    );
    expect(f.fim!.difference(f.inicio!).inDays, 365);
  });

  test('Filtros enviados juntos com empresa e cursor exclusivo', () {
    final f = FiltroAuditoria.periodo(
      inicio: '01/12/2026',
      fim: '23/12/2026',
      hoje: DateTime.utc(2026, 12, 23),
      usuario: uid,
      tabela: 'usuario_empresa',
      acao: AcaoAuditoria.alteracao,
    );
    expect(f.parametros(91, antes: '2937'), {
      'p_empresa': 91,
      'p_inicio': '2026-12-01',
      'p_fim': '2026-12-23',
      'p_tabela': 'usuario_empresa',
      'p_acao': 'UPDATE',
      'p_origem': null,
      'p_usuario': uid,
      'p_operacao': null,
      'p_transacao': null,
      'p_antes': '2937',
      'p_limite': 50,
    });
  });

  test('Origem BANCO não pode ser combinada com usuário', () {
    expect(
      () => FiltroAuditoria.periodo(
        inicio: '01/12/2026',
        fim: '23/12/2026',
        hoje: DateTime.utc(2026, 12, 23),
        usuario: uid,
        origem: 'BANCO',
      ),
      throwsFormatException,
    );
  });

  test('Referências relacionadas não herdam filtros ou datas', () {
    final f = FiltroAuditoria.porOperacao(op);
    expect(f.relacionado, isTrue);
    expect(f.parametros(91)['p_inicio'], isNull);
    expect(f.parametros(91)['p_operacao'], op);
    expect(f.parametros(91)['p_transacao'], isNull);
    final t = FiltroAuditoria.porTransacao('9223372036854775807');
    expect(t.parametros(91)['p_transacao'], '9223372036854775807');
    expect(t.parametros(91)['p_operacao'], isNull);
  });

  test('Identificadores bigint são tratados como texto exato', () {
    expect(codigoAuditoria('9223372036854775807'), '9223372036854775807');
    expect(() => codigoAuditoria('9223372036854775808'), throwsFormatException);
    expect(() => codigoAuditoria('0'), throwsFormatException);
    expect(() => codigoAuditoria(2937), throwsFormatException);
    expect(() => filtro().parametros(91, limite: 101), throwsFormatException);
  });

  test('Evento identifica responsável atual ou UUID histórico', () {
    final e = EventoAuditoria.fromJson(evento(), 91);
    expect(e.responsavel({uid: 'Richard'}), 'Richard');
    expect(e.responsavel({}), 'Usuário $uid');
    expect(e.acao, AcaoAuditoria.alteracao);
    expect(e.camposVisiveis, ['nm_privado', 'sn_ativo', 'tp_perfil']);
    expect(e.resumoChave, 'cd_usuario: $uid');
  });

  test('Origem de banco não inventa um usuário', () {
    final e = EventoAuditoria.fromJson(
      evento()
        ..['cd_usuario'] = null
        ..['tp_origem'] = 'BANCO'
        ..['nm_role_bd'] = 'postgres',
      91,
    );
    expect(e.responsavel({uid: 'Richard'}), 'Banco • postgres');
    expect(e.usuario, isNull);
  });

  test(
    'Nulo, zero, falso, texto vazio, ausência e lado inaplicável são distintos',
    () {
      final mapa = <String, Object?>{
        'nulo': null,
        'zero': 0,
        'falso': false,
        'vazio': '',
      };
      expect(valorAuditoria(mapa, 'nulo'), 'Nulo');
      expect(valorAuditoria(mapa, 'zero'), '0');
      expect(valorAuditoria(mapa, 'falso'), 'Não');
      expect(valorAuditoria(mapa, 'vazio'), 'Texto vazio');
      expect(valorAuditoria(mapa, 'privado'), 'Não registrado');
      expect(valorAuditoria(null, 'nulo'), 'Não se aplica');
    },
  );

  test('Inclusão com estado anterior não aplicável e exclusão sem depois', () {
    final i = EventoAuditoria.fromJson(
      evento()
        ..['tp_acao'] = 'INSERT'
        ..['js_antes'] = null
        ..['ar_campos_alterados'] = <String>[],
      91,
    );
    expect(i.antes, isNull);
    expect(i.camposVisiveis, ['sn_ativo', 'tp_perfil']);
    final d = EventoAuditoria.fromJson(
      evento()
        ..['tp_acao'] = 'DELETE'
        ..['js_depois'] = null
        ..['ar_campos_alterados'] = <String>[],
      91,
    );
    expect(d.depois, isNull);
  });

  test('Rejeita evento de outra empresa e chave anterior divergente', () {
    expect(() => EventoAuditoria.fromJson(evento(), 92), throwsFormatException);
    final j = evento()
      ..['js_chave_anterior'] = <String, Object?>{'cd_empresa': '92'};
    expect(() => EventoAuditoria.fromJson(j, 91), throwsFormatException);
  });

  test('Rejeita origem, ação ou lado da alteração inconsistentes', () {
    expect(
      () => EventoAuditoria.fromJson(evento()..['tp_acao'] = 'SELECT', 91),
      throwsFormatException,
    );
    expect(
      () => EventoAuditoria.fromJson(evento()..['tp_origem'] = 'BANCO', 91),
      throwsFormatException,
    );
    expect(
      () => EventoAuditoria.fromJson(evento()..['js_antes'] = null, 91),
      throwsFormatException,
    );
  });

  test('Página vazia não possui próximo cursor', () {
    final p = PaginaAuditoria.ler(resposta([]), 91);
    expect(p.eventos, isEmpty);
    expect(p.proximo, isNull);
    expect(p.grupos, isEmpty);
  });

  test('Página cheia com próxima usa o último código sem perder precisão', () {
    final p = PaginaAuditoria.ler(
      resposta([
        evento(codigo: '9223372036854775807'),
        evento(codigo: '9223372036854775806'),
      ], mais: true),
      91,
      limite: 2,
    );
    expect(p.proximo, '9223372036854775806');
    expect(p.temMais, isTrue);
  });

  test(
    'Página rejeita duplicação, ordem invertida e retorno além do cursor',
    () {
      expect(
        () => PaginaAuditoria.ler(resposta([evento(), evento()]), 91),
        throwsFormatException,
      );
      expect(
        () => PaginaAuditoria.ler(
          resposta([evento(codigo: '2936'), evento()]),
          91,
        ),
        throwsFormatException,
      );
      expect(
        () => PaginaAuditoria.ler(resposta([evento()]), 91, antes: '2937'),
        throwsFormatException,
      );
      expect(
        () => PaginaAuditoria.ler(resposta([], mais: true), 91),
        throwsFormatException,
      );
    },
  );

  test('Agrupamento usa operação ou transação sem duplicar linhas', () {
    final p = PaginaAuditoria.ler(
      resposta([
        evento(codigo: '2939', operacao: op),
        evento(codigo: '2938', transacao: '1234'),
        evento(codigo: '2937', operacao: op),
        evento(codigo: '2936', transacao: '1234'),
      ]),
      91,
    );
    expect(p.grupos.keys.toList(), ['op:$op', 'tx:1234']);
    expect(p.grupos['op:$op']!.map((e) => e.codigo).toList(), ['2939', '2937']);
    expect(p.grupos['tx:1234']!.length, 2);
  });

  testWidgets('Linha responsiva abre detalhe por botão e não oferece editar', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var aberto = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LinhaEventoAuditoria(
            evento: EventoAuditoria.fromJson(evento(), 91),
            nomes: const {uid: 'Richard'},
            onDetalhes: () => aberto = true,
          ),
        ),
      ),
    );
    expect(find.text('Alteração • Usuários e permissões'), findsOneWidget);
    await tester.tap(find.byTooltip('Ver detalhes do evento 2937'));
    expect(aberto, isTrue);
    expect(find.text('Editar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Detalhes mostram valores anteriores, posteriores e não registrados',
    (tester) async {
      final e = EventoAuditoria.fromJson(evento(operacao: op), 91);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => DetalheEventoAuditoria(
                    evento: e,
                    nomes: const {uid: 'Richard'},
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Evento #2937'), findsOneWidget);
      expect(find.text('CONSULTA'), findsOneWidget);
      expect(find.text('OPERADOR'), findsOneWidget);
      expect(find.text('Não registrado'), findsNWidgets(2));
      expect(find.text('Eventos da operação'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
