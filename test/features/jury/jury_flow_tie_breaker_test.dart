import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/presentation/progress/jury_flow.dart';
import 'package:flutter_test/flutter_test.dart';

JuryProgressModel _progress({JuryDeclarationModel? declaration}) =>
    JuryProgressModel(
      fairId: 'f1',
      fairStatus: FairStatus.open,
      totalProjects: 2,
      completedProjects: 2,
      pendingProjects: 0,
      progressPercentage: 100,
      hasVoted: false,
      declaration: declaration,
    );

void main() {
  test('no muestra la acción de votar si no hay desempate activo', () {
    final flow = JuryFlow.fromProgress(
      _progress(),
      votingStatus: const VotingStatusModel(
        fairId: 'f1',
        fairStatus: FairStatus.open,
        hasVoted: false,
        categories: [
          VotingCategory(id: 'c1', name: 'Robótica', hasVoted: false),
        ],
      ),
    );
    final voting = flow.stages.firstWhere((stage) => stage.key == 'voting');

    expect(voting.action, isNull);
    expect(voting.description, contains('No hay empate activo'));
    expect(flow.primaryLabel, isNot('Emitir voto oficial'));
  });

  test('habilita el paso de votar solo con empate activo y rúbricas completas', () {
    final flow = JuryFlow.fromProgress(
      _progress(),
      votingStatus: const VotingStatusModel(
        fairId: 'f1',
        fairStatus: FairStatus.open,
        hasVoted: false,
        categories: [
          VotingCategory(
            id: 'c1',
            name: 'Robótica',
            hasVoted: false,
            tieBreakerActive: true,
          ),
        ],
      ),
    );

    expect(flow.primaryAction, JuryStageAction.voting);
    expect(flow.primaryLabel, 'Emitir voto de desempate');
  });
}
