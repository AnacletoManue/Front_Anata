import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';
import 'conta_form_screen.dart';
import 'motorista_utils.dart';

/// Contas onde o motorista recebe os pagamentos. A verificação é feita pela ANATA.
class ContasTab extends StatefulWidget {
  const ContasTab({super.key});

  @override
  State<ContasTab> createState() => _ContasTabState();
}

class _ContasTabState extends State<ContasTab> {
  List<ContaRecebimento> _contas = [];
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
      final l = await ApiService.instance.minhasContas();
      if (mounted) setState(() => _contas = l);
    } catch (e) {
      if (mounted) setState(() => _erro = erroTexto(e));
    } finally {
      if (mounted) setState(() => _aCarregar = false);
    }
  }

  Future<void> _abrirForm([ContaRecebimento? conta]) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ContaFormScreen(conta: conta)),
    );
    if (ok == true) _carregar();
  }

  Future<void> _principal(ContaRecebimento c) async {
    try {
      await ApiService.instance.tornarContaPrincipal(c.id);
      if (!mounted) return;
      snack(context, 'Conta principal actualizada.');
      _carregar();
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    }
  }

  Future<void> _apagar(ContaRecebimento c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Apagar conta?'),
        content: const Text('Contas que já receberam pagamentos não podem ser apagadas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apagar')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ApiService.instance.apagarConta(c.id);
      if (!mounted) return;
      snack(context, 'Conta removida.');
      _carregar();
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_aCarregar) return const Center(child: CircularProgressIndicator());
    if (_erro != null) return ErroComRetry(mensagem: _erro!, onRetry: _carregar);

    final cs = Theme.of(context).colorScheme;
    final temPrincipalVerificada = _contas.any((c) => c.principal && c.verificada);

    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: (temPrincipalVerificada ? Colors.green : Colors.orange).withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    temPrincipalVerificada ? Icons.check_circle : Icons.info_outline,
                    color: temPrincipalVerificada ? Colors.green : Colors.orange,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      temPrincipalVerificada
                          ? 'Tem uma conta principal verificada: pode receber pagamentos por QR.'
                          : 'Para receber pagamentos por QR precisa de uma conta principal verificada pela ANATA.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () => _abrirForm(),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar conta'),
          ),
          const SizedBox(height: 12),
          if (_contas.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 48, color: cs.onSurfaceVariant),
                  const SizedBox(height: 8),
                  const Text('Ainda não registou nenhuma conta.'),
                ],
              ),
            )
          else
            for (final c in _contas)
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.gateway,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (c.principal) EtiquetaEstado('Principal', cs.primary),
                                EtiquetaEstado(
                                  c.verificada ? 'Verificada' : 'Por verificar',
                                  c.verificada ? Colors.green : Colors.orange,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (c.merchantRef != null) Text('Referência: ${c.merchantRef}'),
                            if (c.telefone != null) Text('Telefone: ${c.telefone}'),
                            if (c.iban != null) Text('IBAN: ${c.iban}'),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'editar') _abrirForm(c);
                          if (v == 'principal') _principal(c);
                          if (v == 'apagar') _apagar(c);
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'editar', child: Text('Editar')),
                          if (!c.principal)
                            const PopupMenuItem(value: 'principal', child: Text('Tornar principal')),
                          const PopupMenuItem(value: 'apagar', child: Text('Apagar')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
