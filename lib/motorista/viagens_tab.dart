import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import 'motorista_utils.dart';
import 'viagem_detalhe_screen.dart';

/// Histórico do motorista: separador "Viagens" e separador "Pagamentos".
class ViagensTab extends StatefulWidget {
  const ViagensTab({super.key});

  @override
  State<ViagensTab> createState() => _ViagensTabState();
}

class _ViagensTabState extends State<ViagensTab> {
  int _modo = 0; // 0 = viagens, 1 = pagamentos

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Viagens'), icon: Icon(Icons.route)),
                ButtonSegment(value: 1, label: Text('Pagamentos'), icon: Icon(Icons.payments_outlined)),
              ],
              selected: {_modo},
              onSelectionChanged: (s) => setState(() => _modo = s.first),
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _modo,
            children: const [_ListaViagens(), _ListaPagamentos()],
          ),
        ),
      ],
    );
  }
}

/* ============================== VIAGENS ============================== */

class _ListaViagens extends StatefulWidget {
  const _ListaViagens();

  @override
  State<_ListaViagens> createState() => _ListaViagensState();
}

class _ListaViagensState extends State<_ListaViagens> {
  final _scroll = ScrollController();
  final List<ViagemMotorista> _itens = [];
  ResumoViagens? _resumo;
  int _pagina = 0;
  bool _temMais = true;
  bool _aCarregar = false;
  String? _erro;
  String? _estado;

  static const _estados = ['aberta', 'concluida', 'cancelada'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _carregar();
    });
    _carregar(reset: true);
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
      final r = await ApiService.instance.minhasViagens(estado: _estado, pagina: _pagina + 1);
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = _resumo;

    return Column(
      children: [
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('Todas'),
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
                    label: Text(viagemEstadoNome(e)),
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
        if (r != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Card(
              color: cs.primaryContainer.withValues(alpha: 0.35),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total arrecadado', style: Theme.of(context).textTheme.labelMedium),
                          Text(
                            dinheiro(r.totalGeral, r.moeda),
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: cs.primary,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${r.viagens} viagens'),
                        Text('${r.passageirosTotal} passageiros'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _carregar(reset: true),
            child: _itens.isEmpty && !_aCarregar
                ? ListView(
                    children: [
                      const SizedBox(height: 60),
                      Icon(Icons.route_outlined, size: 48, color: cs.onSurfaceVariant),
                      const SizedBox(height: 8),
                      Center(child: Text(_erro ?? 'Ainda não tem viagens.')),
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
                      final v = _itens[i];
                      final cor = viagemEstadoCor(v.estado);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cor.withValues(alpha: 0.14),
                            child: Icon(viagemEstadoIcone(v.estado), color: cor),
                          ),
                          title: Text(v.rotaNome, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '${dataHora(v.iniciadaEm)}\n'
                            '${viagemEstadoNome(v.estado)} • ${v.totais.passageirosTotal} passageiros',
                          ),
                          isThreeLine: true,
                          trailing: Text(
                            dinheiro(v.totais.totalGeral, v.totais.moeda),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ViagemDetalheScreen(id: v.id)),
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

/* ============================= PAGAMENTOS ============================= */

class _ListaPagamentos extends StatefulWidget {
  const _ListaPagamentos();

  @override
  State<_ListaPagamentos> createState() => _ListaPagamentosState();
}

class _ListaPagamentosState extends State<_ListaPagamentos> {
  final _scroll = ScrollController();
  final List<Pagamento> _itens = [];
  Map<String, ResumoEstado> _resumo = {};
  int _pagina = 0;
  bool _temMais = true;
  bool _aCarregar = false;
  String? _erro;
  String? _estado;

  static const _estados = ['pendente', 'confirmado', 'falhado', 'expirado', 'reembolsado'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _carregar();
    });
    _carregar(reset: true);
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
      final r = await ApiService.instance.pagamentosMotorista(estado: _estado, pagina: _pagina + 1);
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

  void _detalhe(Pagamento p) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(dinheiro(p.valor, p.moeda)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinhaValor('Estado', estadoNome(p.estado)),
            LinhaValor('Método', metodoNome(p.metodo)),
            if (p.telefonePagador != null) LinhaValor('Pagador', p.telefonePagador!),
            if (p.numeroComprovativo != null) LinhaValor('Comprovativo', p.numeroComprovativo!),
            if (p.viagemId != null) LinhaValor('Viagem', '#${p.viagemId}'),
            LinhaValor('Criado', dataHora(p.criadoEm)),
            if (p.pagoEm != null) LinhaValor('Pago', dataHora(p.pagoEm)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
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
        if (_resumo['confirmado'] != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Card(
              color: cs.primaryContainer.withValues(alpha: 0.35),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Expanded(child: Text('Total confirmado')),
                    Text(
                      '${_resumo['confirmado']!.total} AOA',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: cs.primary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _carregar(reset: true),
            child: _itens.isEmpty && !_aCarregar
                ? ListView(
                    children: [
                      const SizedBox(height: 60),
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
                            dinheiro(p.valor, p.moeda),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${metodoNome(p.metodo)} • ${estadoNome(p.estado)}\n'
                            '${dataHora(p.pagoEm ?? p.criadoEm)}',
                          ),
                          isThreeLine: true,
                          onTap: () => _detalhe(p),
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
