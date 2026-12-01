import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import '../utils.dart';

/// Formulário para o motorista pedir o registo de um veículo.
/// O pedido fica PENDENTE até a ANATA aprovar; depois o veículo é atribuído automaticamente ao motorista.
/// Devolve `true` (Navigator.pop) se o pedido foi enviado.
class PedidoVeiculoScreen extends StatefulWidget {
  /// Matrícula do veículo que o motorista conduz agora (para avisar que será substituído). Opcional.
  final String? veiculoActual;
  const PedidoVeiculoScreen({super.key, this.veiculoActual});

  @override
  State<PedidoVeiculoScreen> createState() => _PedidoVeiculoScreenState();
}

class _PedidoVeiculoScreenState extends State<PedidoVeiculoScreen> {
  final _form = GlobalKey<FormState>();
  final _matricula = TextEditingController();
  final _marca = TextEditingController();
  final _modelo = TextEditingController();
  final _cor = TextEditingController();
  final _ano = TextEditingController();
  final _lotacao = TextEditingController();
  final _licenca = TextEditingController();
  final _licencaValidade = TextEditingController(); // dd/MM/yyyy (só leitura; abre o calendário)

  DateTime? _validade;
  bool _aEnviar = false;

  @override
  void dispose() {
    for (final c in [_matricula, _marca, _modelo, _cor, _ano, _lotacao, _licenca, _licencaValidade]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _escolherValidade() async {
    final hoje = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _validade ?? hoje.add(const Duration(days: 365)),
      firstDate: hoje,
      lastDate: DateTime(hoje.year + 15),
      helpText: 'Validade da licença',
    );
    if (d != null) {
      setState(() {
        _validade = d;
        _licencaValidade.text = DateFormat('dd/MM/yyyy').format(d);
      });
    }
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;

    setState(() => _aEnviar = true);
    try {
      await ApiService.instance.criarPedidoVeiculo(
        matricula: _matricula.text.trim().toUpperCase(),
        marca: _marca.text.trim(),
        modelo: _modelo.text.trim(),
        lotacaoMaxima: int.parse(_lotacao.text.trim()),
        cor: _cor.text.trim(),
        ano: _ano.text.trim().isEmpty ? null : int.parse(_ano.text.trim()),
        numeroLicenca: _licenca.text.trim(),
        licencaValidade: _validade == null ? null : DateFormat('yyyy-MM-dd').format(_validade!),
      );
      if (!mounted) return;
      snack(context, 'Pedido enviado. Aguarde a aprovação da ANATA.');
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
      appBar: AppBar(title: const Text('Registar veículo')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              color: cs.primaryContainer.withValues(alpha: 0.35),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.hourglass_top, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'O pedido fica pendente até a ANATA aprovar. '
                        'Quando for aprovado, o veículo é-lhe atribuído automaticamente.'
                        '${widget.veiculoActual != null ? '\n\nAtenção: o veículo ${widget.veiculoActual} deixa de estar associado a si quando o novo for aprovado.' : ''}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _matricula,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Matrícula',
                helperText: 'Ex.: LD-12-34-AB',
                prefixIcon: Icon(Icons.pin_outlined),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Indique a matrícula';
                if (t.length < 4) return 'Matrícula demasiado curta';
                if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9 \-]*$').hasMatch(t)) {
                  return 'Use só letras, números, espaços e hífens';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _marca,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Marca',
                prefixIcon: Icon(Icons.directions_car_outlined),
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Indique a marca' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _modelo,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Modelo',
                prefixIcon: Icon(Icons.local_taxi_outlined),
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Indique o modelo' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _lotacao,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Lotação máxima (passageiros)',
                helperText: 'Só esse número de pessoas pode pagar em cada viagem (app + dinheiro).',
                helperMaxLines: 2,
                prefixIcon: Icon(Icons.groups_outlined),
              ),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null) return 'Indique um número';
                if (n < 1 || n > 60) return 'Entre 1 e 60 passageiros';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cor,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Cor (opcional)',
                prefixIcon: Icon(Icons.palette_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ano,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Ano (opcional)',
                prefixIcon: Icon(Icons.calendar_today_outlined),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                final n = int.tryParse(t);
                if (n == null || n < 1980 || n > DateTime.now().year + 1) return 'Ano inválido';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _licenca,
              decoration: const InputDecoration(
                labelText: 'Nº da licença (opcional)',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _licencaValidade,
              readOnly: true,
              onTap: _escolherValidade,
              decoration: InputDecoration(
                labelText: 'Validade da licença (opcional)',
                prefixIcon: const Icon(Icons.event_outlined),
                suffixIcon: _validade == null
                    ? null
                    : IconButton(
                        tooltip: 'Limpar',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                          _validade = null;
                          _licencaValidade.clear();
                        }),
                      ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _aEnviar ? null : _enviar,
              child: _aEnviar
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Enviar pedido'),
            ),
          ],
        ),
      ),
    );
  }
}
