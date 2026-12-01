import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import 'motorista_utils.dart';

/// Detalhe de uma viagem (totais e todos os pagamentos).
class ViagemDetalheScreen extends StatefulWidget {
  final int id;
  const ViagemDetalheScreen({super.key, required this.id});

  @override
  State<ViagemDetalheScreen> createState() => _ViagemDetalheScreenState();
}

class _ViagemDetalheScreenState extends State<ViagemDetalheScreen> {
  DetalheViagem? _d;
  bool _aCarregar = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _aCarregar = true;
      _erro = null;
    });
    try {
      final d = await ApiService.instance.detalheViagem(widget.id);
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _erro = erroTexto(e));
    } finally {
      if (mounted) setState(() => _aCarregar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final d = _d;

    return Scaffold(
      appBar: AppBar(title: Text('Viagem #${widget.id}')),
      body: _aCarregar
          ? const Center(child: CircularProgressIndicator())
          : (_erro != null || d == null)
              ? ErroComRetry(mensagem: _erro ?? 'Sem dados.', onRetry: _carregar)
              : RefreshIndicator(
                  onRefresh: _carregar,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      d.viagem.rotaNome,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  EtiquetaEstado(
                                    viagemEstadoNome(d.viagem.estado),
                                    viagemEstadoCor(d.viagem.estado),
                                  ),
                                ],
                              ),
                              Text(
                                '${d.viagem.origem ?? '?'} → ${d.viagem.destino ?? '?'}',
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                              const Divider(height: 20),
                              LinhaValor('Início', dataHora(d.viagem.iniciadaEm)),
                              LinhaValor('Fim', dataHora(d.viagem.terminadaEm)),
                              LinhaValor('Tarifa', dinheiro(d.viagem.tarifaValor, d.viagem.moeda)),
                              if (d.viagem.matricula != null) LinhaValor('Veículo', d.viagem.matricula!),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        color: cs.primaryContainer.withValues(alpha: 0.35),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Total arrecadado', style: Theme.of(context).textTheme.labelLarge),
                              Text(
                                dinheiro(d.viagem.totais.totalGeral, d.viagem.totais.moeda),
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: cs.primary,
                                    ),
                              ),
                              Text('${d.viagem.totais.passageirosTotal} passageiros'),
                              const Divider(height: 20),
                              LinhaValor(
                                'Pela app (${d.viagem.totais.passageirosApp})',
                                dinheiro(d.viagem.totais.totalApp, d.viagem.totais.moeda),
                              ),
                              LinhaValor(
                                'Em dinheiro (${d.viagem.totais.passageirosDinheiro})',
                                dinheiro(d.viagem.totais.totalDinheiro, d.viagem.totais.moeda),
                              ),
                              if (d.viagem.totais.pagamentosPendentes > 0)
                                LinhaValor('Pendentes', '${d.viagem.totais.pagamentosPendentes}'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Pagamentos pela app (${d.pagamentos.length})',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (d.pagamentos.isEmpty)
                        const Card(child: ListTile(title: Text('Sem pagamentos pela app.')))
                      else
                        for (final p in d.pagamentos)
                          Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: estadoCor(p.estado).withValues(alpha: 0.14),
                                child: Icon(estadoIcone(p.estado), color: estadoCor(p.estado)),
                              ),
                              title: Text(
                                dinheiro(p.valor, p.moeda),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${metodoNome(p.metodo)} • ${estadoNome(p.estado)}\n'
                                '${dataHora(p.pagoEm ?? p.criadoEm)}'
                                '${p.telefonePagador != null ? '\nPagador: ${p.telefonePagador}' : ''}',
                              ),
                              isThreeLine: true,
                            ),
                          ),
                    ],
                  ),
                ),
    );
  }
}
