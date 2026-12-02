import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_icons.dart';
import '../../core/widgets/app_appbar.dart';
import '../../core/widgets/app_empty_view.dart';

/// Aviso de una feria que ya cerró. No pide ni muestra sus proyectos.
class FairClosedPage extends StatelessWidget {
  const FairClosedPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: buildCampusVoteAppBar(context, title: 'Feria cerrada'),
      body: AppEmptyView(
        overline: 'FERIA CERRADA',
        title: 'Esta feria ya cerró',
        icon: PhosphorIconsRegular.flagCheckered,
        message: 'Sus proyectos ya no se pueden ver.',
        actionLabel: 'Volver',
        onAction: () => context.pop(),
      ),
    );
  }
}
