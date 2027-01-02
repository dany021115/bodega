import 'package:bodega/app/shared/text/dependency_text.dart';
import 'package:bodega/app/shared/text/problem_text.dart';
import 'package:bodega/app/shared/text/progress_text.dart';
import 'package:bodega/domain/entities/data_folder_problem.dart';
import 'package:bodega/domain/entities/app_error.dart';
import 'package:bodega/domain/entities/user_name_problem.dart';
import 'package:bodega/domain/entities/wine_tool.dart';
import 'package:bodega/l10n/l10n.dart';

/// An [AppError] in the user's language: the one place that words a failure
/// (design §6). Where the engine's message gives a command, this says what to
/// do in Bodega instead (L8). `detail` is never worded: it is for copying.
///
/// One case per code and no default, so a code added to [AppError] fails the
/// build here until it has its words.
extension AppErrorText on AppError {
  String localized(AppL10n l10n) => switch (this) {
    BottleNotFoundError(:final bottle) => l10n.errBottleNotFound(bottle),
    BottleExistsError(:final bottle) => l10n.errBottleExists(bottle),
    BottleNotReadyError(:final bottle) => l10n.errBottleNotReady(bottle),
    BottleOpenError(:final bottle) => l10n.errBottleOpen(bottle),
    BottleSetupFailedError(:final log, timedOut: true) =>
      l10n.errBottleSetupTimedOut(log),
    BottleSetupFailedError(:final log, timedOut: false) =>
      l10n.errBottleSetupFailed(log),
    BadBottleNameError(:final name) => l10n.errBadBottleName(
      name,
      l10n.bottleNameRule,
    ),
    BadUserNameError(:final user, problem: UserNameProblem.taken) =>
      l10n.errUserNameTaken(user),
    BadUserNameError(:final user, :final problem) => l10n.errBadUserName(
      user,
      userNameProblemText(l10n, problem),
    ),
    BadPathError(:final problem) => pathProblemText(l10n, problem),
    AppNotFoundError(:final bottle, key: null) => l10n.errNoApps(bottle),
    AppNotFoundError(:final bottle, :final key?) => l10n.errAppNotFound(
      bottle,
      key,
    ),
    AppAlreadyAddedError(:final bottle) => l10n.errAppAlreadyAdded(bottle),
    BadEnvLineError(:final line, :final text) => l10n.errBadEnvLine(line, text),
    BadPictureError(:final path) => l10n.errBadPicture(path),
    ProgramNotForRuntimeError(:final program, nativeEngine: true) =>
      l10n.errProgramNotForRuntime(program),
    ProgramNotForRuntimeError(:final program, nativeEngine: false) =>
      l10n.errProgramNotForComputer(program),
    NoRuntimeError() => l10n.errNoRuntime,
    AlreadyInstalledError(:final path) => l10n.errAlreadyInstalled(path),
    ChecksumMismatchError(:final file) => l10n.errChecksumMismatch(file),
    IncompleteArchiveError(:final archive, :final missing) =>
      l10n.errIncompleteArchive(archive, missing),
    BadBottleArchiveError(:final archive) => l10n.errBadBottleArchive(
      archive.split('/').last,
    ),
    CorruptDataError(:final source) => l10n.errCorruptData(source),
    BackendNotInstalledError(:final backend) => l10n.errBackendNotInstalled(
      backend,
      l10n.navBackends,
    ),
    NoD3DMetalError(:final source, :final missing) => l10n.errNoD3DMetal(
      source,
      missing,
    ),
    CrossOverCopyError() => l10n.errCrossOverCopy,
    MountFailedError(:final image) => l10n.errMountFailed(image),
    LicenseNotAcceptedError() => l10n.errLicenseNotAccepted,
    CancelledError() => l10n.errCancelled,
    RuntimeNotInstalledError() => l10n.errRuntimeNotInstalled(l10n.navBackends),
    RuntimeUnavailableError(:final reason) => l10n.errRuntimeUnavailable(
      reason.name,
    ),
    RuntimeNotTrustedError() => l10n.errRuntimeNotTrusted,
    RuntimeTooOldError(:final version, :final minimum) => l10n.errRuntimeTooOld(
      version,
      minimum,
    ),
    NoMach9ReleaseError() => l10n.errNoMach9Release,
    Mach9CheckFailedError(:final version) => l10n.errMach9CheckFailed(version),
    BackendNotForRuntimeError(:final backend, :final runtime) =>
      l10n.errBackendNotForRuntime(backend, runtime.name),
    WineToolFailedError(:final tool, :final exitCode, :final log) =>
      switch (tool) {
        WineTool.wineboot => l10n.errWinebootFailed(exitCode, log),
        WineTool.reg => l10n.errRegFailed(exitCode, log),
        WineTool.installer => l10n.errInstallerFailed(exitCode, log),
        WineTool.winecfg => l10n.errWinecfgFailed(exitCode, log),
        WineTool.mono => l10n.errMonoFailed(exitCode, log),
      },
    DependencyNotInstalledError(:final name, :final arch, :final log) =>
      l10n.errDependencyNotInstalled(name, l10n.archOf(arch), log),
    InstallTimedOutError(:final name, :final arch, :final log) =>
      l10n.errInstallTimedOut(name, l10n.archOf(arch), log),
    UnexpectedLinkError(:final path) => l10n.errUnexpectedLink(path),
    HomeUnavailableError(:final path) => l10n.errHomeUnavailable(path),
    BadDataFolderError(:final path, :final problem) => switch (problem) {
      DataFolderProblem.notEmpty => l10n.errDataFolderNotEmpty(path),
      DataFolderProblem.noLinks => l10n.errDataFolderNoLinks(path),
    },
    InstallerNoExeError(:final exe, :final log) => l10n.errInstallerNoExe(
      exe,
      log,
    ),
    ProcessFailedError(:final command, exitCode: null) =>
      l10n.errProcessNoAnswer(command),
    ProcessFailedError(:final command, :final exitCode?) =>
      l10n.errProcessFailed(command, exitCode),
    NoEmulatorError(:final name, :final app) => l10n.errNoEmulator(name, app),
    NotAnEmulatorError(:final path, :final name) => l10n.errNotAnEmulator(
      path,
      name,
    ),
    NotASwitchGameError(:final path) => l10n.errNotASwitchGame(path),
    SwitchGameNotFoundError(:final path) => l10n.errSwitchGameNotFound(path),
    SwitchGameRunningError(:final path) => l10n.errSwitchGameRunning(path),
    AndroidError(:final problem) => l10n.errAndroid(problem.name),
    NoSwitchKeysError(:final source) => l10n.errNoSwitchKeys(source),
    DownloadCutError(:final received, :final total) => l10n.errDownloadCut(
      megabytes(received),
      megabytes(total),
    ),
    NotEnoughSpaceError(:final needed, :final free) => l10n.errNotEnoughSpace(
      sizeText(l10n, needed),
      sizeText(l10n, free),
    ),
    UpdateNotInstallableError() => l10n.errUpdateNotInstallable,
    UpdateNoChecksumError(:final file) => l10n.errUpdateNoChecksum(file),
    UpdateNotWritableError(:final folder) => l10n.errUpdateNotWritable(folder),
    UpdateNoSignatureError(:final file) => l10n.errUpdateNoSignature(file),
    UpdateBadSignatureError(:final file) => l10n.errUpdateBadSignature(file),
    UpdateNoOpensslError() => l10n.errUpdateNoOpenssl,
    NetworkError() => l10n.errNetwork,
    UnknownError() => l10n.errUnknown,
  };
}
