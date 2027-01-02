import 'package:engine/engine.dart';
import 'package:test/test.dart';

/// The engine grep's pattern (engine-codes.md), spelled so that the grep does
/// not find it here: the accented letters as escapes, and each word with a `_`
/// that is taken out before use.
final spanish = RegExp(
  '[\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00bf\u00a1]|'
  '\\b(${_words.map((word) => word.replaceAll('_', '')).join('|')})\\b',
  caseSensitive: false,
);

const _words = [
  'bo_tellas?',
  'fal_ta',
  'instal_ad[oa]s?',
  'instal_ador',
  'descono_cid[oa]',
  'avi_so',
  'pis_ta',
  'no_ta',
  'usua_rio',
  'resolu_cion',
  'man_dos',
  'opc_ion',
  'carpe_ta',
  'u_so',
  'ru_ta',
  'h_ay',
  'exis_te',
  'arre_glo',
  'siste_ma',
  'soporta_d[oa]',
  'disponi_ble',
  'nom_bre',
  'licen_cia',
  'jue_gos?',
  'prue_ba',
  'son_da',
  'ro_to',
  'na_da',
  'u_no',
  'va_lor',
  'u_na',
  'l_os',
  'l_as',
  'pa_ra',
  'es_ta',
  'c_on',
];

const _log = '/h/bottles/steam/logs/x.log';

/// One of each failure, and one more for each branch of a message.
final failures = <EngineFailure>[
  const BottleNotFound('nope'),
  const BottleExists('steam'),
  const BottleNotReady('steam'),
  const BottleOpen('steam'),
  const BottleSetupFailed(_log, true),
  const BottleSetupFailed(_log, false),
  const BadBottleName('a b'),
  const BadWindowsPath((part: 'odd:', path: '/games/odd:/game.exe')),
  for (final problem in UserNameProblem.values) BadUserName('player', problem),
  const AppNotFound('steam'),
  const AppNotFound('steam', 'steam:220'),
  const AppAlreadyAdded('steam'),
  const MissingFile('/games/game.exe'),
  const ChecksumMissing('/downloads/engine-11.0.tar.gz.sha256'),
  const ChecksumMismatch('/downloads/engine-11.0.tar.gz'),
  ...dependencyFailures.keys,
  const IncompleteArchive('engine-11.0.tar.gz', 'engine/bin/wine'),
  const CorruptData('/h/bottles/steam/apps.json', 'Unexpected end of input'),
  const NoRuntime(),
  const AlreadyInstalled('/h/runtimes/engine-11.0'),
  const NotAvailable('d3dmetal', 'Linux'),
  const NotDownloadable('d3dmetal'),
  const NotDownloadable('dxmt'),
  const BackendNotInstalled('d3dmetal'),
  const BackendNotInstalled('dxvk'),
  for (final kind in ChoiceKind.values) BadChoice(kind, 'nope'),
  const NoD3DMetal('/downloads/gptk.dmg', 'redist/lib'),
  const CrossOverCopy(),
  const MountFailed('/downloads/gptk.dmg', 'hdiutil: attach failed'),
  const Cancelled(),
  const LicenseNotAccepted(),
  const CatalogBlocked('epic'),
  const NotHttps('http://example.com/setup.exe'),
  for (final tool in WineTool.values) WineToolFailed(tool, 3, _log),
  const InstallerNoExe('Program Files (x86)/Steam/steam.exe', _log),
  const ProcessFailed('/usr/bin/tar -xzf x.tar.gz', 2, 'tar: bad archive\n'),
  const ProcessFailed('wine --version', null, ''),
  for (final runtime in RuntimeKind.values) RuntimeNotInstalled(runtime),
  for (final reason in RuntimeBlock.values)
    RuntimeUnavailable(RuntimeKind.mach9, reason),
  const RuntimeNotTrusted(
    '/Applications/Mach9.app',
    'a sealed resource is '
        'missing or invalid',
  ),
  const RuntimeTooOld('0.3.1', '0.4.0'),
  const NoMach9Release('no Mach9.dmg in the release'),
  const Mach9CheckFailed('0.5.0', '64-bit D3D9: no window'),
  const BackendNotForRuntime('dxvk', RuntimeKind.mach9),
  const BackendNotForRuntime('mtld3d', RuntimeKind.bodega),
  const ProgramNotForRuntime('Arm64 Game.exe', RuntimeKind.bodega),
  const BadChoice(ChoiceKind.backend, 'foo', ['wine', 'dxmt', 'mtld3d']),
  const HomeUnavailable('/Volumes/d/Bodega'),
  const BadDataFolder('/Users/q', DataFolderProblem.notEmpty),
  ...switchFailures.keys,
  const AndroidFailed(AndroidProblem.damaged, 'the file is damaged'),
];

