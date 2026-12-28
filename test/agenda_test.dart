import 'package:flutter_test/flutter_test.dart';
import 'package:navalha/data/models.dart';
import 'package:navalha/features/agendamento/domain/agenda.dart';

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

  test('preço da assinatura sobe por barbeiro adicional', () {
    expect(precoAssinatura(totalBarbeiros: 1), closeTo(39.90, 0.001));
    expect(precoAssinatura(totalBarbeiros: 3), closeTo(69.70, 0.001));
  });
}
