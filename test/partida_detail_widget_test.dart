import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/models/inscricao.dart';
import 'package:futebol_racha/models/partida.dart';
import 'package:futebol_racha/providers/auth_provider.dart';
import 'package:futebol_racha/providers/partidas_provider.dart';
import 'package:futebol_racha/repositories/partidas_repository.dart';
import 'package:futebol_racha/screens/partida_detail_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/models/inscricao.dart';
import 'package:futebol_racha/models/partida.dart';
import 'package:futebol_racha/providers/auth_provider.dart';
import 'package:futebol_racha/providers/partidas_provider.dart';
import 'package:futebol_racha/repositories/partidas_repository.dart';
import 'package:futebol_racha/screens/partida_detail_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

class _FakePartidasRepository extends Fake implements PartidasRepository {
  String? lastRemovedId;
  bool? lastPromoverProximo;
  String? lastMensalistaPartidaId;
  String? lastConvidadoNome;

  @override
  Future<void> adminRemoverParticipante({
    required String inscricaoId,
    required bool promoverProximo,
  }) async {
    lastRemovedId = inscricaoId;
    lastPromoverProximo = promoverProximo;
  }

  @override
  Future<void> inscreverMensalista(String partidaId) async {
    lastMensalistaPartidaId = partidaId;
  }

  @override
  Future<void> inscreverConvidado({
    required String partidaId,
    required String nomeConvidado,
  }) async {
    lastConvidadoNome = nomeConvidado;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  final samplePartidaAberta = Partida(
    id: 'partida-1',
    dataHora: DateTime(2026, 12, 12, 20, 0),
    local: 'Arena Society',
    valorAvulso: 25.0,
    limiteVagas: 14,
    limiteConvidadosPorMensalista: 2,
    status: PartidaStatus.aberta,
  );

  final samplePartidaFechada = Partida(
    id: 'partida-1',
    dataHora: DateTime(2026, 12, 12, 20, 0),
    local: 'Arena Society',
    valorAvulso: 25.0,
    limiteVagas: 14,
    limiteConvidadosPorMensalista: 2,
    status: PartidaStatus.fechada,
  );

  final sampleInscricoes = [
    Inscricao(
      id: 'ins-1',
      partidaId: 'partida-1',
      usuarioId: 'user-mensalista',
      nomeParticipante: 'João Mensalista',
      tipo: TipoParticipante.mensalista,
      statusLista: StatusLista.confirmado,
      createdAt: DateTime(2026, 12, 8, 10, 0),
    ),
    Inscricao(
      id: 'ins-2',
      partidaId: 'partida-1',
      usuarioId: null,
      nomeParticipante: 'Pedro Convidado',
      tipo: TipoParticipante.convidado,
      adicionadoPor: 'user-mensalista',
      statusLista: StatusLista.espera,
      createdAt: DateTime(2026, 12, 8, 10, 5),
    ),
  ];

  Widget buildSubject({
    required AppUser user,
    required Partida partida,
    required _FakePartidasRepository repo,
  }) {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        partidasRepositoryProvider.overrideWithValue(repo),
        partidaStreamProvider('partida-1')
            .overrideWith((ref) => Stream.value(partida)),
        inscricoesStreamProvider('partida-1')
            .overrideWith((ref) => Stream.value(sampleInscricoes)),
      ],
      child: const MaterialApp(
        home: PartidaDetailScreen(partidaId: 'partida-1'),
      ),
    );
  }

  testWidgets('mensalista does not see trash icon or admin switch',
      (tester) async {
    final repo = _FakePartidasRepository();
    const mensalista = AppUser(
      id: 'user-mensalista',
      nome: 'João Mensalista',
      role: UserRole.mensalista,
      ativo: true,
    );

    await tester.pumpWidget(
      buildSubject(user: mensalista, partida: samplePartidaAberta, repo: repo),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(find.text('Trava de Lista (Admin)'), findsNothing);
    expect(find.text('1 / 14 Confirmados'), findsOneWidget);
    expect(find.text('Eu Vou'), findsOneWidget);
    expect(find.text('Convidado'), findsOneWidget);
  });

  testWidgets('hides mensalista action buttons when partida is fechada',
      (tester) async {
    final repo = _FakePartidasRepository();
    const mensalista = AppUser(
      id: 'user-mensalista',
      nome: 'João Mensalista',
      role: UserRole.mensalista,
      ativo: true,
    );

    await tester.pumpWidget(
      buildSubject(user: mensalista, partida: samplePartidaFechada, repo: repo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Eu Vou'), findsNothing);
    expect(find.text('Convidado'), findsNothing);
  });

  testWidgets('admin sees trash icon and confirmation dialog options',
      (tester) async {
    final repo = _FakePartidasRepository();
    const admin = AppUser(
      id: 'user-admin',
      nome: 'Admin',
      role: UserRole.admin,
      ativo: true,
    );

    await tester.pumpWidget(
      buildSubject(user: admin, partida: samplePartidaAberta, repo: repo),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trava de Lista (Admin)'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();

    expect(find.text('Remover João Mensalista?'), findsOneWidget);
    expect(
      find.text(
        'Deseja promover automaticamente o primeiro da fila de espera?',
      ),
      findsOneWidget,
    );
    expect(find.text('Remover e Promover'), findsOneWidget);
    expect(find.text('Apenas Remover'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);

    await tester.tap(find.text('Remover e Promover'));
    await tester.pumpAndSettle();

    expect(repo.lastRemovedId, 'ins-1');
    expect(repo.lastPromoverProximo, isTrue);
  });
}
