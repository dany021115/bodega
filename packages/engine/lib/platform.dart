part of 'engine.dart';

/// Something the host lacks before bottles can run (R10), as a code: what is
/// wrong, the device it names ([subject], only for [HostIssueKind.padNoAccess])
/// and the command that installs what is missing, where there is one. A UI
/// words it; [describeHostIssue] gives it in English.
typedef HostIssue = ({HostIssueKind kind, String? subject, String? command});

/// What a [HostIssue] is about.
enum HostIssueKind {
  /// The Mac lacks Rosetta 2, which Wine x86_64 runs on.
  noRosetta,

  /// The processor is not x86_64.
  unsupportedCpu,

  /// No Vulkan loader or driver: DXVK draws with it.
  noVulkan,

  /// No PulseAudio library, which Wine plays sound through.
  noAudio,

  /// Bodega cannot open a gamepad's device, so Wine cannot either. The
  /// subject is the pad's name.
  padNoAccess,

  /// No SDL2: Wine falls back to udev, which knows fewer gamepads.
  noSdl,
}

/// What a backend is for, on the backends screen (G3).
enum BackendRole {
  /// D3DMetal on the Mac.
  dx11to12x64('DirectX 11 and 12, 64 bits only'),

  /// DXMT and DXVK on the Mac.
  dx10to11('DirectX 10 and 11, 32 and 64 bits'),

  /// dxvk9 on the Mac: DXVK's D3D9, with DXMT behind it.
  dx9to11('DirectX 9 with DXVK, and 10 and 11 with DXMT'),

  /// Wine on the Mac: what the layers do not translate.
  everythingElse(
    'everything: DirectX 9 and older, and what the others cannot run',
  ),

  /// The dxvk layer on Linux, which brings DXVK and vkd3d-proton.
  dx8to12('DirectX 8 to 12 (DXVK and vkd3d-proton)'),

  /// Wine on Linux.
  everythingSlower('everything, slower than dxvk');

  const BackendRole(this.english);

  /// For the CLI and logs.
  final String english;
}

/// What the host offers, so that a UI hides the rest (R11).
typedef HostCapabilities = ({
  bool highRes,
  bool avx,
  bool dlss,
  bool d3dmetal,
  bool sdl,
  bool gpu,
  bool gameMode,
  List<String> syncModes,
  bool switchGames,

  /// Android in a window (AN1): Macs with Apple silicon, whatever their macOS.
  bool androidGames,

  /// DXVK's async compiling: only the Mac's DXVK reads `DXVK_ASYNC` (RE8).
  bool dxvkAsync,

  /// Retina modes that follow the display, `auto` among them, for bottles of
  /// either engine: the Mac only (ER7). Elsewhere high resolution is on/off.
  bool retina,

  /// Rooms and the bottles' "LAN games in the room" switch (LN8): the Mac
  /// and Linux both, through `bodega-lan`.
  bool lanPlay,
});

/// What differs between hosts. The rest of the engine is shared.
abstract class HostPlatform {
  const HostPlatform();

  /// The host this process runs on (R1).
  static HostPlatform detect() => switch (Platform.operatingSystem) {
    'macos' => MacPlatform(),
    'linux' => LinuxPlatform(),
    final other => throw NotAvailable('Bodega', other),
  };

  /// `Mac` or `Linux`, for texts.
  String get displayName;

  /// This machine's memory in MB, for fix values sized to it, or 0 if it can't
  /// be read. It asks the system that really runs, whichever platform a test
  /// pretends to be.
  int get memoryMB => _memoryMB ??= _readMemoryMB();

  /// `mac` or `linux`: what a fix step names in its `platforms`.
  String get id;
  String defaultHome(Map<String, String> env);
  void prepareHome(String home);
  Map<String, String> baseEnv(Map<String, String> parent);
  List<String> get requiredFiles;
  String tool(String name);
  (String, List<String>) get sha256Tool;

  /// The `openssl` that checks a release's signature (SU1), or null where
  /// there is none.
  String? get opensslTool;
  Future<void> afterExtract(String dir);
  Future<List<HostIssue>> checkHost();

