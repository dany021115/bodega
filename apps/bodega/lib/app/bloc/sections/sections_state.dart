part of 'sections_bloc.dart';

@freezed
abstract class SectionsState with _$SectionsState {
  const factory SectionsState({
    @Default({}) Set<String> collapsed,

    /// The part of a bottle's page its panel takes (AD13).
    @Default(1 / 3) double panel,
  }) = _SectionsState;
}
