import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_changes.freezed.dart';

/// What the user leaves an application as (AE7).
@freezed
abstract class AppChanges with _$AppChanges {
  const factory AppChanges({
    /// Blank, or its own, for the one it came with.
    required String title,
    @Default([]) List<String> args,
    @Default({}) Map<String, String> env,

    /// A picture or a program to take one from; null keeps the one it has.
    String? icon,

    /// Goes back to the picture it came with, unless [icon] gives another.
    @Default(false) bool resetIcon,

    /// Its program's fixed backend, `auto` for none; null keeps it (EA2).
    String? backend,
  }) = _AppChanges;
}
