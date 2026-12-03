import 'package:bodega/app/presentation/games/widgets/game_chips.dart';
import 'package:bodega/app/router.dart';
import 'package:bodega/device/router/manager.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/game.dart';
import 'package:flutter/material.dart';

class GameCard extends StatelessWidget {
  final GameConfig game;

  const GameCard({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final title = Text(
      game.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyle(context).body?.copyWith(fontWeight: FontWeight.w500),
    );
    final shield = game.antiCheat.isEmpty
        ? null
        : Icon(
            Icons.shield_outlined,
            size: 15,
            semanticLabel: game.antiCheat.join(', '),
          );

    // KA3: a button, read as its title and chips together.
    return Semantics(
      button: true,
      container: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadius.xsBorder,
          onTap: () => RouterManager.go(
            AppRoute.gameDetail,
            params: {'id': game.id},
            context: context,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 7,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // One line where its chips fit; under the title otherwise.
                final wide = constraints.maxWidth >= 560;
                final head = Row(
                  children: [
                    Expanded(child: title),
                    if (shield != null) ...[
                      const SizedBox(width: AppSpacing.sm),
                      shield,
                    ],
                    if (wide) ...[
                      const SizedBox(width: AppSpacing.md),
                      GameChips(game: game),
                    ],
                  ],
                );
                if (wide) return head;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    head,
                    const SizedBox(height: AppSpacing.xs),
                    GameChips(game: game),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
