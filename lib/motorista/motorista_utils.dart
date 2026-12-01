import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String viagemEstadoNome(String e) {
  switch (e) {
    case 'aberta':
      return 'Aberta';
    case 'concluida':
      return 'Concluída';
    case 'cancelada':
      return 'Cancelada';
    default:
      return e;
  }
}

Color viagemEstadoCor(String e) {
  switch (e) {
    case 'aberta':
      return Colors.green;
    case 'concluida':
      return Colors.blue;
    default:
      return Colors.grey;
  }
}

IconData viagemEstadoIcone(String e) {
  switch (e) {
    case 'aberta':
      return Icons.directions_car;
    case 'concluida':
      return Icons.flag;
    default:
      return Icons.block;
  }
}

String horaCurta(DateTime? d) => d == null ? '-' : DateFormat('HH:mm').format(d);

String dataCurta(DateTime? d) => d == null ? '-' : DateFormat('dd/MM/yyyy').format(d);

/// Etiqueta pequena e colorida (estado de viagem, "Principal", "Verificada"...).
class EtiquetaEstado extends StatelessWidget {
  final String texto;
  final Color cor;
  const EtiquetaEstado(this.texto, this.cor, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texto,
        style: TextStyle(color: cor, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

/// Linha "rótulo ......... valor".
class LinhaValor extends StatelessWidget {
  final String rotulo;
  final String valor;
  final bool forte;
  const LinhaValor(this.rotulo, this.valor, {super.key, this.forte = false});

  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(fontWeight: forte ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(rotulo, style: estilo)),
          const SizedBox(width: 8),
          Text(valor, style: estilo.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Mensagem de erro com botão "Tentar novamente".
class ErroComRetry extends StatelessWidget {
  final String mensagem;
  final VoidCallback onRetry;
  const ErroComRetry({super.key, required this.mensagem, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(mensagem, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onRetry, child: const Text('Tentar novamente')),
          ],
        ),
      ),
    );
  }
}
