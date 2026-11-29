import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_state.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';
import 'estado_pagamento_screen.dart';

/// Mostra a viagem (táxi, rota, valor), deixa escolher o método e envia o pagamento.
class ConfirmarPagamentoScreen extends StatefulWidget {
  final String codigoQr;
  final QrResultado qr;

  const ConfirmarPagamentoScreen({super.key, required this.codigoQr, required this.qr});

  @override
  State<ConfirmarPagamentoScreen> createState() => _ConfirmarPagamentoScreenState();
}

class _ConfirmarPagamentoScreenState extends State<ConfirmarPagamentoScreen> {
  final _telefone = TextEditingController();
  Metodo? _metodo;
  bool _aEnviar = false;

  // Chave de idempotência: se a rede falhar a meio e o utilizador tentar de novo, a API não cobra duas vezes.
  String _chave = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    if (widget.qr.metodos.length == 1) _metodo = widget.qr.metodos.first;
    final u = context.read<AuthState>().user;
    final tel = u?.telefonePagamento ?? u?.telefone;
    if (tel != null) _telefone.text = tel;
  }

  @override
  void dispose() {
    _telefone.dispose();
    super.dispose();
  }

  Future<void> _pagar() async {
    final m = _metodo;
    final viagem = widget.qr.viagem;
    if (m == null || viagem == null) {
      snack(context, 'Escolha um método de pagamento.');
      return;
    }
    if (m.requerTelefone && !telefoneValido(_telefone.text)) {
      snack(context, 'Indique um número de telefone válido (9 dígitos).');
      return;
    }

    setState(() => _aEnviar = true);
    try {
      final p = await ApiService.instance.criarPagamento(
        codigoQr: widget.codigoQr,
        viagemId: viagem.id,
        metodo: m.codigo,
        telefonePagador: m.requerTelefone ? normalizarTelefone(_telefone.text) : null,
        idempotencyKey: _chave,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => EstadoPagamentoScreen(pagamento: p)),
      );
    } catch (e) {
      // A API respondeu com erro: o pedido seguinte é novo (nova chave).
      // Falha de rede (statusCode 0): mantém a chave, para não cobrar duas vezes.
      if (e is ApiException && !e.semLigacao) _chave = const Uuid().v4();
      if (mounted) {
        setState(() => _aEnviar = false);
        snack(context, erroTexto(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final qr = widget.qr;
    final v = qr.viagem!;
    final cs = Theme.of(context).colorScheme;
    final valorFormatado = dinheiro(v.valor, v.moeda);

    return Scaffold(
      appBar: AppBar(title: const Text('Confirmar pagamento')),
      body: ListView(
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
                      const AnataLogo(size: 46, withShadow: false),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              qr.veiculoTexto,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            if (qr.motorista != null)
                              Text(
                                'Motorista: ${qr.motorista}',
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Text('Rota: ${v.rota}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (v.origem != null || v.destino != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${v.origem ?? '?'}  →  ${v.destino ?? '?'}',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total a pagar', style: TextStyle(color: cs.onSurfaceVariant)),
                        Text(
                          valorFormatado,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Método de pagamento',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (final m in qr.metodos) ...[
            Builder(builder: (_) {
              final selecionado = _metodo?.codigo == m.codigo;
              return Card(
                color: selecionado ? cs.primaryContainer.withValues(alpha: 0.35) : null,
                child: ListTile(
                  leading: Icon(
                    selecionado ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selecionado ? cs.primary : cs.onSurfaceVariant,
                  ),
                  title: Text(
                    m.nome,
                    style: TextStyle(fontWeight: selecionado ? FontWeight.bold : FontWeight.normal),
                  ),
                  onTap: _aEnviar ? null : () => setState(() => _metodo = m),
                ),
              );
            }),
          ],
          if (_metodo?.requerTelefone ?? false) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _telefone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.phone_android),
                labelText: 'Telefone com a carteira (9 dígitos)',
                helperText: 'Vai receber o pedido de confirmação neste número.',
              ),
            ),
          ],
          if (_metodo?.codigo == 'referencia')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                child: const ListTile(
                  leading: Icon(Icons.receipt_outlined),
                  subtitle: Text('Vai receber uma referência para pagar num multibanco ou no seu banco.'),
                ),
              ),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _aEnviar ? null : _pagar,
            child: _aEnviar
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text('Pagar $valorFormatado'),
          ),
        ],
      ),
    );
  }
}