import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import 'motorista_utils.dart';
import 'pedido_veiculo_screen.dart';

/// "O meu veículo": veículo atribuído + pedidos de registo (pendentes até o admin aprovar).
class VeiculoScreen extends StatefulWidget {
  const VeiculoScreen({super.key});

  @override
  State<VeiculoScreen> createState() => _VeiculoScreenState();
}

class _VeiculoScreenState extends State<VeiculoScreen> {
  final _api = ApiService.instance;

  VeiculoMotorista? _veiculo;
  List<PedidoVeiculo> _pedidos = [];
  bool _aCarregar = true;
  bool _aAgir = false;
  String? _erro;

  bool get _temPendente => _pedidos.any((p) => p.pendente);

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({bool silencioso = false}) async {
    if (!silencioso) {
      setState(() {
        _aCarregar = true;
        _erro = null;
      });
    }
    try {
      final v = await _api.meuVeiculo();
      final p = await _api.meusPedidosVeiculo();
      if (!mounted) return;
      setState(() {
        _veiculo = v;
        _pedidos = p;
      });
    } catch (e) {
      if (!mounted) return;
      if (silencioso) {
        snack(context, erroTexto(e));
      } else {
        setState(() => _erro = erroTexto(e));
      }
    } finally {
      if (mounted && !silencioso) setState(() => _aCarregar = false);
    }
  }

  Future<void> _novoPedido() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PedidoVeiculoScreen(veiculoActual: _veiculo?.matricula)),
    );
    if (ok == true) _carregar(silencioso: true);
  }

  Future<void> _cancelar(PedidoVeiculo p) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancelar pedido?'),
        content: Text('O pedido do veículo ${p.matricula} deixa de aguardar aprovação.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancelar pedido')),
        ],
      ),
    );
    if (confirmar != true) return;

    setState(() => _aAgir = true);
    try {
      await _api.cancelarPedidoVeiculo(p.id);
      if (!mounted) return;
      snack(context, 'Pedido cancelado.');
      await _carregar(silencioso: true);
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    } finally {
      if (mounted) setState(() => _aAgir = false);
    }
  }

  (String, Color, IconData) _estado(String e) {
    switch (e) {
      case 'pendente':
        return ('Pendente de aprovação', Colors.orange, Icons.hourglass_top);
      case 'aprovado':
        return ('Aprovado', Colors.green, Icons.check_circle);
      case 'rejeitado':
        return ('Rejeitado', Colors.red, Icons.cancel);
      default:
        return ('Cancelado', Colors.grey, Icons.block);
    }
  }

  Widget _cartaoVeiculo(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final v = _veiculo;

    if (v == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(Icons.no_crash_outlined, size: 44, color: cs.onSurfaceVariant),
              const SizedBox(height: 8),
              Text(
                'Ainda não tem nenhum veículo associado.',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Registe o seu veículo. Depois de a ANATA aprovar, fica logo associado a si.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_taxi, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    v.matricula,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                EtiquetaEstado(v.estado, v.estado == 'activo' ? Colors.green : Colors.orange),
              ],
            ),
            const Divider(height: 20),
            LinhaValor('Veículo', [v.marca, v.modelo, v.cor].where((e) => e != null && e.isNotEmpty).join(' ')),
            if (v.lotacaoMaxima != null) LinhaValor('Lotação máxima', '${v.lotacaoMaxima} passageiros'),
            if (v.licencaValidade != null) LinhaValor('Licença válida até', v.licencaValidade!),
            if (v.desde != null) LinhaValor('Associado desde', v.desde!),
          ],
        ),
      ),
    );
  }

  Widget _cartaoPedido(BuildContext context, PedidoVeiculo p) {
    final cs = Theme.of(context).colorScheme;
    final (texto, cor, icone) = _estado(p.estado);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icone, color: cor, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(p.descricao, style: const TextStyle(fontWeight: FontWeight.bold))),
                EtiquetaEstado(texto, cor),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Lotação ${p.lotacaoMaxima} • pedido em ${dataCurta(p.criadoEm)}',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            if (p.estado == 'aprovado')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Aprovado em ${dataCurta(p.decididoEm)}. O veículo ficou associado a si.',
                  style: const TextStyle(color: Colors.green),
                ),
              ),
            if (p.estado == 'rejeitado' && (p.motivoDecisao ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Motivo: ${p.motivoDecisao}', style: TextStyle(color: cs.error)),
              ),
            if (p.pendente) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _aAgir ? null : () => _cancelar(p),
                  icon: const Icon(Icons.close),
                  label: const Text('Cancelar pedido'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('O meu veículo')),
      body: _aCarregar
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? ErroComRetry(mensagem: _erro!, onRetry: _carregar)
              : RefreshIndicator(
                  onRefresh: () => _carregar(silencioso: true),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _cartaoVeiculo(context),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: (_temPendente || _aAgir) ? null : _novoPedido,
                        icon: const Icon(Icons.add),
                        label: Text(_veiculo == null ? 'Registar veículo' : 'Registar outro veículo'),
                      ),
                      if (_temPendente)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Já tem um pedido à espera de aprovação. Cancele-o para fazer outro.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                          ),
                        ),
                      if (_pedidos.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          'Pedidos de registo',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        for (final p in _pedidos) _cartaoPedido(context, p),
                      ],
                    ],
                  ),
                ),
    );
  }
}
