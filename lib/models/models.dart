String _s(dynamic v) => v?.toString() ?? '';
String? _sn(dynamic v) => v?.toString();
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
Map<String, dynamic> _m(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) =>
    v is List ? v.map((e) => _m(e)).toList() : <Map<String, dynamic>>[];

/* ---------------------------- Utilizador ---------------------------- */

class Utilizador {
  final int id;
  final String nome;
  final String? email;
  final String telefone;
  final String tipo;
  final String estado;
  final String? telefonePagamento;
  final String? foto;

  Utilizador({
    required this.id,
    required this.nome,
    this.email,
    required this.telefone,
    required this.tipo,
    required this.estado,
    this.telefonePagamento,
    this.foto,
  });

  factory Utilizador.fromJson(Map<String, dynamic> j) {
    final p = _m(j['perfil']);
    return Utilizador(
      id: (j['id'] as num).toInt(),
      nome: _s(j['nome']),
      email: _sn(j['email']),
      telefone: _s(j['telefone']),
      tipo: _s(j['tipo']),
      estado: _s(j['estado']),
      telefonePagamento: _sn(p['telefone_pagamento']),
      foto: _sn(p['foto']),
    );
  }
}

class Sessao {
  final String token;
  final Map<String, dynamic> userJson;
  Sessao(this.token, this.userJson);
}

/* ------------------------------ Rotas ------------------------------ */

class Paragem {
  final int id;
  final String nome;
  final String? municipio;
  final int? ordem;

  Paragem({required this.id, required this.nome, this.municipio, this.ordem});

  factory Paragem.fromJson(Map<String, dynamic> j) => Paragem(
        id: (j['id'] as num?)?.toInt() ?? 0,
        nome: _s(j['nome']),
        municipio: _sn(j['municipio']),
        ordem: (j['ordem'] as num?)?.toInt(),
      );
}

class Rota {
  final int id;
  final String nome;
  final String? distanciaKm;
  final Paragem? origem;
  final Paragem? destino;
  final String? valor;
  final String? moeda;
  final List<Paragem> paragens;

  Rota({
    required this.id,
    required this.nome,
    this.distanciaKm,
    this.origem,
    this.destino,
    this.valor,
    this.moeda,
    this.paragens = const [],
  });

  factory Rota.fromJson(Map<String, dynamic> j) {
    final t = _m(j['tarifa_vigente']);
    return Rota(
      id: (j['id'] as num).toInt(),
      nome: _s(j['nome']),
      distanciaKm: _sn(j['distancia_km']),
      origem: j['origem'] is Map ? Paragem.fromJson(_m(j['origem'])) : null,
      destino: j['destino'] is Map ? Paragem.fromJson(_m(j['destino'])) : null,
      valor: _sn(t['valor']),
      moeda: _sn(t['moeda']),
      paragens: _l(j['paragens']).map(Paragem.fromJson).toList(),
    );
  }
}

/* ---------------------------- Pagamentos ---------------------------- */

class Metodo {
  final String codigo;
  final String nome;
  final bool requerTelefone;

  Metodo({required this.codigo, required this.nome, required this.requerTelefone});

  factory Metodo.fromJson(Map<String, dynamic> j) => Metodo(
        codigo: _s(j['codigo']),
        nome: _s(j['nome']),
        requerTelefone: j['requer_telefone'] == true,
      );
}

class Pagamento {
  final String id;
  final String estado;
  final String valor;
  final String moeda;
  final String metodo;
  final String? referencia;
  final String? numeroComprovativo;
  final DateTime? pagoEm;
  final DateTime? expiraEm;
  final int? viagemId;
  final String? rota;

  Pagamento({
    required this.id,
    required this.estado,
    required this.valor,
    required this.moeda,
    required this.metodo,
    this.referencia,
    this.numeroComprovativo,
    this.pagoEm,
    this.expiraEm,
    this.viagemId,
    this.rota,
  });

  bool get pendente => estado == 'pendente';

  factory Pagamento.fromJson(Map<String, dynamic> j) => Pagamento(
        id: _s(j['id']),
        estado: _s(j['estado']),
        valor: _s(j['valor']),
        moeda: _s(j['moeda']),
        metodo: _s(j['metodo']),
        referencia: _sn(j['referencia']),
        numeroComprovativo: _sn(j['numero_comprovativo']),
        pagoEm: _dt(j['pago_em']),
        expiraEm: _dt(j['expira_em']),
        viagemId: (j['viagem_id'] as num?)?.toInt(),
        rota: _sn(j['rota']),
      );
}

