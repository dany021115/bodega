import 'package:bodega/app/bloc/android/android_bloc.dart';
import 'package:bodega/app/presentation/android/android_home.dart';
import 'package:bodega/app/presentation/android/android_icon.dart';
import 'package:bodega/app/presentation/android/android_screen.dart';
import 'package:bodega/app/shared/text/error_text.dart';
import 'package:bodega/app/shared/widgets/copy_details_button.dart';
import 'package:bodega/app/shared/widgets/gradient_button.dart';
import 'package:bodega/app/shared/widgets/shell_body.dart';
import 'package:bodega/app/shared/widgets/shell_state.dart';
import 'package:bodega/device/theme/color.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/android_app.dart';
import 'package:bodega/domain/entities/android_live.dart';
import 'package:bodega/domain/entities/android_status.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Android inside Bodega's window (android-support AN4, AN15, AN16, AN19):
/// the tabs above, the bar at the right, and the home, the picture or the
/// [settings] between them.
class AndroidSection extends StatefulWidget {
  final AndroidState state;
  final AndroidStatus status;
  final Widget settings;
  final Widget? progress;
  final VoidCallback? onInstall;

  const AndroidSection({
    super.key,
    required this.state,
    required this.status,
    required this.settings,
    required this.onInstall,
    this.progress,
  });

  @override
  State<AndroidSection> createState() => _AndroidSectionState();
}

class _AndroidSectionState extends State<AndroidSection> {
  final _screen = GlobalKey<AndroidScreenState>();
  bool _settings = false;

  /// In full screen, the pointer at the top edge brings the tabs back.
  bool _peek = false;

  /// The user's choice, which full screen does not change.
  bool _hidden = false;

  AndroidLive get _live => widget.state.live;

  /// The game whose controls are being placed (AN6).
  String? _editing;

  /// Something of Android's shows, in this window.
  bool get _playing => !_settings && !_live.atHome && !_live.window;

  /// The game has the whole screen.
  bool get _alone => fullScreen.value && _playing;

  @override
  void initState() {
    super.initState();
    fullScreen.addListener(_changed);
  }

  @override
  void didUpdateWidget(AndroidSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _placeSideBar();
  }

  @override
  void dispose() {
    fullScreen.removeListener(_changed);
    _setSideBar(false);
    super.dispose();
  }

  void _changed() {
    setState(() => _peek = false);
    _placeSideBar();
  }

  void _placeSideBar() => _setSideBar(_playing && (_hidden || _alone));

  /// After this frame: the shell is above, and may be building.
  void _setSideBar(bool hidden) => WidgetsBinding.instance.addPostFrameCallback(
    (_) => sideBarHidden.value = hidden,
  );

  void _add(AndroidEvent event) => context.read<AndroidBloc>().add(event);

  void _choose(String place) {
    setState(() {
      _settings = false;
      _peek = false;
    });
    _placeSideBar();
    if (place == _live.place && _live.power == AndroidPower.running) {
      _screen.currentState?.focus();
      return;
    }
    _add(
      AndroidEvent.choose(
        place,
        language: Localizations.localeOf(context).languageCode,
      ),
    );
  }

  // The tabs (AN16).

