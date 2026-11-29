import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';
import 'confirmar_pagamento_screen.dart';
import 'scan_qr_screen.dart';

/// Ponto de partida do pagamento: ler o QR do táxi (ou colar o código à mão).
class PagarTab extends StatefulWidget {
  const PagarTab({super.key});

  @override
  State<PagarTab> createState() => _PagarTabState();
}

class _PagarTabState extends State<PagarTab> {
  final _codigo = TextEditingController();
  bool _aValidar = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    final lido = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScanQrScreen()),
    );
    if (lido != null && mounted) _validar(lido);
  }

  Future<void> _validar(String codigo) async {
    codigo = codigo.trim();
    if (codigo.isEmpty) {
      snack(context, 'Introduza ou leia um código QR.');
      return;
    }

    setState(() => _aValidar = true);
    try {
      final r = await ApiService.instance.validarQr(codigo);
      if (!mounted) return;

      if (!r.valido || !r.autorizado || r.viagem == null) {
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text(r.valido ? 'Não é possível pagar' : 'QR inválido'),
            content: Text(r.message ?? 'Não foi possível validar este QR Code.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
            ],
          ),
        );
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ConfirmarPagamentoScreen(codigoQr: codigo, qr: r)),
      );
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    } finally {
      if (mounted) setState(() => _aValidar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const AnataLogo(size: 76),
                const SizedBox(height: 14),
                Text(
                  'Pague a sua viagem de táxi',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Leia o QR Code no táxi de forma rápida e segura. Não precisa de ter conta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _aValidar ? null : _ler,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Ler QR Code'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Código manual (emulador ou câmara indisponível)',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _codigo,
                textInputAction: TextInputAction.done,
                onSubmitted: _aValidar ? null : _validar,
                decoration: InputDecoration(
                  labelText: 'Código do QR',
                  prefixIcon: const Icon(Icons.tag),
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _codigo,
                    builder: (_, val, __) => val.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: _codigo.clear,
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.tonal(
              onPressed: _aValidar ? null : () => _validar(_codigo.text),
              child: _aValidar
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Validar'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Card(
          color: cs.secondaryContainer.withValues(alpha: 0.45),
          child: const ListTile(
            leading: Icon(Icons.payments_outlined),
            title: Text('Prefere pagar em dinheiro?'),
            subtitle: Text('Combine e pague directamente ao motorista.'),
          ),
        ),
      ],
    );
  }
}