class ResumoEstado {
  final int quantidade;
  final String total;
  ResumoEstado(this.quantidade, this.total);
}

class PageResult<T> {
  final List<T> itens;
  final int paginaActual;
  final int ultimaPagina;

  PageResult(this.itens, this.paginaActual, this.ultimaPagina);

  bool get temMais => paginaActual < ultimaPagina;

  factory PageResult.fromJson(Map<String, dynamic> j, T Function(Map<String, dynamic>) fn) =>
      PageResult(
        _l(j['data']).map(fn).toList(),
        (j['current_page'] as num?)?.toInt() ?? 1,
        (j['last_page'] as num?)?.toInt() ?? 1,
      );
}

class MeusPagamentos {
  final Map<String, ResumoEstado> resumo;
  final PageResult<Pagamento> pagina;
  MeusPagamentos(this.resumo, this.pagina);
}

/* ------------------------------- QR -------------------------------- */

class ViagemQr {
  final int id;
  final String rota;
  final String? origem;
  final String? destino;
  final String valor;
  final String moeda;

  ViagemQr({
    required this.id,
    required this.rota,
    this.origem,
    this.destino,
    required this.valor,
    required this.moeda,
  });

  factory ViagemQr.fromJson(Map<String, dynamic> j) => ViagemQr(
        id: (j['id'] as num).toInt(),
        rota: _s(j['rota']),
        origem: _sn(j['origem']),
        destino: _sn(j['destino']),
        valor: _s(j['valor']),
        moeda: _s(j['moeda']),
      );
}

class QrResultado {
  final bool valido;
  final bool autorizado;
  final String? codigo; // qr_invalido | sem_viagem_aberta | taxi_indisponivel | pagamentos_indisponiveis
  final String? message;
  final String? matricula;
  final String? marca;
  final String? modelo;
  final String? cor;
  final String? motorista;
  final List<Metodo> metodos;
  final ViagemQr? viagem;

  QrResultado({
    required this.valido,
    required this.autorizado,
    this.codigo,
    this.message,
    this.matricula,
    this.marca,
    this.modelo,
    this.cor,
    this.motorista,
    this.metodos = const [],
    this.viagem,
  });

  factory QrResultado.invalido(String? msg) =>
      QrResultado(valido: false, autorizado: false, codigo: 'qr_invalido', message: msg);

  String get veiculoTexto {
    final partes = [marca, modelo, cor].where((e) => e != null && e.isNotEmpty).join(' ');
    return [matricula, partes].where((e) => e != null && e.isNotEmpty).join(' - ');
  }

  factory QrResultado.fromJson(Map<String, dynamic> j) {
    final v = _m(j['veiculo']);
    return QrResultado(
      valido: j['valido'] == true,
      autorizado: j['autorizado'] == true,
      codigo: _sn(j['codigo']),
      message: _sn(j['message']),
      matricula: _sn(v['matricula']),
      marca: _sn(v['marca']),
      modelo: _sn(v['modelo']),
      cor: _sn(v['cor']),
      motorista: _sn(_m(j['motorista'])['nome']),
      metodos: _l(j['metodos']).map(Metodo.fromJson).toList(),
      viagem: j['viagem'] is Map ? ViagemQr.fromJson(_m(j['viagem'])) : null,
    );
  }
}

/* --------------------------- Notificações --------------------------- */

class Notificacao {
  final String id;
  final String? tipo;
  final String titulo;
  final String mensagem;
  final bool lida;
  final DateTime? criadaEm;

  Notificacao({
    required this.id,
    this.tipo,
    required this.titulo,
    required this.mensagem,
    required this.lida,
    this.criadaEm,
  });

  Notificacao comoLida() => Notificacao(
        id: id,
        tipo: tipo,
        titulo: titulo,
        mensagem: mensagem,
        lida: true,
        criadaEm: criadaEm,
      );

  factory Notificacao.fromJson(Map<String, dynamic> j) => Notificacao(
        id: _s(j['id']),
        tipo: _sn(j['tipo']),
        titulo: _s(j['titulo']),
        mensagem: _s(j['mensagem']),
        lida: j['lida'] == true,
        criadaEm: _dt(j['criada_em']),
      );
}

class ListaNotificacoes {
  final int naoLidas;
  final PageResult<Notificacao> pagina;
  ListaNotificacoes(this.naoLidas, this.pagina);
}
