import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'services/api_service.dart';

String erroTexto(Object e) => e is ApiException ? e.mensagem : 'Ocorreu um erro inesperado.';

void snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

String dinheiro(String? valor, String? moeda) => '${valor ?? '-'} ${moeda ?? ''}'.trim();

String dataHora(DateTime? d) => d == null ? '-' : DateFormat('dd/MM/yyyy HH:mm').format(d);

/// Igual à API: 9 dígitos, remove espaços, símbolos e o prefixo +244 / 00244.
String normalizarTelefone(String v) {
  var d = v.replaceAll(RegExp(r'\D+'), '');
  if (d.startsWith('00244') && d.length == 14) {
    d = d.substring(5);
  } else if (d.startsWith('244') && d.length == 12) {
    d = d.substring(3);
  }
  return d;
}

bool telefoneValido(String v) => RegExp(r'^\d{9}$').hasMatch(normalizarTelefone(v));

/// Mínimo 8 caracteres com letras e números (mesma regra da API).
bool passwordValida(String v) =>
    v.length >= 8 && RegExp(r'[A-Za-z]').hasMatch(v) && RegExp(r'\d').hasMatch(v);

const _metodos = {
  'multicaixa_express': 'Multicaixa Express',
  'unitel_money': 'Unitel Money',
  'referencia': 'Referência',
  'dinheiro': 'Dinheiro',
};
String metodoNome(String c) => _metodos[c] ?? c;

const _estados = {
  'pendente': 'Pendente',
  'confirmado': 'Confirmado',
  'falhado': 'Falhado',
  'expirado': 'Expirado',
  'reembolsado': 'Reembolsado',
};
String estadoNome(String e) => _estados[e] ?? e;

Color estadoCor(String e) {
  switch (e) {
    case 'confirmado':
      return Colors.green;
    case 'pendente':
      return Colors.orange;
    case 'falhado':
      return Colors.red;
    case 'reembolsado':
      return Colors.blue;
    default:
      return Colors.grey;
  }
}

IconData estadoIcone(String e) {
  switch (e) {
    case 'confirmado':
      return Icons.check_circle;
    case 'pendente':
      return Icons.hourglass_top;
    case 'falhado':
      return Icons.cancel;
    case 'reembolsado':
      return Icons.undo;
    default:
      return Icons.timer_off;
  }
}
