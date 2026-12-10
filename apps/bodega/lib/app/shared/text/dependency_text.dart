import 'package:bodega/domain/entities/dependency.dart';
import 'package:bodega/l10n/l10n.dart';

/// The words of the dependencies (DA8): exhaustive switches over the domain's
/// codes, so a new code fails analysis until it is worded. Product names and
/// a setting's section, key and value are shown as they are.
extension DependencyText on AppL10n {
  String archOf(Arch arch) => switch (arch) {
    Arch.x86 => depsArch32,
    Arch.x64 => depsArch64,
    Arch.all => depsArchAll,
  };

  String statusOf(DependencyStatus status) => switch (status) {
    DependencyStatus.installed => depsInstalled,
    DependencyStatus.notInstalled => depsNotInstalled,
    DependencyStatus.unknown => depsUnknown,
  };

  /// What needs a runtime, in one line (RA5). Keyed by the runtime's id, so
  /// it keeps a default for an id with no line of its own.
  String runtimeLine(String id) => switch (id) {
    'vcrun2022' => depsLineVcNew,
    'vcrun2005' ||
    'vcrun2008' ||
    'vcrun2010' ||
    'vcrun2012' ||
    'vcrun2013' => depsLineVcOld,
    'dotnet48' => depsLineDotnet,
    'd3dx9' || 'd3dx10' || 'd3dx11_43' => depsLineD3dx,
    'd3dcompiler_47' => depsLineD3dcompiler,
    'xact' => depsLineXact,
    'physx' => depsLinePhysx,
    'corefonts' => depsLineCorefonts,
    // DA10: by the app menu's item and the ports list's button, so the
    // line can't drift from what they say.
    'webview2' => depsLineWebview2(portsMenu, portsOpenBrowser),
    _ => depsLineOther,
  };

  String needOf(Need need) => switch (need) {
    Need.recommended => depsNeedRecommended,
    Need.optional => depsNeedOptional,
  };

  /// "4.5 MB", in the user's language.
  String sizeOf(int bytes) => depsSize(bytes / 1000000);

  /// A runtime as one line: name, bits and size.
  String dependencyLine(Dependency dependency) => depsItem(
    dependency.name,
    archOf(dependency.arch),
    sizeOf(dependency.bytes),
  );

  /// Why a program needs a runtime.
  String reasonOf(DependencyNeed need) => switch (need.reason) {
    NeedReason.knownFix => fixReason(need.fix),
    NeedReason.notInWine => depsReasonNotInWine(need.dll ?? ''),
    NeedReason.imported => depsReasonImported(need.dll ?? ''),
  };

  /// Why a known fix helps its game. Keyed by the fix's id, so it keeps a
  /// default for an id with no sentence of its own.
  String fixReason(String? fix) => switch (fix) {
    'blur' => depsFixBlur,
    'need-for-speed-most-wanted-2012' => depsFixNfsMostWanted2012,
    _ => depsFixOther,
  };

  String settingStateOf(SettingState state) => switch (state) {
    SettingState.applied => depsSettingApplied,
    SettingState.notApplied => depsSettingNotApplied,
    SettingState.noFile => depsSettingNoFile,
  };

  /// A setting as one line: `[Section] Name = value`.
  String settingLine(SettingNeed setting) => switch (setting.path) {
    final path? => depsGameFile(path),
    null => depsSetting(
      '[${setting.section}] ${setting.name} = ${setting.value}',
    ),
  };

  /// What a row of [setting] says under its line (D9, GF14): what to do before
  /// it can be applied, or, for a game file not applied yet, that applying
  /// keeps the game's own copy.
  String? settingNote(SettingNeed setting) =>
      switch ((setting.state, setting.path)) {
        (SettingState.noFile, null) => depsSettingNoFile,
        (SettingState.noFile, _?) => depsGameFileNoFolder,
        (SettingState.notApplied, final path?) => depsGameFileNote(
          path.split('/').last,
        ),
        (SettingState.applied, final path?) when setting.backup =>
          depsGameFileBackupKept(path.split('/').last),
        _ => null,
      };
}
