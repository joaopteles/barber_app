import 'package:flutter_test/flutter_test.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/agendamento/domain/agenda.dart';

void main() {
  // Segunda-feira, 5 de janeiro de 2026.
  final segunda = DateTime(2026, 1, 5);
  final barbeiro = Barbeiro(
    id: 'bar1',
    barbeariaId: 'b1',
    nome: 'Zé',
    jornada: {
      1: [(9 * 60, 12 * 60)],
    },
  );
  const corte = Servico(
    id: 's1',
    barbeariaId: 'b1',
    nome: 'Corte',
    duracaoMinutos: 30,
    preco: 35,
  );

  test('gera slots dentro da jornada respeitando a duração', () {
    final livres = horariosLivres(
      barbeiro: barbeiro,
      servico: corte,
      dia: segunda,
      agendamentos: const [],
      agora: DateTime(2026, 1, 4),
    );
    expect(livres.first, DateTime(2026, 1, 5, 9));
    expect(livres.last, DateTime(2026, 1, 5, 11, 30));
  });

  test('não oferece horário que conflita com agendamento confirmado', () {
    final ocupado = Agendamento(
      id: 'ag1',
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Carlos',
      inicio: DateTime(2026, 1, 5, 10),
      fim: DateTime(2026, 1, 5, 10, 30),
    );
    final livres = horariosLivres(
      barbeiro: barbeiro,
      servico: corte,
      dia: segunda,
      agendamentos: [ocupado],
      agora: DateTime(2026, 1, 4),
    );
    expect(livres.contains(DateTime(2026, 1, 5, 10)), isFalse);
    expect(livres.contains(DateTime(2026, 1, 5, 9, 40)), isFalse);
    expect(livres.contains(DateTime(2026, 1, 5, 10, 30)), isTrue);
  });

  test('dia sem jornada (domingo) não tem horários', () {
    final domingo = DateTime(2026, 1, 4);
    final livres = horariosLivres(
      barbeiro: barbeiro,
      servico: corte,
      dia: domingo,
      agendamentos: const [],
      agora: DateTime(2026, 1, 1),
    );
    expect(livres, isEmpty);
  });

  test('cancelamento respeita a antecedência configurada', () {
    const barbearia = Barbearia(
      id: 'b1',
      nome: 'Barbearia do Zé',
      bairro: 'Centro',
      cidade: 'Juatuba',
      antecedenciaCancelamentoHoras: 2,
    );
    final ag = Agendamento(
      id: 'ag1',
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Carlos',
      inicio: DateTime(2026, 1, 5, 14),
      fim: DateTime(2026, 1, 5, 14, 30),
    );
    expect(
      podeCancelar(
        agendamento: ag,
        barbearia: barbearia,
        agora: DateTime(2026, 1, 5, 11),
      ),
      isTrue,
    );
    expect(
      podeCancelar(
        agendamento: ag,
        barbearia: barbearia,
        agora: DateTime(2026, 1, 5, 13),
      ),
      isFalse,
    );
  });

  test('agendamento manual ocupa o horário e cancelar libera', () {
    final repo = RepositorioSeed();
    final barbeiroSeed = repo.barbeiros('b1').first;
    final servicoSeed = repo.servicos('b1').first;
    // Próxima segunda, 9h: dentro da jornada padrão, sem seed.
    var dia = DateTime.now().add(const Duration(days: 1));
    while (dia.weekday != DateTime.monday) {
      dia = dia.add(const Duration(days: 1));
    }
    final inicio = DateTime(dia.year, dia.month, dia.day, 9);
    List<DateTime> livres() => horariosLivres(
          barbeiro: barbeiroSeed,
          servico: servicoSeed,
          dia: dia,
          agendamentos: repo.agendamentos('b1'),
        );
    expect(livres(), contains(inicio));

    final manual = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: barbeiroSeed.id,
      servicoId: servicoSeed.id,
      clienteNome: 'Cliente Balcão',
      clienteTelefone: '(31) 99999-0000',
      inicio: inicio,
      duracaoMinutos: servicoSeed.duracaoMinutos,
      manual: true,
    );
    expect(manual.manual, isTrue);
    expect(livres(), isNot(contains(inicio)));
    // Conflito parcial também some dos livres do cliente.
    expect(
      livres(),
      isNot(contains(inicio.add(const Duration(minutes: 10)))),
    );

    repo.cancelarAgendamento(manual.id);
    expect(livres(), contains(inicio));
  });

  test('manual no passado: aceito sem conflito, bloqueado com conflito',
      () {
    // Agora é 11h da segunda: 9h já passou.
    final agora = DateTime(2026, 1, 5, 11);
    List<DateTime> livresCliente(List<Agendamento> ags) => horariosLivres(
          barbeiro: barbeiro,
          servico: corte,
          dia: segunda,
          agendamentos: ags,
          agora: agora,
        );
    List<DateTime> livresManual(List<Agendamento> ags) => horariosLivres(
          barbeiro: barbeiro,
          servico: corte,
          dia: segunda,
          agendamentos: ags,
          agora: agora,
          permitirPassado: true,
        );

    // Cliente continua sem ver passado; manual vê desde o início
    // da jornada.
    expect(livresCliente(const []).first, DateTime(2026, 1, 5, 11, 10));
    expect(livresManual(const []).first, DateTime(2026, 1, 5, 9));
    expect(livresManual(const []), contains(DateTime(2026, 1, 5, 9, 30)));

    // Conflito no passado bloqueia igual: ocupado 9h30–10h tira
    // os inícios que sobrepõem, mantém os vizinhos livres.
    final ocupado = Agendamento(
      id: 'ag-passado',
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Já atendido',
      inicio: DateTime(2026, 1, 5, 9, 30),
      fim: DateTime(2026, 1, 5, 10),
      manual: true,
    );
    final livres = livresManual([ocupado]);
    expect(livres, contains(DateTime(2026, 1, 5, 9)));
    expect(livres, isNot(contains(DateTime(2026, 1, 5, 9, 10))));
    expect(livres, isNot(contains(DateTime(2026, 1, 5, 9, 30))));
    expect(livres, isNot(contains(DateTime(2026, 1, 5, 9, 50))));
    expect(livres, contains(DateTime(2026, 1, 5, 10)));
  });

  test('preço da assinatura sobe por barbeiro adicional', () {
    expect(precoAssinatura(totalBarbeiros: 1), closeTo(39.90, 0.001));
    expect(precoAssinatura(totalBarbeiros: 3), closeTo(69.70, 0.001));
  });
}