  Widget _tab(String place, String name, Widget icon, {bool closes = false}) {
    final colors = Theme.of(context).colorScheme;
    final on = !_settings && _live.place == place;
    return Flexible(
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.xs),
        child: Material(
          color: on ? colors.surfaceContainerHighest : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Semantics(
                  container: true,
                  button: true,
                  selected: on,
                  child: InkWell(
                    onTap: () => _choose(place),
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: 10,
                        right: closes ? AppSpacing.xs : 10,
                      ),
                      child: SizedBox(
                        height: 32,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: AppSpacing.sm,
                          children: [
                            icon,
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle(context).body,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (closes)
                IconButton(
                  iconSize: 14,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: context.l10n.androidCloseApp(name),
                  onPressed: () => _add(
                    AndroidEvent.tell(AndroidOrder.close, package: place),
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabs() {
    final l10n = context.l10n;
    final power = _live.power;
    // The title bar takes the clicks of its 32 px (AD7), and the window's
    // buttons are there when the side bar does not hold them.
    final top = fullScreen.value ? 6.0 : (sideBarHidden.value ? 32.0 : 20.0);
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: EdgeInsets.fromLTRB(AppSpacing.md, top, AppSpacing.md, 6),
      child: Row(
        children: [
          if (_playing && !fullScreen.value)
            IconButton(
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              tooltip: _hidden ? l10n.androidShowSide : l10n.androidHideSide,
              onPressed: () {
                setState(() => _hidden = !_hidden);
                _placeSideBar();
              },
              icon: Icon(
                _hidden ? Icons.menu_rounded : Icons.menu_open_rounded,
              ),
            ),
          Expanded(
            child: Row(
              children: [
                _tab(
                  AndroidLive.home,
                  l10n.androidHome,
                  const Icon(Icons.grid_view_rounded, size: 16),
                ),
                if (_live.place == AndroidLive.whole)
                  _tab(
                    AndroidLive.whole,
                    l10n.navAndroid,
                    const Icon(Icons.smartphone_rounded, size: 16),
                  ),
                for (final app in _live.tabs)
                  _tab(
                    app.package,
                    app.label,
                    AndroidIcon(app.icon, size: 20),
                    closes: true,
                  ),
              ],
            ),
          ),
          Icon(
            Icons.circle,
            size: 9,
            color: switch (power) {
              AndroidPower.running => AppColor.statusTested,
              AndroidPower.starting => AppColor.statusFlaky,
              AndroidPower.failed => AppColor.statusBlocked,
              AndroidPower.off => AppColor.statusUntested,
            },
          ),
          const SizedBox(width: 6),
          Text(switch (power) {
            AndroidPower.running => l10n.androidRunning,
            AndroidPower.starting => l10n.androidStarting,
            _ => l10n.androidStopped,
          }, style: AppTextStyle(context).caption),
        ],
      ),
    );
  }

  // The bar (AN4).

  Widget _button(IconData icon, String label, VoidCallback? onPressed) =>
      IconButton(
        iconSize: 19,
        tooltip: label,
        onPressed: onPressed == null
            ? null
            : () {
                onPressed();
                // A click here took the keyboard from the game.
                _screen.currentState?.focus();
              },
        icon: Icon(icon),
      );

  Widget _bar() {
    final l10n = context.l10n;
    final shows = _playing && _live.screen != null;
    final runs = _live.power == AndroidPower.running;
    void press(int code) => _screen.currentState?.press(code);
    void tell(AndroidOrder order) => _add(AndroidEvent.tell(order));
    const gap = SizedBox(width: 24, child: Divider(height: 17));
    return SizedBox(
      width: 52,
      child: LayoutBuilder(
        // A window too short for it scrolls it.
        builder: (context, box) => SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    _button(
                      Icons.arrow_back_rounded,
                      l10n.androidBack,
                      shows ? () => press(158) : null,
                    ),
                    _button(
                      Icons.home_outlined,
                      l10n.androidHomeButton,
                      () => _choose(AndroidLive.whole),
                    ),
                    _button(
                      Icons.filter_none_rounded,
                      l10n.androidRecent,
                      shows ? () => tell(AndroidOrder.recent) : null,
                    ),
                    gap,
                    _button(
                      Icons.sports_esports_outlined,
                      l10n.androidControls,
                      shows && _live.controls != null
                          ? () => _editing == _live.place
                                ? setState(() => _editing = null)
                                : _screen.currentState?.controlsMenu()
                          : null,
                    ),
                    _button(
                      Icons.screen_rotation_rounded,
                      l10n.androidRotate,
                      shows ? () => tell(AndroidOrder.rotate) : null,
                    ),
                    _button(
                      Icons.vibration_rounded,
                      l10n.androidShake,
                      shows ? () => _screen.currentState?.shake() : null,
                    ),
                    gap,
                    _button(
                      Icons.volume_up_rounded,
                      l10n.androidLouder,
                      shows ? () => press(115) : null,
                    ),
                    _button(
                      Icons.volume_down_rounded,
                      l10n.androidQuieter,
                      shows ? () => press(114) : null,
                    ),
                    _button(
                      Icons.volume_off_rounded,
                      l10n.androidMute,
                      shows ? () => press(113) : null,
                    ),
                    gap,
                    _button(
                      Icons.photo_camera_outlined,
                      l10n.androidScreenshot,
                      shows
                          ? () => _add(const AndroidEvent.screenshot())
                          : null,
                    ),
                    _button(
                      Icons.folder_open_rounded,
                      l10n.androidFolder,
                      runs ? () => tell(AndroidOrder.folder) : null,
                    ),
                    _button(
                      Icons.install_mobile_rounded,
                      l10n.androidInstallShort,
                      widget.onInstall,
                    ),
                    _button(
                      Icons.fullscreen_rounded,
                      l10n.androidFullScreen,
                      () => menuChannel.invokeMethod<void>('toggleFullScreen'),
                    ),
                    _button(
                      Icons.open_in_new_rounded,
                      l10n.androidOwnWindow,
                      runs && !_live.window
                          ? () => _add(
                              AndroidEvent.open(
                                language: Localizations.localeOf(context)
                                    .languageCode,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
                Column(
                  children: [
                    _button(
                      Icons.memory_rounded,
                      l10n.androidTrim,
                      runs ? () => tell(AndroidOrder.trim) : null,
                    ),
                    IconButton(
                      iconSize: 19,
                      isSelected: _settings,
                      tooltip: l10n.androidSettings,
                      onPressed: () {
                        setState(() => _settings = !_settings);
                        _placeSideBar();
                        if (_settings) _add(const AndroidEvent.settings());
                      },
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<String, String> _controlsWords(AppL10n l10n) => {
    'button': l10n.androidControlsButton,
    'stick': l10n.androidControlsStick,
    'swipe': l10n.androidControlsSwipe,
    'look': l10n.androidControlsLook,
    'pad': l10n.androidControlsPad,
    'done': l10n.androidControlsDone,
    'undo': l10n.androidControlsUndo,
    'show': l10n.androidControlsShow,
    'empty': l10n.androidControlsEmpty,
    'key': l10n.androidControlsKey,
    'none': l10n.androidControlsNone,
    'press': l10n.androidControlsPress,
    'pressOrClick': l10n.androidControlsPressOrClick,
    'up': l10n.androidControlsUp,
    'left': l10n.androidControlsLeft,
    'down': l10n.androidControlsDown,
    'right': l10n.androidControlsRight,
    'lookKey': l10n.androidControlsLookKey,
    'size': l10n.androidControlsSize,
    'edit': l10n.androidControlsEdit,
    'use': l10n.androidControlsUse,
    'opacity': l10n.androidControlsOpacity,
    'macros': l10n.androidControlsMacros,
    'macro': l10n.androidControlsMacro,
    'record': l10n.androidControlsRecord,
    'recording': l10n.androidControlsRecording,
    'play': l10n.androidControlsPlay,
    'macroSave': l10n.androidControlsMacroSave,
    'macroText': l10n.androidControlsMacroText,
    'name': l10n.androidControlsName,
    'save': l10n.androidControlsSave,
    'cancel': l10n.androidControlsCancel,
    'import': l10n.androidControlsImport,
    'export': l10n.androidControlsExport,
    'importText': l10n.androidControlsImportText,
    'importFailed': l10n.androidControlsImportFailed,
    'reset': l10n.androidControlsReset,
    'resetText': l10n.androidControlsResetText,
    'zoom': l10n.androidControlsZoom,
    'zoomIn': l10n.androidControlsZoomIn,
    'zoomOut': l10n.androidControlsZoomOut,
    'zoomNote': l10n.androidControlsZoomNote,
    'skill': l10n.androidControlsSkill,
    'skillNote': l10n.androidControlsSkillNote,
    'taps': l10n.androidControlsTaps,
    'remove': l10n.androidControlsRemove,
    'space': l10n.androidControlsSpace,
    'leftClick': l10n.androidControlsLeftClick,
    'rightClick': l10n.androidControlsRightClick,
    'leftStick': l10n.androidControlsLeftStick,
    'rightStick': l10n.androidControlsRightStick,
    'dpad': l10n.androidControlsDpad,
    'lookNote': l10n.androidControlsLookNote,
    'swipeNote': l10n.androidControlsSwipeNote,
  };

  // Between them.

  Widget _message(List<Widget> children) => ColoredBox(
    color: Colors.black,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.lg,
          children: children,
        ),
      ),
    ),
  );

  Widget _words(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTextStyle(context).body?.copyWith(color: Colors.white),
  );

  Widget _area() {
    final l10n = context.l10n;
    if (_settings) return widget.settings;
    if (_live.window) {
      return _message([
        _words(l10n.androidInWindow),
        GradientButton(
          label: l10n.androidBring,
          onPressed: () => _add(const AndroidEvent.tell(AndroidOrder.hide)),
        ),
      ]);
    }
    if (_live.atHome) {
      return AndroidHome(
        apps: widget.status.apps,
        open: {for (final AndroidApp(:package) in _live.tabs) package},
        google: widget.status.google,
        onChoose: _choose,
        onClose: (package) =>
            _add(AndroidEvent.tell(AndroidOrder.close, package: package)),
        onUninstall: (package) =>
            _add(AndroidEvent.tell(AndroidOrder.uninstall, package: package)),
        onControls: (package) {
          setState(() => _editing = package);
          _choose(package);
        },
        onInstall: widget.onInstall,
      );
    }
    final waiting = _message([
      const CircularProgressIndicator(),
      _words(l10n.androidStartingLong),
    ]);
    return switch (_live.power) {
      AndroidPower.running => switch (_live.screen) {
        final socket? => AndroidScreen(
          key: _screen,
          socket: socket,
          turn: _live.turn,
          label: l10n.androidScreenLabel,
          hint: l10n.androidLeaveFullScreen,
          waiting: waiting,
          controls: _live.controls,
          writing: _live.writing,
          editing: _editing != null && _editing == _live.place,
          onEdit: () => setState(() => _editing = _live.place),
          onEdited: () => setState(() => _editing = null),
          words: _controlsWords(l10n),
        ),
        null => waiting,
      },
      AndroidPower.starting => waiting,
      _ => _message([
        _words(
          _live.power == AndroidPower.failed
              ? l10n.androidFailed
              : l10n.androidStoppedLong,
        ),
        if (_live.detail.isNotEmpty) _words(_live.detail),
        GradientButton(
          label: l10n.androidStart,
          onPressed: () => _choose(_live.place),
        ),
      ]),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = widget.state.error;
    final alone = _alone;
    return ListenableBuilder(
      listenable: sideBarHidden,
      builder: (context, _) => Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!alone) _tabs(),
              if (!alone && widget.progress != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: widget.progress,
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          error.localized(l10n),
                          style: AppTextStyle(context).body?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      CopyDetailsButton(error: error),
                    ],
                  ),
                ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _area()),
                    if (!alone) _bar(),
                  ],
                ),
              ),
            ],
          ),
          if (alone)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: MouseRegion(
                onEnter: (_) => setState(() => _peek = true),
                onExit: (_) => setState(() => _peek = false),
                child: _peek ? _tabs() : const SizedBox(height: 4),
              ),
            ),
        ],
      ),
    );
  }
}