/// The failures of the dependencies, each with its message as DE10 and RE5
/// give it.
final dependencyFailures = <EngineFailure, String>{
  const DependencyNotInstalled('vcrun2008', 'x86', _log):
      "the install of vcrun2008 (x86) finished, but the vendor's files are "
      'not in the bottle: see $_log',
  const InstallTimedOut('dotnet48', 'all', _log):
      'the install of dotnet48 (all) ran past its time limit, so the bottle '
      'was stopped: see $_log',
  const UnexpectedLink(
    '/h/bottles/steam/prefix/drive_c/users/q/Documents/x.ini',
  ): 'a link in /h/bottles/steam/prefix/drive_c/users/q/Documents/x.ini '
      'leads outside the bottle and the home folder',
  const BadBottleArchive('/Users/q/steam.tar.gz'):
      '/Users/q/steam.tar.gz is not a bottle archive that is safe to open',
};

/// The six Switch failures, each with its message as SE20 gives it.
final switchFailures = <EngineFailure, String>{
  const NoEmulator('Ryubing', 'Ryujinx.app'):
      'Ryubing not found: Bodega looks for Ryujinx.app in /Applications and '
      '~/Applications, or takes one from bodega switch emulator <path>',
  const NotAnEmulator('/Users/q/Other.app', 'Ryubing'):
      '/Users/q/Other.app is not Ryubing: its Info.plist names another app',
  const NotASwitchGame('/Users/q/readme.txt', [
    'xci',
    'nsp',
    'pfs0',
    'nca',
    'nro',
    'nso',
  ]): '/Users/q/readme.txt is not a Switch game: .xci .nsp .pfs0 .nca .nro '
      '.nso, or an nxnative app',
  const SwitchGameNotFound('/Users/q/g.nsp'):
      '/Users/q/g.nsp is not among the Switch games: bodega switch list',
  const SwitchGameRunning('/Users/q/a b.nsp'):
      '/Users/q/a b.nsp is already running: bodega switch stop '
      '"/Users/q/a b.nsp"',
  const NoSwitchKeys('/Users/q/Downloads'):
      'no .keys file at /Users/q/Downloads',
};

/// The command a message keeps from today's text (E4), or null. Exhaustive,
/// so that a new failure does not compile here until it has a case.
String? hintOf(EngineFailure failure) => switch (failure) {
  BottleExists(:final bottle) ||
  BottleNotReady(:final bottle) ||
  BottleOpen(:final bottle) => 'bodega stop $bottle',
  NoRuntime() => 'bodega install <engine.tar.gz> <hostlibs.tar.gz>',
  ChecksumMissing() => 'gh release download',
  BackendNotInstalled(backend: 'd3dmetal') ||
  NotDownloadable(backend: 'd3dmetal') => 'bodega backend import d3dmetal',
  BackendNotInstalled(:final backend) => 'bodega backend install $backend',
  BadChoice(kind: ChoiceKind.catalogApp) => 'bodega catalog list',
  BadChoice(kind: ChoiceKind.fix) => 'bodega fix list',
  BadChoice(kind: ChoiceKind.dependency) => 'bodega deps list <bottle>',
  AppNotFound(:final bottle, key: null) => 'bodega run $bottle',
  AlreadyInstalled(:final path) => 'rm -rf "$path"',
  RuntimeNotInstalled(runtime: RuntimeKind.mach9) =>
    'bodega runtime install mach9',
  RuntimeNotInstalled() => 'bodega install <engine.tar.gz>',
  // AA1: where Mach9 cannot exist, the reason instead of the command.
  ProgramNotForRuntime() =>
    nativeEngineHere()
        ? 'bodega create --runtime mach9 <bottle>'
        : hostPlatform.mach9Block!.english,
  NoEmulator() => 'bodega switch emulator <path>',
  SwitchGameNotFound() => 'bodega switch list',
  SwitchGameRunning(:final path) => 'bodega switch stop "$path"',
  HomeUnavailable() => 'bodega folder default',
  BottleNotFound() ||
  BottleSetupFailed() ||
  BadBottleName() ||
  BadWindowsPath() ||
  BadUserName() ||
  AndroidFailed() ||
  AppNotFound() ||
  AppAlreadyAdded() ||
  MissingFile() ||
  ChecksumMismatch() ||
  DependencyNotInstalled() ||
  InstallTimedOut() ||
  UnexpectedLink() ||
  IncompleteArchive() ||
  BadBottleArchive() ||
  CorruptData() ||
  NotAvailable() ||
  NotDownloadable() ||
  BadChoice() ||
  NoD3DMetal() ||
  CrossOverCopy() ||
  MountFailed() ||
  Cancelled() ||
  LicenseNotAccepted() ||
  CatalogBlocked() ||
  NotHttps() ||
  WineToolFailed() ||
  InstallerNoExe() ||
  ProcessFailed() ||
  NotAnEmulator() ||
  NotASwitchGame() ||
  RuntimeUnavailable() ||
  RuntimeNotTrusted() ||
  RuntimeTooOld() ||
  NoMach9Release() ||
  Mach9CheckFailed() ||
  BackendNotForRuntime() ||
  NoSwitchKeys() ||
  BadDataFolder() => null,
};

