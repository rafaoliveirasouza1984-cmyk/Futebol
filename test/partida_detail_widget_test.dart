import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/models/app_user.dart';
import 'package:futebol_racha/models/football_group.dart';
import 'package:futebol_racha/models/inscricao.dart';
import 'package:futebol_racha/models/partida.dart';
import 'package:futebol_racha/models/player_statistics.dart';
import 'package:futebol_racha/providers/auth_provider.dart';
import 'package:futebol_racha/providers/groups_provider.dart';
import 'package:futebol_racha/providers/partidas_provider.dart';
import 'package:futebol_racha/repositories/partidas_repository.dart';
import 'package:futebol_racha/screens/partida_detail_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

class _FakePartidasRepository extends Fake implements PartidasRepository {
  String? lastRemovedId;
  bool? lastPromoverProximo;
  String? lastMensalistaPartidaId;
  String? lastConvidadoNome;
  bool? lastWillAttend;
  String? lastAbsenceReason;
  String? lastAbsenceDetail;
  String? lastScorerInscriptionId;
  String? lastAssisterInscriptionId;

  @override
  Future<void> adminRemoverParticipante({
    required String groupId,
    required String partidaId,
    required String inscricaoId,
    required bool promoverProximo,
  }) async {
    lastRemovedId = inscricaoId;
    lastPromoverProximo = promoverProximo;
  }

  @override
  Future<void> inscreverMensalista({
    required String groupId,
    required String partidaId,
  }) async {
    lastMensalistaPartidaId = partidaId;
  }

  @override
  Future<void> inscreverConvidado({
    required String groupId,
    required String partidaId,
    required String nomeConvidado,
    required FootballPosition posicao,
  }) async {
    lastConvidadoNome = nomeConvidado;
  }

  @override
  Future<void> definirPresencaMensalista({
    required String groupId,
    required String partidaId,
    required bool vaiComparecer,
    String? motivo,
    String? detalhe,
  }) async {
    lastWillAttend = vaiComparecer;
    lastAbsenceReason = motivo;
    lastAbsenceDetail = detalhe;
  }

  @override
  Future<List<MatchAbsence>> fetchAbsences(
    String groupId,
    String partidaId,
  ) async =>
      [];

  @override
  Future<void> registerLiveGoal({
    required String groupId,
    required String partidaId,
    required String scorerInscriptionId,
    String? assisterInscriptionId,
  }) async {
    lastScorerInscriptionId = scorerInscriptionId;
    lastAssisterInscriptionId = assisterInscriptionId;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  final samplePartidaAberta = Partida(
    id: 'partida-1',
    grupoId: 'group-1',
    dataHora: DateTime.now().add(const Duration(days: 7)),
    local: 'Arena Society',
    valorAvulso: 25.0,
    limiteVagas: 14,
    limiteConvidadosPorMensalista: 2,
    status: PartidaStatus.aberta,
  );

  final samplePartidaFechada = Partida(
    id: 'partida-1',
    grupoId: 'group-1',
    dataHora: DateTime.now().add(const Duration(days: 7)),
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
    List<Inscricao>? inscricoes,
  }) {
    return ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        userGroupsProvider.overrideWith(
          (ref) => Future.value([
            FootballGroup(
              id: 'group-1',
              name: 'Grupo',
              isAdmin: user.isAdmin,
              isMensalista: true,
            ),
          ]),
        ),
        partidasRepositoryProvider.overrideWithValue(repo),
        partidaStreamProvider('partida-1')
            .overrideWith((ref) => Stream.value(partida)),
        inscricoesStreamProvider('partida-1').overrideWith(
            (ref) => Stream.value(inscricoes ?? sampleInscricoes)),
        liveGoalEventsStreamProvider('partida-1')
            .overrideWith((ref) => Stream.value(const [])),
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
    expect(find.text('Sortear times'), findsNothing);
    expect(find.text('1 / 14 Confirmados'), findsOneWidget);
    expect(find.text('Eu Vou'), findsNothing);
    expect(find.text('Não vou'), findsOneWidget);
    expect(find.text('Convidado'), findsNWidgets(2));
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
    expect(find.text('Convidado'), findsOneWidget);
  });

  testWidgets('mensalista can report a family absence and release the place',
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

    await tester.tap(find.text('Não vou'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trabalho').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pessoal/Família').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar ausência'));
    await tester.pumpAndSettle();

    expect(repo.lastWillAttend, isFalse);
    expect(repo.lastAbsenceReason, 'pessoal_familia');
    expect(repo.lastAbsenceDetail, isNull);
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
    expect(find.byIcon(Icons.delete_outline), findsAtLeastNWidgets(1));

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

  testWidgets('admin can record a live goal for a confirmed player',
      (tester) async {
    const user = AppUser(
      id: 'user-admin',
      nome: 'Admin',
      role: UserRole.admin,
      ativo: true,
    );
    final repo = _FakePartidasRepository();
    final players = [
      ...sampleInscricoes,
      Inscricao(
        id: 'ins-3',
        partidaId: 'partida-1',
        usuarioId: 'user-2',
        nomeParticipante: 'Maria',
        tipo: TipoParticipante.mensalista,
        statusLista: StatusLista.confirmado,
        createdAt: DateTime(2026, 12, 8, 10, 10),
      ),
    ];

    await tester.pumpWidget(buildSubject(
      user: user,
      partida: samplePartidaAberta,
      repo: repo,
      inscricoes: players,
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Placar ao vivo'),
      250,
    );
    await tester.pumpAndSettle();

    expect(
        find.text('Placar ao vivo: 0 gols • 0 assistências'), findsOneWidget);
    await tester.tap(find.byTooltip('Registrar gol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar').last);
    await tester.pumpAndSettle();

    expect(repo.lastScorerInscriptionId, 'ins-1');
    expect(repo.lastAssisterInscriptionId, isNull);
  });

  testWidgets('admin can start a draw with two confirmed players',
      (tester) async {
    final repo = _FakePartidasRepository();
    const admin = AppUser(
      id: 'user-admin',
      nome: 'Admin',
      role: UserRole.admin,
      ativo: true,
    );
    final inscriptions = [
      sampleInscricoes.first,
      Inscricao(
        id: 'ins-3',
        partidaId: 'partida-1',
        usuarioId: 'user-2',
        nomeParticipante: 'Ana',
        tipo: TipoParticipante.mensalista,
        statusLista: StatusLista.confirmado,
        createdAt: DateTime(2026, 12, 8, 10, 10),
      ),
      sampleInscricoes.last,
    ];

    await tester.pumpWidget(
      buildSubject(
        user: admin,
        partida: samplePartidaAberta,
        repo: repo,
        inscricoes: inscriptions,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sortear times'), findsOneWidget);
  });
}
