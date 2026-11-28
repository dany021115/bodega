part of 'sections_bloc.dart';

@freezed
sealed class SectionsEvent with _$SectionsEvent {
  const factory SectionsEvent.toggle(String id) = SectionsToggleEvent;

  /// The part of a bottle's page its panel takes; null for a third (AD13).
  const factory SectionsEvent.resizePanel(double? part) = SectionsResizeEvent;
}
