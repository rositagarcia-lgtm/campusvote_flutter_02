part of '../rubric_evaluation_page.dart';

class _RubricForm extends StatelessWidget {
  const _RubricForm({
    required this.state,
    required this.controller,
    required this.project,
    required this.progress,
    required this.onFinalize,
    required this.onViewList,
  });

  final RubricFormState state;
  final RubricFormController controller;
  final FairProjectModel? project;
  final JuryProgressModel? progress;
  final Future<void> Function({required bool returnToList}) onFinalize;
  final VoidCallback onViewList;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final evaluation = state.evaluation!;
    final current = project;
    final photos = current == null
        ? const <String>[]
        : current.imageUrls.isNotEmpty
            ? current.imageUrls
            : <String>[
                if (current.coverUrl != null && current.coverUrl!.isNotEmpty)
                  current.coverUrl!,
              ];

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.l),
            children: [
              ConstrainedContent(
                maxWidth: kListMaxWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (evaluation.projectName != null) ...[
                      Text(
                        SettingsCopy.of(context).t('EVALUACIÓN DEL PROYECTO'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s),
                      Text(
                        evaluation.projectName!,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s),
                      Wrap(
                        spacing: AppSpacing.s,
                        runSpacing: AppSpacing.s,
                        children: [
                          if (evaluation.projectStatus != null)
                            ProjectStatusChip(
                              status: evaluation.projectStatus!,
                            ),
                          if (evaluation.categoryName != null)
                            Text(
                              evaluation.categoryName!,
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.m),
                    ],
                    if (photos.isNotEmpty) ...[
                      Text(
                        SettingsCopy.of(context).t('FOTOS'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s),
                      ProjectGallery(urls: photos),
                      const SizedBox(height: AppSpacing.l),
                    ],
                    if (progress != null) ...[
                      RubricProgressChip(
                        completedProjects: progress!.completedProjects,
                        totalProjects: progress!.totalProjects,
                      ),
                      const SizedBox(height: AppSpacing.m),
                    ],
                    AppButton.outlined(
                      label: SettingsCopy.of(context)
                          .t('Cambiar proyecto / Ver lista'),
                      icon: PhosphorIconsRegular.listChecks,
                      dense: true,
                      onPressed: onViewList,
                    ),
                    const SizedBox(height: AppSpacing.l),
                    if (project?.videoUrl != null) ...[
                      Text(
                        SettingsCopy.of(context).t('VIDEO'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s),
                      ProjectVideo(url: AppEnv.mediaUrl(project!.videoUrl)!),
                      const SizedBox(height: AppSpacing.l),
                    ],
                    AppMotion.reveal(0, RubricScoreCard(state: state)),
                    const SizedBox(height: AppSpacing.l),
                    if (state.submitted)
                      const NoticeBanner(
                        message:
                            'Esta evaluación ya fue finalizada y no admite cambios.',
                        tone: AppTone.warning,
                      ),
                    if (state.errorMessage != null) ...[
                      if (state.submitted) const SizedBox(height: AppSpacing.m),
                      NoticeBanner(
                        message: state.errorMessage!,
                        tone: AppTone.danger,
                        liveRegion: true,
                      ),
                    ],
                    if (state.successMessage != null) ...[
                      if (state.submitted) const SizedBox(height: AppSpacing.m),
                      NoticeBanner(
                        message: state.successMessage!,
                        tone: AppTone.success,
                        liveRegion: true,
                      ),
                    ],
                    evaluation.rubric.name.isEmpty
                        ? Text(
                            SettingsCopy.of(context)
                                .t('Criterios de evaluación'),
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          )
                        : TranslatableText(
                            evaluation.rubric.name,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                    const SizedBox(height: AppSpacing.m),
                    RubricMatrixView(
                      state: state,
                      controller: controller,
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!state.submitted)
          _rubricActions(context, progress, state, onFinalize),
      ],
    );
  }

  Widget _rubricActions(
    BuildContext context,
    JuryProgressModel? progress,
    RubricFormState state,
    Future<void> Function({required bool returnToList}) onFinalize,
  ) {
    final copy = SettingsCopy.of(context);
    final plan = RubricSubmissionPlan(
      completedProjects: progress?.completedProjects ?? 0,
      totalProjects: progress?.totalProjects ?? 0,
    );
    final canPlan = progress != null && progress.totalProjects > 0;
    final returnsToList = !canPlan;
    final primaryLabel = plan.primaryLabel(english: copy.isEnglish);
    return RubricActionsBar(
      state: state,
      primaryLabel: primaryLabel,
      onPrimary: () => onFinalize(returnToList: returnsToList),
      secondaryLabel:
          canPlan ? plan.secondaryLabel(english: copy.isEnglish) : null,
      onSecondary: () => onFinalize(returnToList: true),
    );
  }
}
