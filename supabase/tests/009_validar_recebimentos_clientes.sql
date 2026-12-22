/* MINHA REVENDA - Validacao estrutural 009. Somente leitura. */
SELECT (SELECT count(*) FROM pg_tables WHERE schemaname='revenda') AS qt_tabelas,
    (SELECT count(*) FROM pg_tables WHERE schemaname='revenda' AND rowsecurity) AS qt_tabelas_rls,
    (SELECT count(*) FROM pg_policies WHERE schemaname='revenda') AS qt_politicas,
    (SELECT count(*) FROM pg_views WHERE schemaname='revenda') AS qt_views,
    round(pg_database_size(current_database())/1024.0/1024.0,2) AS tamanho_mb;
-- Esperado: 45 tabelas, 45 RLS, 65 politicas, 19 views.
SELECT tablename,rowsecurity AS sn_rls FROM pg_tables WHERE schemaname='revenda'
    AND tablename IN ('recebimento_cliente','recebimento_cliente_item','recebimento_forma','recebimento_liquidacao',
                      'recebimento_estorno','recebimento_estorno_item','recebimento_correcao') ORDER BY tablename;
SELECT r.rolname,t.tablename,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'SELECT') AS sn_select,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'INSERT') AS sn_insert,
    has_any_column_privilege(r.rolname,format('revenda.%I',t.tablename),'UPDATE') AS sn_update,
    has_table_privilege(r.rolname,format('revenda.%I',t.tablename),'DELETE') AS sn_delete
FROM pg_roles r CROSS JOIN pg_tables t WHERE t.schemaname='revenda' AND r.rolname IN ('anon','authenticated','service_role')
AND t.tablename IN ('recebimento_cliente','recebimento_cliente_item','recebimento_forma','recebimento_liquidacao',
                    'recebimento_estorno','recebimento_estorno_item','recebimento_correcao') ORDER BY 1,2;
SELECT n.nspname AS schema,p.proname AS funcao,p.prosecdef AS sn_security_definer,p.proconfig,
    has_function_privilege('anon',p.oid,'EXECUTE') AS sn_anon,
    has_function_privilege('authenticated',p.oid,'EXECUTE') AS sn_authenticated,
    has_function_privilege('service_role',p.oid,'EXECUTE') AS sn_service_role
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE (n.nspname='revenda' AND p.proname IN ('fn_registrar_recebimento_cliente','fn_liquidar_recebimento_cliente',
    'fn_estornar_recebimento_cliente','fn_corrigir_recebimento_cliente','fn_registrar_venda_com_recebimento','fn_registrar_venda_financeira','fn_cancelar_venda'))
OR (n.nspname='revenda_privado' AND p.proname IN ('fn_isolamento_receber_009','fn_liquidar_recebimento_009',
    'fn_registrar_venda_financeira_009','fn_cancelar_venda_financeira_008')) ORDER BY 1,2;
SELECT c.relname,c.reloptions FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='revenda' AND c.relname IN ('vw_recebimento_forma_liquidacao','vw_recebimento_cliente_resumo',
    'vw_conta_receber_saldo','vw_venda_financeiro','vw_cliente_credito') ORDER BY c.relname;