void main() {
  test('the Spanish pattern finds Spanish and passes English', () {
    for (final word in ['fal_ta', 'c_on', 'bo_tellas']) {
      expect('x ${word.replaceAll('_', '')} y', matches(spanish), reason: word);
    }
    expect('acci\u00f3n', matches(spanish));
    expect('the bottle is open: bodega stop steam', isNot(matches(spanish)));
  });

  test('a failure prints its English message', () {
    expect(
      '${const BottleOpen('steam')}',
      'the bottle steam is open: bodega stop steam',
    );
  });

  // build.yml and build-hostlibs.yml tag each release with its tarball's
  // name. These two are named like real releases of dany021115/bodega, with
  // their free-text note (the workflows' ref_note input) in English.
  test('a missing checksum names the release of its tarball, engine or '
      'hostlibs (E4)', () {
    for (final tag in [
      'engine-wine-11.0-20261030T202616Z-first-build',
      'hostlibs-x86_64-20261102T194229Z-first-hostlibs',
    ]) {
      expect(
        ChecksumMissing('/d/$tag.tar.gz.sha256').message,
        '/d/$tag.tar.gz.sha256 is missing: '
        'gh release download $tag -R dany021115/bodega',
      );
    }
  });

  test('the list holds each of the 52 failures', () {
    expect(
      failures.map((failure) => failure.runtimeType).toSet(),
      hasLength(52),
    );
  });

  test('a choice with its own list names that list, and without it the '
      "kind's", () {
    expect(
      const BadChoice(ChoiceKind.backend, 'foo', [
        'wine',
        'dxmt',
        'mtld3d',
      ]).message,
      'unknown backend: foo (wine, dxmt, mtld3d)',
    );
    expect(
      const BadChoice(ChoiceKind.runtime, 'arm').message,
      'unknown runtime: arm (bodega, mach9)',
    );
  });

  test('each failure of the dependencies reads as DE10 says', () {
    for (final MapEntry(key: failure, value: text)
        in dependencyFailures.entries) {
      final name = '${failure.runtimeType}';
      expect(failure.message, text, reason: name);
      expect('$failure', text, reason: name);
    }
    expect(ChoiceKind.dependency.english, 'dependency');
  });

  test('each Switch failure reads as SE20 says, with no link', () {
    expect(switchFailures, hasLength(6));
    for (final MapEntry(key: failure, value: text) in switchFailures.entries) {
      final name = '${failure.runtimeType}';
      expect(failure.message, text, reason: name);
      expect('$failure', text, reason: name);
      expect(text, isNot(matches(spanish)), reason: name);
      expect(text, isNot(matches(RegExp(r'://|www\.'))), reason: name);
    }
  });

  test('each failure is in English and keeps its hint', () {
    for (final failure in failures) {
      final text = failure.message;
      final name = '${failure.runtimeType}';
      expect(text, isNotEmpty, reason: name);
      expect(text, isNot(matches(spanish)), reason: '$name: $text');
      expect('$failure', text, reason: name);
      if (hintOf(failure) case final hint?) {
        expect(text, contains(hint), reason: name);
      }
    }
  });

  // The hints of a run, and the note a fix that missed leaves in its log.
  test('each run hint is in English, and keeps its command (E4, E5)', () {
    final texts = {
      for (final hint in LogHint.values) '$hint': hint.english,
      'fixNotApplied': fixNotApplied,
      for (final game in ['POLYGON', null])
        'describeAntiCheatHint($game)': describeAntiCheatHint((game: game)),
    };
    for (final MapEntry(:key, :value) in texts.entries) {
      expect(value, isNotEmpty, reason: key);
      expect(value, isNot(matches(spanish)), reason: '$key: $value');
    }
    expect(LogHint.otherServer.english, contains('bodega stop <bottle>'));
    expect(
      describeAntiCheatHint((game: 'POLYGON')),
      allOf(startsWith('POLYGON uses Easy Anti-Cheat'), contains('error 206')),
    );
    expect(
      describeAntiCheatHint((game: null)),
      allOf(
        startsWith('This game uses Easy Anti-Cheat'),
        contains('error 206'),
      ),
    );
  });

  test('each log hint has a marker of its own; the fix one is the note', () {
    final markers = [for (final hint in LogHint.values) hint.marker];
    expect(markers, everyElement(isNotEmpty));
    expect(markers.toSet(), hasLength(LogHint.values.length));
    expect(markers, hasLength(9));
    expect(LogHint.fixNotApplied.marker, fixNotApplied);
    expect(LogHint.monoMissing.english, contains('bodega mono install'));
    expect(
      LogHint.loaderNotSigned.english,
      contains('bodega runtime install mach9'),
    );
  });

  test('each code is in English', () {
    const path = (part: 'odd:', path: '/games/odd:/game.exe');
    final texts = {
      for (final value in UserNameProblem.values) '$value': value.english,
      for (final value in WineTool.values) '$value': value.english,
      for (final value in ChoiceKind.values) '$value': value.english,
      for (final value in RuntimeKind.values) '$value': value.english,
      for (final value in RuntimeBlock.values) '$value': value.english,
      'describePathProblem': describePathProblem(path),
    };
    for (final MapEntry(:key, :value) in texts.entries) {
      expect(value, isNotEmpty, reason: key);
      expect(value, isNot(matches(spanish)), reason: '$key: $value');
    }
    expect(
      describePathProblem(path),
      allOf(contains('"odd:"'), contains('/games/odd:/game.exe')),
    );
  });

  test('each step is in English, and names its subject', () {
    for (final (step, english) in [
      for (final step in GptkStep.values) (step, step.english),
      for (final step in Mach9Step.values) (step, step.english),
      for (final step in BottleStep.values) (step, step.english),
    ]) {
      expect(english, isNotEmpty, reason: '$step');
      expect(english, isNot(matches(spanish)), reason: '$step');
    }
    // What each kind names, as installEntry gives it; null for the others.
    const subjects = {
      InstallStepKind.unpinnedDownload: 'cdn.example.com',
      InstallStepKind.syncMismatch: 'msync',
      InstallStepKind.creatingBottle: 'steam',
      InstallStepKind.registry: 'ServicesPipeTimeout',
    };
    for (final kind in InstallStepKind.values) {
      final subject = subjects[kind];
      final text = describeInstallStep((kind: kind, subject: subject));
      expect(text, isNotEmpty, reason: '$kind');
      expect(text, isNot(matches(spanish)), reason: '$kind: $text');
      if (subject != null) expect(text, contains(subject), reason: '$kind');
    }
  });

  test('each host issue and backend role is in English (E3, E4)', () {
    const pad = 'Microsoft X-Box 360 pad';
    final texts = {
      for (final kind in HostIssueKind.values)
        '$kind': describeHostIssue((
          kind: kind,
          subject: kind == HostIssueKind.padNoAccess ? pad : null,
          command: 'sudo apt install x',
        )),
      for (final role in BackendRole.values) '$role': role.english,
    };
    expect(texts.values.toSet(), hasLength(texts.length));
    for (final MapEntry(:key, :value) in texts.entries) {
      expect(value, isNotEmpty, reason: key);
      expect(value, isNot(matches(spanish)), reason: '$key: $value');
      // The command is the issue's own, printed apart.
      expect(value, isNot(contains('sudo apt install x')), reason: key);
    }
    expect(texts['${HostIssueKind.padNoAccess}'], contains(pad));
  });
}
