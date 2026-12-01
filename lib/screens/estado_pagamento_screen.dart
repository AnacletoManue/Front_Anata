import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../comprovativo.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/auth_state.dart';
import '../utils.dart';
import '../widgets/anata_logo.dart';

/// Mostra o estado de um pagamento. Enquanto estiver pendente, consulta a API de 3 em 3 segundos.
class EstadoPagamentoScreen extends StatefulWidget {
  final Pagamento pagamento;
  const EstadoPagamentoScreen({super.key, required this.pagamento});

  @override
  State<EstadoPagamentoScreen> createState() => _EstadoPagamentoScreenState();
}

class _EstadoPagamentoScreenState extends State<EstadoPagamentoScreen> {
  late Pagamento _p = widget.pagamento;
  Timer? _timer;
  bool _aConsultar = false;
  bool _aDescarregar = false;

  @override
  void initState() {
    super.initState();
    _iniciarPolling();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _iniciarPolling() {
    _timer?.cancel();
    if (!_p.pendente) return;
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _consultar());
  }

  Future<void> _consultar() async {
    if (_aConsultar) return;
    _aConsultar = true;
    try {
      final novo = await ApiService.instance.obterPagamento(_p.id);
      if (!mounted) return;
      setState(() => _p = novo);
      if (!novo.pendente) _timer?.cancel();
    } catch (_) {
      // Falha pontual de rede: tenta outra vez no próximo ciclo.
    } finally {
      _aConsultar = false;
    }
  }

  Future<void> _descarregar() async {
    setState(() => _aDescarregar = true);
    await baixarComprovativo(context, _p);
    if (mounted) setState(() => _aDescarregar = false);
  }

  // Só em desenvolvimento, com o gateway "simulador" activo na API.
  Future<void> _simular(String resultado) async {
    try {
      await ApiService.instance.simularPagamento(_p.id, resultado);
      await _consultar();
    } catch (e) {
      if (mounted) snack(context, erroTexto(e));
    }
  }

  String get _texto {
    switch (_p.estado) {
      case 'confirmado':
        return 'Pagamento confirmado. Boa viagem!';
      case 'pendente':
        return _p.metodo == 'referencia'
            ? 'Use a referência abaixo para pagar. Esta página actualiza sozinha.'
            : 'Confirme o pagamento no seu telemóvel. Esta página actualiza sozinha.';
      case 'falhado':
        return 'O pagamento falhou. Pode tentar novamente lendo o QR outra vez.';
      case 'expirado':
        return 'O pagamento expirou. Leia o QR outra vez para tentar de novo.';
      case 'reembolsado':
        return 'Este pagamento foi reembolsado.';
      default:
        return _p.estado;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cor = estadoCor(_p.estado);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pagamento')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const AnataLogo(size: 42, withShadow: false),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(estadoIcone(_p.estado), size: 36, color: cor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    estadoNome(_p.estado),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: cor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _texto,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  if (_p.pendente) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _linha('Valor', dinheiro(_p.valor, _p.moeda)),
                _linha('Método', metodoNome(_p.metodo)),
                if (_p.referencia != null) _linha('Referência', _p.referencia!, copiavel: true),
                if (_p.numeroComprovativo != null) _linha('Comprovativo', _p.numeroComprovativo!),
                if (_p.pagoEm != null) _linha('Pago em', dataHora(_p.pagoEm)),
                if (_p.expiraEm != null) _linha('Expira em', dataHora(_p.expiraEm)),
              ],
            ),
          ),
          // Comprovativo em PDF: só para passageiros com conta (a API exige o token).
          if (temComprovativo(_p) && context.watch<AuthState>().autenticado) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _aDescarregar ? null : _descarregar,
              icon: _aDescarregar
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.picture_as_pdf_outlined),
              label: Text(_aDescarregar ? 'A preparar o PDF...' : 'Descarregar comprovativo'),
            ),
          ],
          if (kDebugMode && _p.pendente) ...[
            const SizedBox(height: 16),
            Card(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    const Text('Simulador (só em debug)', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => _simular('aprovar'),
                          child: const Text('Aprovar'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: () => _simular('recusar'),
                          child: const Text('Recusar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
            icon: const Icon(Icons.home_outlined),
            label: const Text('Voltar ao início'),
          ),
        ],
      ),
    );
  }

  Widget _linha(String k, String v, {bool copiavel = false}) => ListTile(
        dense: true,
        title: Text(k),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (copiavel) ...[
              const SizedBox(width: 6),
              const Icon(Icons.copy, size: 16),
            ],
          ],
        ),
        onTap: copiavel
            ? () {
                Clipboard.setData(ClipboardData(text: v));
                snack(context, 'Copiado.');
              }
            : null,
      );
}