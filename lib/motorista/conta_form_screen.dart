import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../utils.dart';

/// Criar ou editar uma conta de recebimento. Devolve `true` se guardou.
class ContaFormScreen extends StatefulWidget {
  final ContaRecebimento? conta;
  const ContaFormScreen({super.key, this.conta});

  @override
  State<ContaFormScreen> createState() => _ContaFormScreenState();
}

class _ContaFormScreenState extends State<ContaFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _gateway = TextEditingController(text: widget.conta?.gateway ?? 'simulador');
  late final _ref = TextEditingController(text: widget.conta?.merchantRef ?? '');
  late final _telefone = TextEditingController(text: widget.conta?.telefone ?? '');
  late final _iban = TextEditingController(text: widget.conta?.iban ?? '');
  bool _principal = false;
  bool _aEnviar = false;

  bool get _edicao => widget.conta != null;

  @override
  void dispose() {
    for (final c in [_gateway, _ref, _telefone, _iban]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;

    final tel = _telefone.text.trim().isEmpty ? null : normalizarTelefone(_telefone.text);
    final ref = _ref.text.trim();
    final iban = _iban.text.replaceAll(' ', '').trim();

    // A API exige pelo menos um destino de recebimento.
    if (ref.isEmpty && tel == null && iban.isEmpty) {
      snack(context, 'Indique a referência do comerciante, o telefone ou o IBAN.');
      return;
    }

    setState(() => _aEnviar = true);
    try {
      final api = ApiService.instance;
      if (_edicao) {
        await api.actualizarConta(
          widget.conta!.id,
          gateway: _gateway.text.trim().toLowerCase(),
          merchantRef: ref,
          telefone: tel,
          iban: iban,
        );
      } else {
        await api.criarConta(
          gateway: _gateway.text.trim().toLowerCase(),
          merchantRef: ref,
          telefone: tel,
          iban: iban,
          principal: _principal,
        );
      }
      if (!mounted) return;
      snack(context, _edicao ? 'Conta actualizada. Aguarda nova verificação.' : 'Conta registada. Aguarda verificação.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _aEnviar = false);
        snack(context, erroTexto(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(_edicao ? 'Editar conta' : 'Nova conta de recebimento')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _gateway,
              decoration: const InputDecoration(
                labelText: 'Gateway',
                helperText: 'Letras minúsculas, números e _ (ex.: simulador)',
                prefixIcon: Icon(Icons.hub_outlined),
              ),
              validator: (v) => RegExp(r'^[a-zA-Z0-9_]+$').hasMatch((v ?? '').trim())
                  ? null
                  : 'Use só letras, números e _',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ref,
              decoration: const InputDecoration(
                labelText: 'Referência do comerciante (opcional)',
                prefixIcon: Icon(Icons.tag),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _telefone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telefone de recebimento (opcional)',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                return t.isEmpty || telefoneValido(t) ? null : 'Telefone inválido (9 dígitos)';
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _iban,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'IBAN (opcional)',
                helperText: 'AO + 23 dígitos',
                prefixIcon: Icon(Icons.account_balance_outlined),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tem de indicar pelo menos um: referência, telefone ou IBAN.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            if (!_edicao) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tornar conta principal'),
                subtitle: const Text('A primeira conta é sempre a principal.'),
                value: _principal,
                onChanged: (v) => setState(() => _principal = v),
              ),
            ],
            if (_edicao) ...[
              const SizedBox(height: 8),
              Text(
                'Ao alterar os dados, a conta volta a ficar "por verificar".',
                style: TextStyle(color: cs.error, fontSize: 12),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _aEnviar ? null : _guardar,
              child: _aEnviar
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
