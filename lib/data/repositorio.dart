import 'models.dart';

/// Contrato da camada de dados. Hoje: [RepositorioSeed] em memória.
/// Com os projetos Firebase QA/prod criados, entra a implementação
/// Firestore atrás desta mesma interface (docs/ambientes.md).
abstract class Repositorio {
  List<Barbearia> barbearias();
  List<Barbeiro> barbeiros(String barbeariaId);
  List<Servico> servicos(String barbeariaId);
  List<Agendamento> agendamentos(String barbeariaId);

  Agendamento criarAgendamento({
    required String barbeariaId,
    required String barbeiroId,
    required String servicoId,
    required String clienteNome,
    required DateTime inicio,
    required int duracaoMinutos,
    bool manual = false,
  });

  void cancelarAgendamento(String agendamentoId);
  Barbeiro adicionarBarbeiro(String barbeariaId, String nome);
  Servico salvarServico(Servico servico);
  void atualizarBarbearia(Barbearia barbearia);
}

Map<int, List<(int, int)>> _jornadaPadrao() {
  // Seg a sex 9h-12h e 13h-19h; sábado 8h-16h; domingo fechado.
  return {
    for (var d = 1; d <= 5; d++) d: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
    6: [(8 * 60, 16 * 60)],
  };
}

class RepositorioSeed implements Repositorio {
  RepositorioSeed() {
    final hoje = DateTime.now();
    DateTime em(int dias, int hora, int minuto) => DateTime(
          hoje.year,
          hoje.month,
          hoje.day + dias,
          hora,
          minuto,
        );
    _agendamentos.addAll([
      Agendamento(
        id: 'ag1',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Carlos M.',
        inicio: em(0, 10, 0),
        fim: em(0, 10, 30),
      ),
      Agendamento(
        id: 'ag2',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's3',
        clienteNome: 'Você (demo)',
        inicio: em(1, 14, 0),
        fim: em(1, 14, 50),
      ),
    ]);
  }

  final List<Barbearia> _barbearias = [
    const Barbearia(
      id: 'b1',
      nome: 'Barbearia do Zé',
      bairro: 'Centro',
      cidade: 'Juatuba',
    ),
    const Barbearia(
      id: 'b2',
      nome: 'Studio Navalha de Ouro',
      bairro: 'Satélite',
      cidade: 'Juatuba',
    ),
  ];

  final List<Barbeiro> _barbeiros = [
    Barbeiro(
      id: 'bar1',
      barbeariaId: 'b1',
      nome: 'Zé Carlos',
      papel: Papel.dono,
      jornada: _jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar2',
      barbeariaId: 'b1',
      nome: 'Rafael Souza',
      jornada: _jornadaPadrao(),
    ),
    Barbeiro(
      id: 'bar3',
      barbeariaId: 'b2',
      nome: 'Marina Alves',
      papel: Papel.dono,
      jornada: _jornadaPadrao(),
    ),
  ];

  final List<Servico> _servicos = [
    const Servico(
        id: 's1', barbeariaId: 'b1', nome: 'Corte', duracaoMinutos: 30, preco: 35),
    const Servico(
        id: 's2', barbeariaId: 'b1', nome: 'Barba', duracaoMinutos: 20, preco: 25),
    const Servico(
        id: 's3',
        barbeariaId: 'b1',
        nome: 'Corte + Barba',
        duracaoMinutos: 50,
        preco: 55),
    const Servico(
        id: 's4', barbeariaId: 'b2', nome: 'Corte', duracaoMinutos: 30, preco: 40),
    const Servico(
        id: 's5',
        barbeariaId: 'b2',
        nome: 'Corte + Barba',
        duracaoMinutos: 50,
        preco: 65),
  ];

  final List<Agendamento> _agendamentos = [];
  int _seq = 100;

  @override
  List<Barbearia> barbearias() => List.unmodifiable(_barbearias);

  @override
  List<Barbeiro> barbeiros(String barbeariaId) =>
      _barbeiros.where((b) => b.barbeariaId == barbeariaId).toList();

  @override
  List<Servico> servicos(String barbeariaId) =>
      _servicos.where((s) => s.barbeariaId == barbeariaId).toList();

  @override
  List<Agendamento> agendamentos(String barbeariaId) =>
      _agendamentos.where((a) => a.barbeariaId == barbeariaId).toList()
        ..sort((a, b) => a.inicio.compareTo(b.inicio));

  @override
  Agendamento criarAgendamento({
    required String barbeariaId,
    required String barbeiroId,
    required String servicoId,
    required String clienteNome,
    required DateTime inicio,
    required int duracaoMinutos,
    bool manual = false,
  }) {
    final ag = Agendamento(
      id: 'ag${_seq++}',
      barbeariaId: barbeariaId,
      barbeiroId: barbeiroId,
      servicoId: servicoId,
      clienteNome: clienteNome,
      inicio: inicio,
      fim: inicio.add(Duration(minutes: duracaoMinutos)),
      manual: manual,
    );
    _agendamentos.add(ag);
    return ag;
  }

  @override
  void cancelarAgendamento(String agendamentoId) {
    final i = _agendamentos.indexWhere((a) => a.id == agendamentoId);
    if (i >= 0) {
      _agendamentos[i] =
          _agendamentos[i].copyWith(status: StatusAgendamento.cancelado);
    }
  }

  @override
  Barbeiro adicionarBarbeiro(String barbeariaId, String nome) {
    final b = Barbeiro(
      id: 'bar${_seq++}',
      barbeariaId: barbeariaId,
      nome: nome,
      jornada: _jornadaPadrao(),
    );
    _barbeiros.add(b);
    return b;
  }

  @override
  Servico salvarServico(Servico servico) {
    final i = _servicos.indexWhere((s) => s.id == servico.id);
    if (i >= 0) {
      _servicos[i] = servico;
    } else {
      _servicos.add(servico);
    }
    return servico;
  }

  @override
  void atualizarBarbearia(Barbearia barbearia) {
    final i = _barbearias.indexWhere((b) => b.id == barbearia.id);
    if (i >= 0) _barbearias[i] = barbearia;
  }
}