-- Conciliacao: as cinco consultas seguintes devem retornar zero linhas.
SELECT r.cd_empresa,r.cd_recebimento,r.vl_recebido FROM revenda.recebimento_cliente r
WHERE r.vl_baixa<>(SELECT coalesce(sum(i.vl_baixa),0) FROM revenda.recebimento_cliente_item i WHERE i.cd_empresa=r.cd_empresa AND i.cd_recebimento=r.cd_recebimento)
OR r.vl_acrescimo<>(SELECT coalesce(sum(i.vl_acrescimo),0) FROM revenda.recebimento_cliente_item i WHERE i.cd_empresa=r.cd_empresa AND i.cd_recebimento=r.cd_recebimento)
OR r.vl_desconto<>(SELECT coalesce(sum(i.vl_desconto),0) FROM revenda.recebimento_cliente_item i WHERE i.cd_empresa=r.cd_empresa AND i.cd_recebimento=r.cd_recebimento)
OR r.vl_recebido<>(SELECT coalesce(sum(f.vl_recebido),0) FROM revenda.recebimento_forma f WHERE f.cd_empresa=r.cd_empresa AND f.cd_recebimento=r.cd_recebimento);
SELECT l.cd_empresa,l.cd_recebimento_liquidacao,l.vl_liquido,m.vl_movimento
FROM revenda.recebimento_liquidacao l JOIN revenda.recebimento_forma f ON f.cd_empresa=l.cd_empresa AND f.cd_recebimento_forma=l.cd_recebimento_forma
JOIN revenda.caixa_movimento m ON m.cd_empresa=l.cd_empresa AND m.cd_caixa_movimento=l.cd_caixa_movimento
WHERE m.vl_movimento<>l.vl_liquido OR m.tp_movimento<>'RECEBIMENTO_CLIENTE'
    OR m.cd_conta_financeira<>f.cd_conta_financeira OR m.cd_forma_pagamento IS DISTINCT FROM f.cd_forma_pagamento OR m.dt_movimento<>l.dt_liquidacao;
SELECT m.cd_empresa,m.cd_caixa_movimento FROM revenda.caixa_movimento m
WHERE m.tp_movimento='RECEBIMENTO_CLIENTE' AND NOT EXISTS(SELECT 1 FROM revenda.recebimento_liquidacao l
    WHERE l.cd_empresa=m.cd_empresa AND l.cd_caixa_movimento=m.cd_caixa_movimento);
SELECT e.cd_empresa,e.cd_recebimento_estorno,l.cd_recebimento_liquidacao FROM revenda.recebimento_estorno e
JOIN revenda.recebimento_forma f ON f.cd_empresa=e.cd_empresa AND f.cd_recebimento=e.cd_recebimento
JOIN revenda.recebimento_liquidacao l ON l.cd_empresa=f.cd_empresa AND l.cd_recebimento_forma=f.cd_recebimento_forma
LEFT JOIN revenda.recebimento_estorno_item i ON i.cd_empresa=e.cd_empresa AND i.cd_recebimento_estorno=e.cd_recebimento_estorno
    AND i.cd_recebimento_liquidacao=l.cd_recebimento_liquidacao
LEFT JOIN revenda.caixa_movimento m ON m.cd_empresa=i.cd_empresa AND m.cd_caixa_movimento=i.cd_caixa_movimento
WHERE m.cd_caixa_movimento IS NULL OR m.tp_movimento<>'ESTORNO' OR m.vl_movimento<>-l.vl_liquido
    OR m.cd_movimento_origem IS DISTINCT FROM l.cd_caixa_movimento;
SELECT * FROM revenda.vw_conta_receber_saldo WHERE vl_saldo<0 OR vl_baixado>vl_parcela
    OR (tp_status IN ('QUITADA','CANCELADA','RENEGOCIADA') AND vl_saldo<>0);
SELECT (SELECT count(*) FROM auth.users) AS qt_auth,(SELECT count(*) FROM revenda.empresa) AS qt_empresas,
    (SELECT count(*) FROM revenda.conta_receber) AS qt_titulos,(SELECT count(*) FROM revenda.recebimento_cliente) AS qt_recebimentos,
    (SELECT count(*) FROM revenda.recebimento_cliente_item) AS qt_itens,(SELECT count(*) FROM revenda.recebimento_forma) AS qt_formas,
    (SELECT count(*) FROM revenda.recebimento_liquidacao) AS qt_liquidacoes,(SELECT count(*) FROM revenda.recebimento_estorno) AS qt_estornos,
    (SELECT count(*) FROM revenda.recebimento_estorno_item) AS qt_itens_estorno,(SELECT count(*) FROM revenda.recebimento_correcao) AS qt_correcoes;
