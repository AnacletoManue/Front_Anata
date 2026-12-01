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
  final String? estadoAprovacao;
  final String? numeroAssociado;
  final String? cartaNumero;
  final String? cartaCategoria;
  final String? cartaValidade;

  Utilizador({
    required this.id,
    required this.nome,
    this.email,
    required this.telefone,
    required this.tipo,
    required this.estado,
    this.telefonePagamento,
    this.foto,
    this.estadoAprovacao,
    this.numeroAssociado,
    this.cartaNumero,
    this.cartaCategoria,
    this.cartaValidade,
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
      estadoAprovacao: _sn(p['estado_aprovacao']),
      numeroAssociado: _sn(p['numero_associado']),
      cartaNumero: _sn(p['carta_numero']),
      cartaCategoria: _sn(p['carta_categoria']),
      cartaValidade: _sn(p['carta_validade']),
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
  final int? tarifaId;
  final List<Paragem> paragens;

  Rota({
    required this.id,
    required this.nome,
    this.distanciaKm,
    this.origem,
    this.destino,
    this.valor,
    this.moeda,
    this.tarifaId,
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
      tarifaId: (t['id'] as num?)?.toInt(),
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
  final String? gateway;
  final String? telefonePagador;
  final DateTime? criadoEm;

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
    this.gateway,
    this.telefonePagador,
    this.criadoEm,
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
        gateway: _sn(j['gateway']),
        telefonePagador: _sn(j['telefone_pagador']),
        criadoEm: _dt(j['criado_em']),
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
  final String? codigo; // qr_invalido | sem_viagem_aberta | taxi_indisponivel | pagamentos_indisponiveis | lotacao_esgotada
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


/* ====================================================================== */
/* MOTORISTA                                                              */
/* ====================================================================== */

class TotaisViagem {
  final int passageirosApp;
  final String totalApp;
  final int passageirosDinheiro;
  final String totalDinheiro;
  final int passageirosTotal;
  final String totalGeral;
  final int pagamentosPendentes;
  final int lotacao; // lugares do veículo (0 = desconhecido)
  final int lugaresLivres; // lotação - (app confirmados + em curso + dinheiro)
  final String moeda;

  TotaisViagem({
    this.passageirosApp = 0,
    this.totalApp = '0.00',
    this.passageirosDinheiro = 0,
    this.totalDinheiro = '0.00',
    this.passageirosTotal = 0,
    this.totalGeral = '0.00',
    this.pagamentosPendentes = 0,
    this.lotacao = 0,
    this.lugaresLivres = 0,
    this.moeda = 'AOA',
  });

  factory TotaisViagem.fromJson(Map<String, dynamic> j) => TotaisViagem(
        passageirosApp: (j['passageiros_app'] as num?)?.toInt() ?? 0,
        totalApp: _sn(j['total_app']) ?? '0.00',
        passageirosDinheiro: (j['passageiros_dinheiro'] as num?)?.toInt() ?? 0,
        totalDinheiro: _sn(j['total_dinheiro']) ?? '0.00',
        passageirosTotal: (j['passageiros_total'] as num?)?.toInt() ?? 0,
        totalGeral: _sn(j['total_geral']) ?? '0.00',
        pagamentosPendentes: (j['pagamentos_pendentes'] as num?)?.toInt() ?? 0,
        lotacao: (j['lotacao'] as num?)?.toInt() ?? 0,
        lugaresLivres: (j['lugares_livres'] as num?)?.toInt() ?? 0,
        moeda: _sn(j['moeda']) ?? 'AOA',
      );
}

class ViagemMotorista {
  final int id;
  final String estado; // aberta | concluida | cancelada
  final DateTime? iniciadaEm;
  final DateTime? terminadaEm;
  final int rotaId;
  final String rotaNome;
  final String? origem;
  final String? destino;
  final String? matricula;
  final int? tarifaId;
  final String? tarifaValor;
  final String? moeda;
  final TotaisViagem totais;

  ViagemMotorista({
    required this.id,
    required this.estado,
    this.iniciadaEm,
    this.terminadaEm,
    required this.rotaId,
    required this.rotaNome,
    this.origem,
    this.destino,
    this.matricula,
    this.tarifaId,
    this.tarifaValor,
    this.moeda,
    required this.totais,
  });

  bool get aberta => estado == 'aberta';

  factory ViagemMotorista.fromJson(Map<String, dynamic> j) {
    final r = _m(j['rota']);
    final v = _m(j['veiculo']);
    final t = _m(j['tarifa']);
    return ViagemMotorista(
      id: (j['id'] as num).toInt(),
      estado: _s(j['estado']),
      iniciadaEm: _dt(j['iniciada_em']),
      terminadaEm: _dt(j['terminada_em']),
      rotaId: (r['id'] as num?)?.toInt() ?? 0,
      rotaNome: _sn(r['nome']) ?? 'Rota ${_s(r['id'])}',
      origem: _sn(r['origem']),
      destino: _sn(r['destino']),
      matricula: _sn(v['matricula']),
      tarifaId: (t['id'] as num?)?.toInt(),
      tarifaValor: _sn(t['valor']),
      moeda: _sn(t['moeda']),
      totais: TotaisViagem.fromJson(_m(j['totais'])),
    );
  }
}

class ResumoViagens {
  final int viagens;
  final int passageirosTotal;
  final String totalApp;
  final String totalDinheiro;
  final String totalGeral;
  final String moeda;

  ResumoViagens({
    this.viagens = 0,
    this.passageirosTotal = 0,
    this.totalApp = '0.00',
    this.totalDinheiro = '0.00',
    this.totalGeral = '0.00',
    this.moeda = 'AOA',
  });

  factory ResumoViagens.fromJson(Map<String, dynamic> j) => ResumoViagens(
        viagens: (j['viagens'] as num?)?.toInt() ?? 0,
        passageirosTotal: (j['passageiros_total'] as num?)?.toInt() ?? 0,
        totalApp: _sn(j['total_app']) ?? '0.00',
        totalDinheiro: _sn(j['total_dinheiro']) ?? '0.00',
        totalGeral: _sn(j['total_geral']) ?? '0.00',
        moeda: _sn(j['moeda']) ?? 'AOA',
      );
}

class ListaViagens {
  final ResumoViagens resumo;
  final PageResult<ViagemMotorista> pagina;
  ListaViagens(this.resumo, this.pagina);
}

class DetalheViagem {
  final ViagemMotorista viagem;
  final List<Pagamento> pagamentos;
  DetalheViagem(this.viagem, this.pagamentos);
}

/// Resposta de encerrar / cancelar / definir dinheiro.
class AccaoViagem {
  final String message;
  final ViagemMotorista viagem;
  AccaoViagem(this.message, this.viagem);
}

class MotivoQr {
  final String codigo;
  final String message;
  MotivoQr(this.codigo, this.message);
}

class ResultadoIniciar {
  final ViagemMotorista viagem;
  final bool pagamentosActivos;
  final List<MotivoQr> motivos;
  ResultadoIniciar(this.viagem, this.pagamentosActivos, this.motivos);

  factory ResultadoIniciar.fromJson(Map<String, dynamic> j) {
    final q = _m(j['pagamentos_por_qr']);
    return ResultadoIniciar(
      ViagemMotorista.fromJson(_m(j['viagem'])),
      q['activos'] == true,
      _l(q['motivos']).map((e) => MotivoQr(_s(e['codigo']), _s(e['message']))).toList(),
    );
  }
}

class VeiculoMotorista {
  final int id;
  final String matricula;
  final String? marca;
  final String? modelo;
  final String? cor;
  final int? lotacaoMaxima;
  final String estado;
  final String? licencaValidade;
  final String? desde;
  final String? qrCodigo; // ex.: ANATA:HcM6f5K44SIjiHJTIgcYwSvyTmTjlzKT5Gg4LGuv8HymGRYw

  VeiculoMotorista({
    required this.id,
    required this.matricula,
    this.marca,
    this.modelo,
    this.cor,
    this.lotacaoMaxima,
    required this.estado,
    this.licencaValidade,
    this.desde,
    this.qrCodigo,
  });

  String get descricao {
    final partes = [marca, modelo, cor].where((e) => e != null && e.isNotEmpty).join(' ');
    return partes.isEmpty ? matricula : '$matricula - $partes';
  }

  factory VeiculoMotorista.fromJson(Map<String, dynamic> j) => VeiculoMotorista(
        id: (j['id'] as num).toInt(),
        matricula: _s(j['matricula']),
        marca: _sn(j['marca']),
        modelo: _sn(j['modelo']),
        cor: _sn(j['cor']),
        lotacaoMaxima: (j['lotacao_maxima'] as num?)?.toInt(),
        estado: _s(j['estado']),
        licencaValidade: _sn(j['licenca_validade']),
        desde: _sn(j['desde']),
        qrCodigo: _sn(j['qr_codigo']),
      );
}

/// Pedido de registo de veículo feito pelo motorista (fica pendente até o admin decidir).
class PedidoVeiculo {
  final int id;
  final String estado; // pendente | aprovado | rejeitado | cancelado
  final String matricula;
  final String? marca;
  final String? modelo;
  final String? cor;
  final int? ano;
  final int lotacaoMaxima;
  final String? numeroLicenca;
  final String? licencaValidade;
  final String? motivoDecisao;
  final DateTime? criadoEm;
  final DateTime? decididoEm;

  PedidoVeiculo({
    required this.id,
    required this.estado,
    required this.matricula,
    this.marca,
    this.modelo,
    this.cor,
    this.ano,
    required this.lotacaoMaxima,
    this.numeroLicenca,
    this.licencaValidade,
    this.motivoDecisao,
    this.criadoEm,
    this.decididoEm,
  });

  bool get pendente => estado == 'pendente';

  String get descricao {
    final partes = [marca, modelo, cor].where((e) => e != null && e.isNotEmpty).join(' ');
    return partes.isEmpty ? matricula : '$matricula - $partes';
  }

  factory PedidoVeiculo.fromJson(Map<String, dynamic> j) => PedidoVeiculo(
        id: (j['id'] as num).toInt(),
        estado: _s(j['estado']),
        matricula: _s(j['matricula']),
        marca: _sn(j['marca']),
        modelo: _sn(j['modelo']),
        cor: _sn(j['cor']),
        ano: (j['ano'] as num?)?.toInt(),
        lotacaoMaxima: (j['lotacao_maxima'] as num?)?.toInt() ?? 0,
        numeroLicenca: _sn(j['numero_licenca']),
        licencaValidade: _sn(j['licenca_validade']),
        motivoDecisao: _sn(j['motivo_decisao']),
        criadoEm: _dt(j['criado_em']),
        decididoEm: _dt(j['decidido_em']),
      );
}

class ContaRecebimento {
  final int id;
  final String gateway;
  final String? merchantRef;
  final String? telefone;
  final String? iban;
  final bool temCredenciais;
  final bool verificada;
  final bool principal;

  ContaRecebimento({
    required this.id,
    required this.gateway,
    this.merchantRef,
    this.telefone,
    this.iban,
    this.temCredenciais = false,
    this.verificada = false,
    this.principal = false,
  });

  factory ContaRecebimento.fromJson(Map<String, dynamic> j) => ContaRecebimento(
        id: (j['id'] as num).toInt(),
        gateway: _s(j['gateway']),
        merchantRef: _sn(j['merchant_ref']),
        telefone: _sn(j['telefone_recebimento']),
        iban: _sn(j['iban']),
        temCredenciais: j['tem_credenciais'] == true,
        verificada: j['verificada'] == true,
        principal: j['principal'] == true,
      );
}