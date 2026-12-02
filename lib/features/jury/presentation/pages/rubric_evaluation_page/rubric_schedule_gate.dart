part of '../rubric_evaluation_page.dart';

class _RubricScheduleGate extends StatelessWidget {
  const _RubricScheduleGate({
    required this.waiting,
    required this.onCheck,
    this.startsAt,
  });

  final bool waiting;
  final DateTime? startsAt;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final text = SettingsCopy.of(context);
    final tone = appToneColors(
      waiting ? AppTone.warning : AppTone.neutral,
      isDark: isDark,
    );
    final when = startsAt == null
        ? null
        : text.isEnglish
            ? 'Starts on ${text.formatDate(startsAt!)}.'
            : 'Empieza el ${text.formatDate(startsAt!)}.';

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kFormMaxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: AppDimensions.touchTarget,
                height: AppDimensions.touchTarget,
                decoration: BoxDecoration(
                  color: tone.bg,
                  borderRadius: AppRadii.rMedium,
                ),
                child: Icon(
                  waiting
                      ? PhosphorIconsRegular.hourglass
                      : PhosphorIconsRegular.calendarX,
                  size: AppDimensions.iconLarge * 1.25,
                  color: waiting ? AppColors.warning : tone.fg,
                ),
              ),
              const SizedBox(height: AppSpacing.l),
              Text(
                text.t(waiting ? 'AÚN NO EMPIEZA' : 'FERIA CERRADA'),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: waiting ? AppColors.warning : appMuted(isDark),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                text.t(
                  waiting ? 'Aún no puedes entrar' : 'La feria ya terminó',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFamily: 'serif',
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                text.t(
                  waiting
                      ? 'La rúbrica se abre cuando inicia la feria.'
                      : 'Ya no se puede responder la rúbrica.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
              if (when != null && waiting) ...[
                const SizedBox(height: AppSpacing.m),
                Text(
                  when,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: appMuted(isDark),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: text.t('Revisar de nuevo'),
                icon: PhosphorIconsRegular.arrowClockwise,
                onPressed: onCheck,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
