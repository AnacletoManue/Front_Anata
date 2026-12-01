import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comprovativo.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_state.dart';
import '../utils.dart';
import 'estado_pagamento_screen.dart';
import 'login_prompt.dart';

/// Histórico de pagamentos do passageiro registado (com resumo por estado e filtro).
class HistoricoTab extends StatefulWidget {
  const HistoricoTab({super.key});

  @override
  State<HistoricoTab> createState() => _HistoricoTabState();
}

class _HistoricoTabState extends State<HistoricoTab> {
  final _scroll = ScrollController();
  final List<Pagamento> _itens = [];
  Map<String, ResumoEstado> _resumo = {};
  int _pagina = 0;
  bool _temMais = true;
  bool _aCarregar = false;
  String? _erro;
  String? _estado;
  final Set<String> _aDescarregar = {};   // ids de pagamentos cujo PDF está a ser preparado

  static const _estados = ['pendente', 'confirmado', 'falhado', 'expirado', 'reembolsado'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _carregar();
    });
    if (context.read<AuthState>().autenticado) _carregar(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _carregar({bool reset = false}) async {
    if (_aCarregar) return;
    if (!reset && !_temMais) return;

    setState(() {
      _aCarregar = true;
      _erro = null;
      if (reset) {
        _itens.clear();
        _pagina = 0;
        _temMais = true;
      }
    });

    try {
      final r = await ApiService.instance.meusPagamentos(estado: _estado, pagina: _pagina + 1);
      if (!mounted) return;
      setState(() {
        _itens.addAll(r.pagina.itens);
        _resumo = r.resumo;
        _pagina = r.pagina.paginaActual;
        _temMais = r.pagina.temMais;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = erroTexto(e));
    } finally {
      if (mounted) setState(() => _aCarregar = false);
    }
  }

  Future<void> _descarregar(Pagamento p) async {
    setState(() => _aDescarregar.add(p.id));
    await baixarComprovativo(context, p);
    if (mounted) setState(() => _aDescarregar.remove(p.id));
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthState>().autenticado) {
      return const LoginPrompt(
        texto: 'Entre na sua conta para ver o histórico dos seus pagamentos.\n'
            '(Pagamentos feitos sem conta não ficam guardados aqui.)',
      );
    }

    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
        if (_resumo.isNotEmpty)
          SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Todos'),
                    selected: _estado == null,
                    onSelected: (_) {
                      _estado = null;
                      _carregar(reset: true);
                    },
                  ),
                ),
                for (final e in _estados)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${estadoNome(e)} (${_resumo[e]?.quantidade ?? 0})'),
                      selected: _estado == e,
                      onSelected: (_) {
                        _estado = e;
                        _carregar(reset: true);
                      },
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _carregar(reset: true),
            child: _itens.isEmpty && !_aCarregar
                ? ListView(
                    children: [
                      const SizedBox(height: 80),
                      Icon(Icons.receipt_long_outlined, size: 48, color: cs.onSurfaceVariant),
                      const SizedBox(height: 8),
                      Center(child: Text(_erro ?? 'Ainda não tem pagamentos.')),
                    ],
                  )
                : ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                    itemCount: _itens.length + (_aCarregar ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      if (i >= _itens.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final p = _itens[i];
                      final cor = estadoCor(p.estado);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cor.withValues(alpha: 0.14),
                            child: Icon(estadoIcone(p.estado), color: cor),
                          ),
                          title: Text(
                            p.rota ?? 'Viagem ${p.viagemId ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${metodoNome(p.metodo)} • ${estadoNome(p.estado)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                dinheiro(p.valor, p.moeda),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              if (temComprovativo(p))
                                _aDescarregar.contains(p.id)
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      )
                                    : IconButton(
                                        tooltip: 'Descarregar comprovativo',
                                        icon: const Icon(Icons.picture_as_pdf_outlined),
                                        onPressed: () => _descarregar(p),
                                      ),
                            ],
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => EstadoPagamentoScreen(pagamento: p)),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}