  /// The gamepads and what is wrong with them, or null where Bodega sets them
  /// up itself and there is nothing to check (the Mac, design §10).
  Future<GamepadReport?> gamepads();

  /// Switch emulators on this host: found and started on the Mac, not yet on
  /// Linux.
  EmulatorHost get emulators;
  HostCapabilities get capabilities;
  String get defaultSync;
  Map<String, String> syncEnv(String mode);

  /// What a launch with DXVK gains in the bottle [dir] (RE8).
  Map<String, String> dxvkEnv(String dir, {required bool async});
  List<String> get backendNames;
  Map<String, ({String url, String sha256})> get pinnedBackends;
  ({String dir, String file}) get layerCheck;
  Map<String, String> backendEnv(
    String home,
    String backend, {
    bool hud = false,
  });
  Future<String> autoBackend(String home, String? exePath);

  /// G3: whether [backend] translates what [exe] draws with.
  bool backendFits(String backend, ExeGraphics exe);

  /// G3: what [backend] is for, for the backends screen.
  BackendRole backendRole(String backend);
  String mapBackend(String name);
  List<(int, String)> probeCases(String home, String backend);
  Future<void> prepareBottle(String home, String name);
  List<List<String>> highResRegistry(bool value);

  /// Whether the main display draws more pixels than points, as Mach9.app's
  /// `retina.rs` decides its `auto` (PE3). False when the host can't tell.
  bool mainDisplayHiDpi();
  Map<String, String> gpuEnv(String gpu);
  List<String> launchWrapper({required bool gamemode});
  bool get defaultGamemode;
  String get defaultWineDebug;
  Map<String, String> perfEnv(String bottleDir);

  /// Why Mach9 cannot run here, or null when it can (MR2).
  RuntimeBlock? get mach9Block;

  /// Why this host cannot run the Android engine, or null when it can (AN1).
  RuntimeBlock? get androidBlock => RuntimeBlock.notThisHost;

  /// The Team ID that signs [path], once `codesign --verify --strict` (with
  /// [deep], the whole bundle) passes; [RuntimeNotTrusted] otherwise (MR5).
  /// Verifies only: Bodega never signs Mach9.
  Future<String> signingTeam(String path, {bool deep = false});

  /// Copies the tree [from] to [to], which must not exist, keeping its links,
  /// modes and dates and never following a link (MR6).
  Future<void> copyTree(String from, String to);

  /// [copyTree] for a bottle (M13): where the disk can, a copy-on-write clone,
  /// which is instant and takes no room until one side changes.
  Future<void> cloneTree(String from, String to);

  /// The local, writable volume other than the startup disk that holds
  /// [path], or null (VD1).
  String? externalVolume(String path);

  /// Where a user keeps apps such as `Mach9.app` (MR4).
  List<String> get applicationDirs;

  /// The processes of the Wine prefix [prefix], its wineserver included (D1).
  List<WineProcess> wineProcesses(String prefix);

  /// Processes of Wine prefixes whose wineserver is gone that map a file
  /// under [home], Bodega's own (D2).
  List<WineProcess> orphanWineProcesses(String home);

  /// The GPU's utilization in percent, or null where the host does not tell
  /// it without privileges (ER8).
  int? gpuUtilization();

  /// The TCP and UDP sockets each of [pids] holds, by pid (AP3). A process
  /// without any, or that ended, has no entry.
  Map<int, List<NetSocket>> processSockets(List<int> pids);
}

/// The host in use. Tests replace it.
HostPlatform hostPlatform = HostPlatform.detect();

/// Read once: the memory does not change while Bodega runs.
int? _memoryMB;

int _readMemoryMB() {
  try {
    if (Platform.isMacOS) {
      final out = Process.runSync('/usr/sbin/sysctl', ['-n', 'hw.memsize']);
      return (int.tryParse('${out.stdout}'.trim()) ?? 0) >> 20;
    }
    final total = RegExp(
      r'^MemTotal:\s+(\d+) kB',
      multiLine: true,
    ).firstMatch(File('/proc/meminfo').readAsStringSync());
    return (int.tryParse(total?.group(1) ?? '') ?? 0) >> 10;
  } on Object {
    return 0;
  }
}
