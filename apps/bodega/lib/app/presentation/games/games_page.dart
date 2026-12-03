import 'package:bodega/app/bloc/games/games_bloc.dart';
import 'package:bodega/app/presentation/games/widgets/game_card.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/text/game_text.dart';
import 'package:bodega/app/shared/widgets/app_search_field.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/custom_loading.dart';
import 'package:bodega/app/shared/widgets/settings_group.dart';
import 'package:bodega/device/theme/radius.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/di.dart';
import 'package:bodega/domain/entities/game.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Every game configuration (A2), with search and two filters.
class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => getIt<GamesBloc>()..add(const GamesEvent.load()),
    child: const GamesView(),
  );
}

class GamesView extends StatelessWidget {
  const GamesView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);

    return Scaffold(
      body: BlocBuilder<GamesBloc, GamesState>(
        builder: (context, state) {
          final bloc = context.read<GamesBloc>();
          final games = state.visibleGames;
          final backends = {
            for (final game in state.games) ?game.backend,
          }.toList()..sort();

          return CustomScrollView(
            // KA7: what the page keys scroll.
            primary: true,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  AppSpacing.xxl,
                  AppSpacing.xxl,
                  AppSpacing.lg,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.gamesTitle, style: styles.screenTitle),
                      const SizedBox(height: AppSpacing.xs),
                      Text(l10n.gamesIntro, style: styles.bodySecondary),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 260,
                            child: AppSearchField(
                              initial: state.query,
                              hint: l10n.gamesSearchHint,
                              onChanged: (query) =>
                                  bloc.add(GamesEvent.search(query)),
                            ),
                          ),
                          SettingsPopup<RatingFilter?>(
                            label: l10n.gamesFilterRating,
                            value: state.rating,
                            items: [
                              (null, l10n.gamesAllRatings),
                              for (final rating in RatingFilter.values)
                                (rating, _ratingLabel(l10n, rating)),
                            ],
                            // The event of the chosen one turns it off.
                            onChanged: (rating) {
                              final event = rating ?? state.rating;
                              if (event != null && rating != state.rating) {
                                bloc.add(GamesEvent.rating(event));
                              }
                            },
                          ),
                          SettingsPopup<String?>(
                            label: l10n.gamesFilterBackend,
                            value: state.backend,
                            items: [
                              (null, l10n.gamesAllBackends),
                              for (final backend in backends)
                                (backend, backend),
                            ],
                            onChanged: (backend) {
                              final event = backend ?? state.backend;
                              if (event != null && backend != state.backend) {
                                bloc.add(GamesEvent.backend(event));
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (state.isLoading)
                const SliverToBoxAdapter(child: CustomLoading())
              else if (state.error case final error?)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxl,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SelectableText(
                          error.localized(l10n),
                          style: styles.body?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        CopyDetailsButton(error: error),
                      ],
                    ),
                  ),
                )
              else if (games.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxl,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Text(l10n.gamesNoMatch, style: styles.bodySecondary),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxl,
                  ),
                  // One rounded group, as a settings list: the rows are lazy,
                  // and there are hundreds.
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.05),
                      borderRadius: AppRadius.mdBorder,
                    ),
                    sliver: SliverList.separated(
                      itemCount: games.length,
                      separatorBuilder: (context, index) => Divider(
                        indent: AppSpacing.md,
                        endIndent: AppSpacing.md,
                        color: Theme.of(context).colorScheme.outline
                            .withValues(alpha: 0.35),
                      ),
                      itemBuilder: (context, index) =>
                          GameCard(game: games[index]),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
            ],
          );
        },
      ),
    );
  }

  static String _ratingLabel(AppL10n l10n, RatingFilter rating) =>
      switch (rating) {
        RatingFilter.works => l10n.ratingOf(GameRating.works),
        RatingFilter.playable => l10n.ratingOf(GameRating.playable),
        RatingFilter.broken => l10n.ratingOf(GameRating.broken),
        RatingFilter.blocked => l10n.ratingOf(GameRating.blocked),
        RatingFilter.none => l10n.ratingOf(null),
      };
}
