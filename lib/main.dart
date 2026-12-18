import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop_data.dart';

const _night = Color(0xFF090F29);
const _lavender = Color(0xFFC5B9FF);
const _mint = Color(0xFF8CE0CD);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OrbitHopApp());
}

class OrbitHopApp extends StatelessWidget {
  const OrbitHopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Orbit Hop',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _night,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _lavender,
          brightness: Brightness.dark,
        ),
        fontFamily: 'OrbitRoboto',
        useMaterial3: true,
      ),
      home: const OrbitHopGame(),
    );
  }
}

enum _Screen { splash, home, playing, paused, over }

enum _AstronautState { stand, fly }

enum _PlanetType {
  normal,
  freeze,
  bomb,
  mystery,
  diamondVault,
  turbo,
  shield,
  chaos,
  pulse,
  blackHole,
  toxic,
  shock,
  spike,
  doom,
}

class _Planet {
  _Planet({
    required this.index,
    required this.x,
    required this.y,
    required this.radius,
    required this.direction,
    required this.artIndex,
    this.type = _PlanetType.normal,
    this.mysteryMode = 0,
    this.mysteryPhase = 0,
    this.forkGroupId = 0,
    this.isForkTrap = false,
    this.forkRevealed = true,
    this.isMysteryChoice = false,
  }) : baseX = x,
       baseY = y;

  final int index;
  final double baseX;
  final double baseY;
  double x;
  double y;
  final double radius;
  final int direction;
  final int artIndex;
  final _PlanetType type;
  final int mysteryMode;
  final double mysteryPhase;
  final int forkGroupId;
  final bool isForkTrap;
  final bool isMysteryChoice;
  bool forkRevealed;
  bool forkHintRevealed = false;
  double pulseScale = 1.0;
  double rotation = 0;
  double angularVelocity = 0;
  double bombTimer = 3.0;
  double mysteryActiveTime = 0;
  int powerupMultiplier = 0;
  double powerupAngle = 0;
  bool powerupCollected = false;
  bool hasGem = false;
  double gemAngle = 0;
  bool gemCollected = false;

  double get visualScale {
    if (forkGroupId > 0) {
      if (!forkRevealed) return 1.0;
      if (type == _PlanetType.normal) return 1.185;
      if (type == _PlanetType.bomb) return 1.31;
      return pulseScale;
    }
    return (type == _PlanetType.normal ? 1.0 : 1.125) * pulseScale;
  }
}

class _Astronaut {
  _Astronaut(this.planet) : angle = -math.pi / 2, mode = _AstronautState.stand;

  _Planet planet;
  double angle;
  _AstronautState mode;
  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  _Planet? lastPlanet;
}

class _Star {
  const _Star(this.x, this.y, this.size, this.depth, this.phase);
  final double x;
  final double y;
  final double size;
  final double depth;
  final double phase;
}

class _CatchEffect {
  _CatchEffect({required this.x, required this.y, required this.multiplier});

  final double x;
  final double y;
  final int multiplier;
  double age = 0;
  static const double duration = 0.65;
}

class _TrailDot {
  _TrailDot({required this.x, required this.y});

  final double x;
  final double y;
  double age = 0;
  static const double duration = 0.28;
}

class OrbitHopGame extends StatefulWidget {
  const OrbitHopGame({super.key});

  @override
  State<OrbitHopGame> createState() => _OrbitHopGameState();
}

class _FrameSignal extends ChangeNotifier {
  void publish() => notifyListeners();
}

class _OrbitHopGameState extends State<OrbitHopGame>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _virtualWidth = 400;
  static const List<String> _planetAssets = [
    'planets/planet-06-ice.png',
    'planets/planet-03-purple-crater-moon.png',
    'planets/planet-09-pink-striped.png',
    'planets/planet-02-lava.png',
    'planets/planet-08-desert.png',
    'planets/planet-01-earth.png',
    'planets/planet-special-freeze.png',
    'planets/planet-bomb-clean.png',
    'planets/planet-special-mystery.png',
    'planets/planet-mystery-hidden.png',
    'planets/planet-special-diamond.png',
    'planets/planet-special-turbo.png',
    'planets/planet-special-shield.png',
    'planets/planet-special-chaos.png',
    'planets/planet-special-pulse.png',
    'planets/planet-special-blackhole.png',
    'planets/planet-trap-toxic.png',
    'planets/planet-trap-shock.png',
    'planets/planet-trap-spike.png',
    'planets/planet-trap-doom.png',
  ];
  static const List<String> _bombFrames = [
    'planets/bomb-frame-0.png',
    'planets/bomb-frame-1.png',
    'planets/bomb-frame-2.png',
    'planets/bomb-frame-3.png',
    'planets/bomb-frame-4.png',
    'planets/bomb-frame-5.png',
  ];
  static const List<double> _planetSurfaceFactors = [
    0.945,
    0.926,
    0.974,
    0.912,
    0.922,
    0.922,
    0.818,
    0.845,
    0.827,
    1.106,
    1.082,
    1.101,
    1.106,
    1.059,
    1.111,
    1.106,
    1.097,
    1.101,
    0.945,
    1.073,
  ];
  static const Map<int, String> _powerupAssets = {
    2: 'sprites/powerup-x2.png',
    3: 'sprites/powerup-x3.png',
  };
  static const Map<String, String> _poses = {
    'idle': 'sprites/01-idle.png',
    'takeoff': 'sprites/02-takeoff.png',
    'orbit': 'sprites/03-orbit.png',
    'landing': 'sprites/04-landing.png',
    'miss': 'sprites/05-miss-tumble.png',
  };
  static const List<String> _interfaceAssets = [
    'sprites/orbit-hop-home-clean.png',
    'sprites/hud-best-trophy.png',
    'sprites/hud-scoreboard-reference.png',
    'sprites/hud-hop-reference.png',
    'sprites/settings-gear-smooth.png',
    'sprites/settings-panel-smooth.png',
    'sprites/pause-dialog.png',
    'sprites/game-over-dialog-reference.png',
    'sprites/ui-play-clean.png',
    'sprites/ui-home-clean.png',
    'sprites/ui-restart-clean.png',
    'sprites/ui-pause-clean.png',
    'sprites/gem.png',
    'sprites/gem-grey.png',
    'sprites/shop-icon.png',
    'sprites/hud-gem-pill.png',
    'sprites/shop-suits.png',
    'sprites/shop-trails.png',
    'sprites/shop-boost.png',
    'sprites/shop-btn-equip.png',
    'sprites/shop-btn-equipped.png',
    'sprites/shop-btn-price.png',
    'sprites/free-gems-dialog.png',
    'sprites/rewarded-ad-dialog.png',
    'sprites/btn-revive-gems.png',
    'sprites/btn-gems-earned.png',
    'sprites/btn-auto-hop.png',
    'sprites/badge-safe.png',
    'sprites/badge-trap.png',
    'sprites/btn-hint-ad.png',
    'sprites/banner-choose-planet.png',
  ];
  static const Map<String, int> _interfaceCacheWidths = {
    'sprites/settings-gear-smooth.png': 156,
    'sprites/hud-best-trophy.png': 564,
    'sprites/hud-scoreboard-reference.png': 1440,
    'sprites/hud-hop-reference.png': 690,
    'sprites/gem.png': 256,
    'sprites/gem-grey.png': 256,
    'sprites/shop-icon.png': 256,
    'sprites/hud-gem-pill.png': 512,
    'sprites/shop-suits.png': 935,
    'sprites/shop-trails.png': 890,
    'sprites/shop-boost.png': 890,
    'sprites/shop-btn-equip.png': 420,
    'sprites/shop-btn-equipped.png': 420,
    'sprites/shop-btn-price.png': 420,
    'sprites/free-gems-dialog.png': 768,
    'sprites/rewarded-ad-dialog.png': 905,
    'sprites/btn-revive-gems.png': 440,
    'sprites/btn-gems-earned.png': 420,
    'sprites/btn-auto-hop.png': 360,
    'sprites/badge-safe.png': 220,
    'sprites/badge-trap.png': 220,
    'sprites/btn-hint-ad.png': 420,
    'sprites/banner-choose-planet.png': 520,
  };

  double _astronautSize(double planetRadius) =>
      math.max(42.0, planetRadius * 1.42);

  double _astronautStandDistance(_Planet planet) {
    final factorIndex = (planet.forkGroupId > 0 && !planet.forkRevealed)
        ? 9
        : planet.artIndex;
    final surfaceFactor = _planetSurfaceFactors[factorIndex];
    final visibleSurfaceRadius =
        planet.radius * surfaceFactor * planet.visualScale;
    // The astronaut widget is width-constrained (0.62 * size) with BoxFit.contain,
    // so the 512x704 orbit sprite renders at 0.8525 * size tall and its boot
    // soles (y=647/704) sit 0.3572 * size below center; 0.328 tucks them
    // firmly onto the planet surface with no floating gap.
    final bootReach = _astronautSize(planet.radius) * .328;
    return visibleSurfaceRadius + bootReach;
  }

  Offset _astronautPositionOnPlanet(_Planet planet, double angle) {
    final distance = _astronautStandDistance(planet);
    return Offset(
      planet.x + math.cos(angle) * distance,
      planet.y + math.sin(angle) * distance,
    );
  }

  final math.Random _random = math.Random();
  final List<_Star> _stars = [];
  final Map<String, ui.Image> _decodedSprites = {};
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  final _FrameSignal _frameNotifier = _FrameSignal();
  late final Ticker _ticker;

  _Screen _screen = _Screen.splash;
  final ValueNotifier<bool> _assetsReadyNotifier = ValueNotifier<bool>(false);
  List<_Planet> _planets = [];
  _Astronaut? _astronaut;
  Duration? _lastTick;
  double _scale = 1;
  double _worldHeight = 700;
  double _cameraY = 0;
  double _time = 0;
  int _score = 0;
  int _best = 0;
  bool _newRecord = false;
  bool _assetsPrecached = false;
  bool _settingsOpen = false;
  bool _soundEnabled = true;
  bool _musicEnabled = true;
  bool _watchingAd = false;
  int _adSecondsLeft = 0;
  Timer? _adTimer;
  int _nextPowerupPlanetIndex = 10;
  int _nextSpecialPlanetIndex = 7;
  int _nextGemPlanetIndex = 5;
  int _autoHopsRemaining = 0;
  int _gems = 0;
  int _runCollectedGems = 0;
  int _runMilestoneGems = 0;
  bool _milestoneGemsAwarded = false;
  bool _shopOpen = false;
  bool _freeGemsOpen = false;
  bool _watchingGemAd = false;
  bool _watchingHintAd = false;
  int _nextForkPlanetIndex = 5;
  int _forkGroupCounter = 0;
  bool _hasShield = false;
  int _bonusScore = 0;
  int _dailyAdGemsClaimed = 0;
  String _dailyAdGemsDate = '';
  int _shopTab = 0;
  final ScrollController _suitsScrollController = ScrollController();
  final Set<String> _ownedSkins = {'classic'};
  String _equippedSkinId = 'classic';
  final Set<String> _ownedTrails = {'cyan'};
  String _equippedTrailId = 'cyan';
  int _headStartCharges = 0;
  final ValueNotifier<int> _scoreNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _autoHopsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _gemsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _showTapHintNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<int> _forkUiNotifier = ValueNotifier<int>(0);
  double _autoHopTimer = 0;
  bool _autoHopFlight = false;
  double _trailEmitAccum = 0;
  final List<_CatchEffect> _catchEffects = [];
  final List<_TrailDot> _trailDots = [];
  _Planet? _bombExplodingPlanet;
  double _bombExplodeAge = 0;
  _Planet? _trapRevealingPlanet;
  double _trapRevealAge = 0;

  late final AudioPlayer _bgmPlayer;
  late final AudioPlayer _freezeLoopPlayer;
  late final AudioPlayer _mysteryLoopPlayer;
  final Map<String, AudioPlayer> _sfxPlayers = {};
  int _lastClickMs = 0;
  int _specialLoopOpId = 0;
  Future<void> _specialLoopQueue = Future.value();
  Future<void> _bgmQueue = Future.value();
  bool _bgmStarted = false;

  double get _rotationSpeed {
    if (_score <= 20) {
      return 1.1 + _score * 0.055;
    }
    return math.min(2.2 + (_score - 20) * 0.02, 3.8);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initAudio();
    _ticker = createTicker(_tick)..start();
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]),
    );
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    _loadBest();
    _seedStars();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _adTimer?.cancel();
    _ticker.dispose();
    _frameNotifier.dispose();
    _scoreNotifier.dispose();
    _autoHopsNotifier.dispose();
    _gemsNotifier.dispose();
    _showTapHintNotifier.dispose();
    _forkUiNotifier.dispose();
    _assetsReadyNotifier.dispose();
    _suitsScrollController.dispose();
    unawaited(_bgmPlayer.dispose());
    unawaited(_freezeLoopPlayer.dispose());
    unawaited(_mysteryLoopPlayer.dispose());
    for (final player in _sfxPlayers.values) {
      unawaited(player.dispose());
    }
    _sfxPlayers.clear();
    for (final image in _decodedSprites.values) {
      image.dispose();
    }
    _decodedSprites.clear();
    super.dispose();
  }

  static const List<String> _lowLatencySfxAssets = [
    'sounds/click.mp3',
    'sounds/jump.mp3',
    'sounds/land.ogg',
  ];

  static const List<String> _mediaSfxAssets = [
    'sounds/powerup.mp3',
    'sounds/gem_catch.wav',
    'sounds/shop_buy.wav',
    'sounds/explosion.mp3',
    'sounds/gameover.mp3',
    'sounds/special_diamond.wav',
    'sounds/special_turbo.wav',
    'sounds/special_shield.wav',
    'sounds/special_chaos.wav',
    'sounds/special_pulse.wav',
    'sounds/trap_toxic.wav',
    'sounds/trap_shock.wav',
    'sounds/trap_spike.wav',
    'sounds/trap_doom.wav',
    'sounds/trap_blackhole.wav',
  ];

  static const List<String> _sfxAssets = [
    ..._lowLatencySfxAssets,
    ..._mediaSfxAssets,
  ];

  static final AudioContext _bgmAudioContext = AudioContext(
    android: AudioContextAndroid(
      contentType: AndroidContentType.music,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.gain,
    ),
  );

  static final AudioContext _sfxAudioContext = AudioContext(
    android: AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  void _initAudio() {
    final sharedCache = AudioCache(prefix: '');
    _bgmPlayer = AudioPlayer()..audioCache = sharedCache;
    _freezeLoopPlayer = AudioPlayer()..audioCache = sharedCache;
    _mysteryLoopPlayer = AudioPlayer()..audioCache = sharedCache;
    for (final asset in _sfxAssets) {
      _sfxPlayers[asset] = AudioPlayer()..audioCache = sharedCache;
    }

    unawaited(() async {
      try {
        await sharedCache.loadAll([
          ..._sfxAssets,
          'sounds/freeze.mp3',
          'sounds/mystery.mp3',
          'sounds/bgm_space.mp3',
        ]);
      } catch (_) {}

      try {
        await _bgmPlayer.setAudioContext(_bgmAudioContext);
        await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
        await _bgmPlayer.setVolume(0.26);
      } catch (_) {}

      try {
        await _freezeLoopPlayer.setAudioContext(_sfxAudioContext);
        await _freezeLoopPlayer.setReleaseMode(ReleaseMode.loop);
        await _freezeLoopPlayer.setVolume(0.78);
        await _freezeLoopPlayer.setSource(AssetSource('sounds/freeze.mp3'));
      } catch (_) {}

      try {
        await _mysteryLoopPlayer.setAudioContext(_sfxAudioContext);
        await _mysteryLoopPlayer.setReleaseMode(ReleaseMode.loop);
        await _mysteryLoopPlayer.setVolume(0.42);
        await _mysteryLoopPlayer.setSource(AssetSource('sounds/mystery.mp3'));
      } catch (_) {}

      for (final asset in _sfxAssets) {
        final player = _sfxPlayers[asset]!;
        final isLowLatency = _lowLatencySfxAssets.contains(asset);
        try {
          await player.setAudioContext(_sfxAudioContext);
          await player.setPlayerMode(
            isLowLatency ? PlayerMode.lowLatency : PlayerMode.mediaPlayer,
          );
          await player.setReleaseMode(ReleaseMode.stop);
          await player.setSource(AssetSource(asset));
        } catch (_) {}
      }
    }());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _bgmQueue = _bgmQueue.then((_) async {
        try {
          if (_bgmStarted) await _bgmPlayer.pause();
        } catch (_) {}
      });
      _stopSpecialLoop();
    } else if (state == AppLifecycleState.resumed) {
      if (_musicEnabled) {
        unawaited(_syncMusicState());
      }
      _syncSpecialLoopForCurrentPlanet();
    }
  }

  void _playSfx(String asset, {double volume = 0.85}) {
    if (!_soundEnabled) return;
    if (asset == 'sounds/click.mp3') {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastClickMs < 100) return;
      _lastClickMs = now;
    }
    final player = _sfxPlayers[asset];
    if (player == null) return;
    unawaited(() async {
      try {
        if (player.state == PlayerState.playing) {
          await player.stop();
        }
        await player.play(AssetSource(asset), volume: volume);
      } catch (_) {}
    }());
  }

  void _startSpecialLoop(String asset) {
    if (!_soundEnabled) return;
    final opId = ++_specialLoopOpId;
    final isFreeze = asset == 'sounds/freeze.mp3';
    final target = isFreeze ? _freezeLoopPlayer : _mysteryLoopPlayer;
    final other = isFreeze ? _mysteryLoopPlayer : _freezeLoopPlayer;
    final volume = isFreeze ? 0.78 : 0.42;
    _specialLoopQueue = _specialLoopQueue.then((_) async {
      if (opId != _specialLoopOpId) return;
      try {
        if (other.state != PlayerState.stopped) {
          await other.stop();
        }
        if (opId != _specialLoopOpId) return;
        if (target.state != PlayerState.stopped) {
          await target.stop();
        }
        if (opId != _specialLoopOpId) return;
        await target.play(AssetSource(asset), volume: volume);
      } catch (_) {}
    });
  }

  void _stopSpecialLoop() {
    final opId = ++_specialLoopOpId;
    _specialLoopQueue = _specialLoopQueue.then((_) async {
      if (opId != _specialLoopOpId) return;
      try {
        if (_freezeLoopPlayer.state != PlayerState.stopped) {
          await _freezeLoopPlayer.stop();
        }
        if (opId != _specialLoopOpId) return;
        if (_mysteryLoopPlayer.state != PlayerState.stopped) {
          await _mysteryLoopPlayer.stop();
        }
      } catch (_) {}
    });
  }

  void _syncSpecialLoopForCurrentPlanet() {
    final astronaut = _astronaut;
    if (!_soundEnabled ||
        _screen != _Screen.playing ||
        astronaut == null ||
        astronaut.mode != _AstronautState.stand) {
      _stopSpecialLoop();
      return;
    }
    if (astronaut.planet.type == _PlanetType.freeze) {
      _startSpecialLoop('sounds/freeze.mp3');
    } else if (astronaut.planet.type == _PlanetType.mystery) {
      _startSpecialLoop('sounds/mystery.mp3');
    } else {
      _stopSpecialLoop();
    }
  }

  Future<void> _syncMusicState() {
    _bgmQueue = _bgmQueue.then((_) async {
      try {
        if (_musicEnabled) {
          if (!_bgmStarted) {
            _bgmStarted = true;
            await _bgmPlayer.play(
              AssetSource('sounds/bgm_space.mp3'),
              volume: 0.26,
            );
          } else if (_bgmPlayer.state != PlayerState.playing) {
            await _bgmPlayer.resume();
          }
        } else if (_bgmStarted) {
          await _bgmPlayer.pause();
        }
      } catch (_) {
        // Web browsers may block audio before the first user gesture.
        _bgmStarted = false;
      }
    });
    return _bgmQueue;
  }

  void _ensureBgmStarted() {
    if (_musicEnabled && !_bgmStarted) {
      unawaited(_syncMusicState());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_assetsPrecached) return;
    _assetsPrecached = true;
    final precacheFutures = <Future<void>>[];
    final skinAssets = kShopSuits
        .map((s) => s.spriteAsset)
        .whereType<String>()
        .toList();
    for (final asset in [
      ..._planetAssets,
      ..._bombFrames,
      ..._poses.values,
      ...skinAssets,
      ..._powerupAssets.values,
      ..._interfaceAssets,
    ]) {
      final uiWidth = _interfaceCacheWidths[asset];
      final isPose = _poses.values.contains(asset);
      final isSkin = skinAssets.contains(asset);
      final ImageProvider provider = uiWidth != null
          ? ResizeImage(AssetImage(asset), width: uiWidth)
          : isPose
          ? ResizeImage(AssetImage(asset), width: 320, height: 440)
          : isSkin
          ? ResizeImage(AssetImage(asset), width: 320)
          : AssetImage(asset);
      precacheFutures.add(precacheImage(provider, context).catchError((_) {}));
    }
    unawaited(
      Future.wait([Future.wait(precacheFutures), _decodeGameSprites()])
          .whenComplete(() {
            if (mounted) {
              _assetsReadyNotifier.value = true;
            }
          }),
    );
  }

  @override
  void reassemble() {
    super.reassemble();
    unawaited(_decodeGameSprites());
  }

  Future<void> _decodeGameSprites() async {
    final skinAssets = kShopSuits
        .map((s) => s.spriteAsset)
        .whereType<String>()
        .toList();
    for (final asset in [
      ..._planetAssets,
      ..._bombFrames,
      ..._poses.values,
      ...skinAssets,
      ..._powerupAssets.values,
      'sprites/gem.png',
      'sprites/badge-safe.png',
      'sprites/badge-trap.png',
    ]) {
      if (_decodedSprites.containsKey(asset)) continue;
      try {
        final data = await rootBundle.load(asset);
        final isPose = _poses.values.contains(asset);
        final isSkin = skinAssets.contains(asset);
        final isPowerup = _powerupAssets.values.contains(asset);
        final isGem = asset == 'sprites/gem.png';
        final isBadge =
            asset == 'sprites/badge-safe.png' ||
            asset == 'sprites/badge-trap.png';
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(),
          targetWidth: (isPose || isSkin)
              ? 320
              : (isGem ? 256 : (isBadge ? 180 : (isPowerup ? 160 : 384))),
          targetHeight: isPose ? 440 : null,
        );
        final frame = await codec.getNextFrame();
        codec.dispose();
        if (mounted) {
          _decodedSprites[asset] = frame.image;
        } else {
          frame.image.dispose();
        }
      } catch (_) {
        // Fallback if an asset fails to decode early.
      }
    }
    if (mounted) {
      _frameNotifier.publish();
    }
  }

  Future<void> _loadBest() async {
    try {
      final value = await _preferences.getInt('orbitHopBest') ?? 0;
      final sound = await _preferences.getBool('orbitHopSound') ?? true;
      final music = await _preferences.getBool('orbitHopMusic') ?? true;
      final gems = await _preferences.getInt('orbitHopGems') ?? 0;
      final ownedSkins =
          await _preferences.getStringList('orbitHopOwnedSkins') ??
          const ['classic'];
      final equippedSkin =
          await _preferences.getString('orbitHopEquippedSkin') ?? 'classic';
      final ownedTrails =
          await _preferences.getStringList('orbitHopOwnedTrails') ??
          const ['cyan'];
      final equippedTrail =
          await _preferences.getString('orbitHopEquippedTrail') ?? 'cyan';
      final headStarts = await _preferences.getInt('orbitHopHeadStarts') ?? 0;
      final adDate =
          await _preferences.getString('orbitHopDailyAdDate') ?? '';
      final adCount = await _preferences.getInt('orbitHopDailyAdCount') ?? 0;
      final today = _todayDateKey();
      if (mounted) {
        setState(() {
          _best = math.max(_best, value);
          _soundEnabled = sound;
          _musicEnabled = music;
          _gems = math.max(0, gems);
          _gemsNotifier.value = _gems;
          _dailyAdGemsDate = today;
          _dailyAdGemsClaimed = adDate == today ? adCount.clamp(0, 4) : 0;
          _ownedSkins
            ..clear()
            ..add('classic')
            ..addAll(ownedSkins);
          _equippedSkinId = _isSkinOwned(equippedSkin)
              ? equippedSkin
              : 'classic';
          _ownedTrails
            ..clear()
            ..add('cyan')
            ..addAll(ownedTrails);
          _equippedTrailId = _isTrailOwned(equippedTrail)
              ? equippedTrail
              : 'cyan';
          _headStartCharges = math.max(0, headStarts);
        });
        unawaited(_syncMusicState());
      }
    } catch (_) {
      // The game remains playable if local storage is unavailable.
    }
  }

  String _todayDateKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<void> _saveDailyAdState() async {
    try {
      await _preferences.setInt('orbitHopGems', _gems);
      await _preferences.setString('orbitHopDailyAdDate', _dailyAdGemsDate);
      await _preferences.setInt('orbitHopDailyAdCount', _dailyAdGemsClaimed);
    } catch (_) {}
  }

  Future<void> _saveGems() async {
    try {
      await _preferences.setInt('orbitHopGems', _gems);
    } catch (_) {}
  }

  Future<void> _saveShopState() async {
    try {
      await _preferences.setInt('orbitHopGems', _gems);
      await _preferences.setStringList(
        'orbitHopOwnedSkins',
        _ownedSkins.toList(),
      );
      await _preferences.setString('orbitHopEquippedSkin', _equippedSkinId);
      await _preferences.setStringList(
        'orbitHopOwnedTrails',
        _ownedTrails.toList(),
      );
      await _preferences.setString('orbitHopEquippedTrail', _equippedTrailId);
      await _preferences.setInt('orbitHopHeadStarts', _headStartCharges);
    } catch (_) {}
  }

  void _seedStars() {
    _stars
      ..clear()
      ..addAll(
        List.generate(
          36,
          (_) => _Star(
            _random.nextDouble() * _virtualWidth,
            _random.nextDouble() * 1400,
            .6 + _random.nextDouble() * 1.4,
            .1 + _random.nextDouble() * .4,
            _random.nextDouble() * math.pi * 2,
          ),
        ),
      );
  }

  double _planetDrawExtent(double radius) => radius * 2.42 * .71;

  double _bottomHintClearanceVirtual() {
    final safeBottom = mounted ? MediaQuery.paddingOf(context).bottom : 0.0;
    return ((safeBottom + 64.0) / _scale).clamp(64.0, 130.0).toDouble();
  }

  double _cameraFocusY(double planetRadius) {
    final extent = _planetDrawExtent(planetRadius);
    final bottomClearance = _bottomHintClearanceVirtual();
    return math.max(extent + 140, _worldHeight - extent - bottomClearance);
  }

  _Planet _makePlanet(_Planet? previous) {
    final index = previous == null ? 0 : previous.index + 1;
    final radius = 50 + _random.nextDouble() * 12;
    final sideMargin = radius * 2.42 * .71 + 8;
    // Keep the standard 480..540 gap between planets constant on all phone sizes.
    final gap = previous == null ? 0.0 : 480.0 + _random.nextDouble() * 60.0;
    var type = _PlanetType.normal;
    var artIndex = _random.nextInt(6);
    while (previous != null && artIndex == previous.artIndex) {
      artIndex = _random.nextInt(6);
    }
    if (index == _nextSpecialPlanetIndex) {
      const specials = [
        _PlanetType.freeze,
        _PlanetType.mystery,
      ];
      var chosen = specials[_random.nextInt(specials.length)];
      if (previous != null && chosen == previous.type) {
        chosen = specials[(specials.indexOf(chosen) + 1) % specials.length];
      }
      type = chosen;
      artIndex = switch (type) {
        _PlanetType.freeze => 6,
        _PlanetType.bomb => 7,
        _PlanetType.mystery => 8,
        _PlanetType.normal => artIndex,
        _ => _artIndexForSpecial(type),
      };
      _nextSpecialPlanetIndex = index + 6 + _random.nextInt(3);
    }
    final planet = _Planet(
      index: index,
      x: previous == null
          ? _virtualWidth / 2
          : sideMargin +
                _random.nextDouble() * (_virtualWidth - sideMargin * 2),
      y: previous == null ? 0 : previous.y - gap,
      radius: radius,
      direction: previous == null ? 1 : -previous.direction,
      artIndex: artIndex,
      type: type,
      mysteryMode: _random.nextInt(5),
      mysteryPhase: _random.nextDouble() * math.pi * 2,
    );
    if (index == _nextPowerupPlanetIndex) {
      if (type == _PlanetType.normal) {
        planet.powerupMultiplier = _random.nextBool() ? 2 : 3;
        // Place on the bottom 180-degree hemisphere (0..pi) facing incoming hops.
        planet.powerupAngle = 0.15 + _random.nextDouble() * (math.pi - 0.30);
        _nextPowerupPlanetIndex = index + 10 + _random.nextInt(5);
      } else {
        // Never place X2/X3 on obstacle planets; defer to next normal planet.
        _nextPowerupPlanetIndex = index + 1;
      }
    }
    if (index == _nextGemPlanetIndex) {
      if (type == _PlanetType.normal && planet.powerupMultiplier == 0) {
        planet.hasGem = true;
        // Place on the bottom 180-degree hemisphere facing incoming hops.
        planet.gemAngle = 0.20 + _random.nextDouble() * (math.pi - 0.40);
        _nextGemPlanetIndex = index + 5 + _random.nextInt(3);
      } else {
        _nextGemPlanetIndex = index + 1;
      }
    }
    return planet;
  }

  Offset _powerupPosition(_Planet planet) {
    final surfaceRadius =
        planet.radius * _planetSurfaceFactors[planet.artIndex];
    final dist = surfaceRadius + 16.0;
    final angle = planet.powerupAngle + planet.rotation;
    return Offset(
      planet.x + math.cos(angle) * dist,
      planet.y + math.sin(angle) * dist,
    );
  }

  Offset _gemPosition(_Planet planet) {
    final surfaceRadius =
        planet.radius * _planetSurfaceFactors[planet.artIndex];
    final dist = surfaceRadius + 16.0;
    final angle = planet.gemAngle + planet.rotation;
    return Offset(
      planet.x + math.cos(angle) * dist,
      planet.y + math.sin(angle) * dist,
    );
  }

  int _artIndexForSpecial(_PlanetType type) {
    switch (type) {
      case _PlanetType.bomb:
        return 7;
      case _PlanetType.diamondVault:
        return 10;
      case _PlanetType.turbo:
        return 11;
      case _PlanetType.shield:
        return 12;
      case _PlanetType.chaos:
        return 13;
      case _PlanetType.pulse:
        return 14;
      case _PlanetType.blackHole:
        return 15;
      case _PlanetType.toxic:
        return 16;
      case _PlanetType.shock:
        return 17;
      case _PlanetType.spike:
        return 18;
      case _PlanetType.doom:
        return 19;
      default:
        return 0;
    }
  }

  void _appendNextStep(_Planet previous) {
    final nextIndex = previous.index + 1;
    if (nextIndex >= _nextForkPlanetIndex) {
      _nextForkPlanetIndex = nextIndex + 7;
      final groupId = ++_forkGroupCounter;
      final gap = 480.0 + _random.nextDouble() * 50.0;
      const forkRadius = 42.0;
      const positivePool = [
        _PlanetType.diamondVault,
        _PlanetType.turbo,
        _PlanetType.shield,
        _PlanetType.chaos,
        _PlanetType.pulse,
      ];
      const negativePool = [
        _PlanetType.blackHole,
        _PlanetType.toxic,
        _PlanetType.shock,
        _PlanetType.spike,
        _PlanetType.doom,
        _PlanetType.bomb,
      ];
      final isPositiveMystery = _random.nextBool();
      final mysteryType = isPositiveMystery
          ? positivePool[_random.nextInt(positivePool.length)]
          : negativePool[_random.nextInt(negativePool.length)];
      var normalArt = _random.nextInt(6);
      while (normalArt == previous.artIndex) {
        normalArt = _random.nextInt(6);
      }
      final mysteryOnLeft = _random.nextBool();
      final leftX = 76.0 + _random.nextDouble() * 10.0;
      final rightX = _virtualWidth - 76.0 - _random.nextDouble() * 10.0;
      final y = previous.y - gap;
      final dir = -previous.direction;
      final mysteryIsInstantTrap =
          mysteryType == _PlanetType.blackHole ||
          mysteryType == _PlanetType.toxic ||
          mysteryType == _PlanetType.shock ||
          mysteryType == _PlanetType.spike ||
          mysteryType == _PlanetType.doom;
      _planets.addAll([
        _Planet(
          index: nextIndex,
          x: leftX,
          y: y,
          radius: forkRadius,
          direction: dir,
          artIndex: mysteryOnLeft ? _artIndexForSpecial(mysteryType) : normalArt,
          type: mysteryOnLeft ? mysteryType : _PlanetType.normal,
          forkGroupId: groupId,
          isForkTrap: mysteryOnLeft && mysteryIsInstantTrap,
          forkRevealed: !mysteryOnLeft,
          isMysteryChoice: mysteryOnLeft,
        ),
        _Planet(
          index: nextIndex,
          x: rightX,
          y: y,
          radius: forkRadius,
          direction: -dir,
          artIndex: !mysteryOnLeft ? _artIndexForSpecial(mysteryType) : normalArt,
          type: !mysteryOnLeft ? mysteryType : _PlanetType.normal,
          forkGroupId: groupId,
          isForkTrap: !mysteryOnLeft && mysteryIsInstantTrap,
          forkRevealed: mysteryOnLeft,
          isMysteryChoice: !mysteryOnLeft,
        ),
      ]);
      _forkUiNotifier.value++;
      return;
    }
    _planets.add(_makePlanet(previous));
  }

  void _startGame() {
    _score = 0;
    _scoreNotifier.value = 0;
    _runCollectedGems = 0;
    _runMilestoneGems = 0;
    _milestoneGemsAwarded = false;
    if (_headStartCharges > 0) {
      _headStartCharges--;
      _autoHopsRemaining = kHeadStartHops;
      _autoHopTimer = 0.25;
      unawaited(_saveShopState());
    } else {
      _autoHopsRemaining = 0;
      _autoHopTimer = 0;
    }
    _autoHopsNotifier.value = _autoHopsRemaining;
    _showTapHintNotifier.value = true;
    _autoHopFlight = false;
    _trailEmitAccum = 0;
    _catchEffects.clear();
    _trailDots.clear();
    _bombExplodingPlanet = null;
    _bombExplodeAge = 0;
    _trapRevealingPlanet = null;
    _trapRevealAge = 0;
    _forkUiNotifier.value++;
    _stopSpecialLoop();
    _nextPowerupPlanetIndex = 10 + _random.nextInt(5);
    _nextSpecialPlanetIndex = 7 + _random.nextInt(3);
    _nextGemPlanetIndex = 5 + _random.nextInt(3);
    _nextForkPlanetIndex = 7;
    _forkGroupCounter = 0;
    _hasShield = false;
    _bonusScore = 0;
    _watchingHintAd = false;
    _forkUiNotifier.value++;
    _planets = [_makePlanet(null)];
    _appendNextStep(_planets.first);
    _astronaut = _Astronaut(_planets.first);
    _astronaut!.angle = -math.pi * 0.85;
    _astronaut!.planet.angularVelocity = _rotationSpeed;
    _cameraY = _astronaut!.planet.y - _cameraFocusY(_astronaut!.planet.radius);
    _newRecord = false;
    _screen = _Screen.playing;
    _lastTick = null;
    if (!_ticker.isActive) _ticker.start();
    setState(() {});
  }

  void _onTap() {
    final astronaut = _astronaut;
    if (_screen != _Screen.playing ||
        _autoHopsRemaining > 0 ||
        _bombExplodingPlanet != null ||
        _trapRevealingPlanet != null ||
        astronaut == null ||
        astronaut.mode != _AstronautState.stand) {
      return;
    }
    _showTapHintNotifier.value = false;
    _launchAstronaut();
  }

  void _launchAstronaut({bool isAuto = false}) {
    final astronaut = _astronaut;
    if (astronaut == null) return;
    if (_watchingAd && _watchingHintAd) return;
    final planet = astronaut.planet;
    final start = _astronautPositionOnPlanet(planet, astronaut.angle);
    astronaut.x = start.dx;
    astronaut.y = start.dy;
    final speed = isAuto ? 720.0 : 600.0;
    astronaut.vx = math.cos(astronaut.angle) * speed;
    astronaut.vy = math.sin(astronaut.angle) * speed;
    astronaut.lastPlanet = planet;
    astronaut.mode = _AstronautState.fly;
    _ensureBgmStarted();
    _stopSpecialLoop();
    _playSfx('sounds/jump.mp3', volume: isAuto ? 0.75 : 0.85);
    _autoHopFlight = isAuto;
    _trailEmitAccum = 0;
  }

  void _collectPowerup(_Planet planet, Offset starPos) {
    planet.powerupCollected = true;
    _autoHopsRemaining += planet.powerupMultiplier;
    _autoHopsNotifier.value = _autoHopsRemaining;
    _playSfx('sounds/powerup.mp3', volume: 0.9);
    _catchEffects.add(
      _CatchEffect(
        x: starPos.dx,
        y: starPos.dy,
        multiplier: planet.powerupMultiplier,
      ),
    );
  }

  void _collectGem(_Planet planet, Offset gemPos) {
    planet.gemCollected = true;
    _gems++;
    _runCollectedGems++;
    _gemsNotifier.value = _gems;
    unawaited(_saveGems());
    _playSfx('sounds/gem_catch.wav', volume: 0.78);
    _catchEffects.add(
      _CatchEffect(x: gemPos.dx, y: gemPos.dy, multiplier: 0),
    );
  }

  void _landOn(_Planet planet) {
    final astronaut = _astronaut!;
    final oldPlanet = astronaut.planet;
    if (astronaut.planet.isForkTrap) {
      final safeSibling = _planets.where(
        (p) =>
            p.forkGroupId == astronaut.planet.forkGroupId && !p.isForkTrap,
      );
      if (safeSibling.isNotEmpty) {
        astronaut.planet = safeSibling.first;
      } else if (astronaut.lastPlanet != null) {
        astronaut.planet = astronaut.lastPlanet!;
      }
    }
    if (!_planets.any((candidate) => candidate.index > astronaut.planet.index)) {
      _appendNextStep(astronaut.planet);
    }
    astronaut.mode = _AstronautState.stand;
    astronaut.planet = planet;
    astronaut.angle = math.atan2(
      astronaut.y - planet.y,
      astronaut.x - planet.x,
    );
    final attachedPosition = _astronautPositionOnPlanet(
      planet,
      astronaut.angle,
    );
    astronaut.x = attachedPosition.dx;
    astronaut.y = attachedPosition.dy;
    if (planet.powerupMultiplier > 0 && !planet.powerupCollected) {
      final starPos = _powerupPosition(planet);
      final dx = astronaut.x - starPos.dx;
      final dy = astronaut.y - starPos.dy;
      var angleDiff =
          (astronaut.angle - (planet.powerupAngle + planet.rotation)) %
          (math.pi * 2);
      if (angleDiff > math.pi) angleDiff -= math.pi * 2;
      if (angleDiff < -math.pi) angleDiff += math.pi * 2;
      if (dx * dx + dy * dy <= 38 * 38 || angleDiff.abs() <= 0.72) {
        _collectPowerup(planet, starPos);
      }
    }
    if (planet.hasGem && !planet.gemCollected) {
      final gemPos = _gemPosition(planet);
      final dx = astronaut.x - gemPos.dx;
      final dy = astronaut.y - gemPos.dy;
      var angleDiff =
          (astronaut.angle - (planet.gemAngle + planet.rotation)) %
          (math.pi * 2);
      if (angleDiff > math.pi) angleDiff -= math.pi * 2;
      if (angleDiff < -math.pi) angleDiff += math.pi * 2;
      if (dx * dx + dy * dy <= 38 * 38 || angleDiff.abs() <= 0.72) {
        _collectGem(planet, gemPos);
      }
    }
    if (planet.forkGroupId > 0) {
      for (final p in _planets) {
        if (p.forkGroupId == planet.forkGroupId) {
          p.forkRevealed = true;
        }
      }
    }
    if (planet.isForkTrap) {
      if (_hasShield) {
        _hasShield = false;
        _playSfx('sounds/special_shield.wav', volume: 0.9);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: 0),
        );
        final safeSibling = _planets.where(
          (p) => p.forkGroupId == planet.forkGroupId && !p.isForkTrap,
        );
        if (safeSibling.isNotEmpty) {
          final target = safeSibling.first;
          astronaut.planet = target;
          final safePos = _astronautPositionOnPlanet(target, astronaut.angle);
          astronaut.x = safePos.dx;
          astronaut.y = safePos.dy;
          planet = target;
        }
      } else {
        _stopSpecialLoop();
        final trapSfx = switch (planet.type) {
          _PlanetType.toxic => 'sounds/trap_toxic.wav',
          _PlanetType.shock => 'sounds/trap_shock.wav',
          _PlanetType.spike => 'sounds/trap_spike.wav',
          _PlanetType.doom => 'sounds/trap_doom.wav',
          _PlanetType.blackHole => 'sounds/trap_blackhole.wav',
          _ => 'sounds/explosion.mp3',
        };
        _playSfx(trapSfx, volume: 0.92);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: -1),
        );
        _trapRevealingPlanet = planet;
        _trapRevealAge = 0;
        _forkUiNotifier.value++;
        return;
      }
    }
    switch (planet.type) {
      case _PlanetType.freeze:
        _startSpecialLoop('sounds/freeze.mp3');
        break;
      case _PlanetType.mystery:
        _startSpecialLoop('sounds/mystery.mp3');
        break;
      case _PlanetType.diamondVault:
        _stopSpecialLoop();
        _gems += 4;
        _runCollectedGems += 4;
        _gemsNotifier.value = _gems;
        unawaited(_saveGems());
        _playSfx('sounds/special_diamond.wav', volume: 0.9);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: 0),
        );
        break;
      case _PlanetType.turbo:
        _stopSpecialLoop();
        _autoHopsRemaining += 2;
        _autoHopsNotifier.value = _autoHopsRemaining;
        _autoHopTimer = 0.08;
        _bonusScore += 2;
        _playSfx('sounds/special_turbo.wav', volume: 0.9);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: 2),
        );
        break;
      case _PlanetType.shield:
        _stopSpecialLoop();
        _hasShield = true;
        _playSfx('sounds/special_shield.wav', volume: 0.9);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: 0),
        );
        break;
      case _PlanetType.chaos:
        _stopSpecialLoop();
        _bonusScore += 3;
        _playSfx('sounds/special_chaos.wav', volume: 0.88);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: 3),
        );
        break;
      case _PlanetType.pulse:
        _stopSpecialLoop();
        _gems += 2;
        _runCollectedGems += 2;
        _gemsNotifier.value = _gems;
        unawaited(_saveGems());
        _bonusScore += 2;
        _playSfx('sounds/special_pulse.wav', volume: 0.88);
        _catchEffects.add(
          _CatchEffect(x: planet.x, y: planet.y, multiplier: 2),
        );
        break;
      case _PlanetType.blackHole:
      case _PlanetType.toxic:
      case _PlanetType.shock:
      case _PlanetType.spike:
      case _PlanetType.doom:
      case _PlanetType.normal:
      case _PlanetType.bomb:
        _stopSpecialLoop();
        _playSfx('sounds/land.ogg', volume: 0.85);
        break;
    }
    _autoHopFlight = false;
    if (_autoHopsRemaining > 0) {
      _autoHopTimer = 0.05;
    }
    if (planet.forkGroupId > 0 && !planet.isForkTrap) {
      _bonusScore += 1;
    }
    _score = planet.index + _bonusScore;
    _scoreNotifier.value = _score;
    if (_score > _best) {
      _best = _score;
      _newRecord = true;
      unawaited(_saveBest(_best));
    }
    if (!_planets.any((candidate) => candidate.index > planet.index)) {
      _appendNextStep(planet);
    }
    astronaut.lastPlanet = oldPlanet;
    _forkUiNotifier.value++;
  }

  void _gameOver({bool playGameOverSfx = true}) {
    if (_screen != _Screen.playing) return;
    _screen = _Screen.over;
    _ticker.stop();
    _stopSpecialLoop();
    if (playGameOverSfx) {
      _playSfx('sounds/gameover.mp3', volume: 0.9);
    }
    _newRecord = _score > _best;
    if (_newRecord) {
      _best = _score;
      unawaited(_saveBest(_best));
    }
    if (!_milestoneGemsAwarded) {
      _milestoneGemsAwarded = true;
      final distanceBonus = _score ~/ 10;
      final recordBonus = (_newRecord && _score >= 5) ? 2 : 0;
      _runMilestoneGems = distanceBonus + recordBonus;
      if (_runMilestoneGems > 0) {
        _gems += _runMilestoneGems;
        _gemsNotifier.value = _gems;
        unawaited(_saveGems());
      }
    }
  }

  Future<void> _saveBest(int score) async {
    try {
      await _preferences.setInt('orbitHopBest', score);
    } catch (_) {
      // Best score still stays available for this session.
    }
  }

  void _pause() {
    if (_screen != _Screen.playing) return;
    _screen = _Screen.paused;
    _ticker.stop();
    _stopSpecialLoop();
    setState(() {});
  }

  void _resume() {
    if (_screen != _Screen.paused) return;
    _screen = _Screen.playing;
    _lastTick = null;
    _ticker.start();
    _syncSpecialLoopForCurrentPlanet();
    setState(() {});
  }

  void _openFreeGemsDialog() {
    _playSfx('sounds/click.mp3', volume: 0.7);
    final today = _todayDateKey();
    setState(() {
      if (_dailyAdGemsDate != today) {
        _dailyAdGemsDate = today;
        _dailyAdGemsClaimed = 0;
      }
      _freeGemsOpen = true;
    });
  }

  void _watchAdForGem() {
    final today = _todayDateKey();
    if (_dailyAdGemsDate != today) {
      _dailyAdGemsDate = today;
      _dailyAdGemsClaimed = 0;
    }
    if (_watchingAd || _dailyAdGemsClaimed >= 4) return;
    _playSfx('sounds/click.mp3', volume: 0.7);
    _adTimer?.cancel();
    setState(() {
      _watchingAd = true;
      _watchingGemAd = true;
      _adSecondsLeft = 2;
    });
    _adTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_adSecondsLeft <= 1) {
        timer.cancel();
        _playSfx('sounds/shop_buy.wav', volume: 0.85);
        setState(() {
          _watchingAd = false;
          _watchingGemAd = false;
          _gems += 1;
          _gemsNotifier.value = _gems;
          _dailyAdGemsDate = _todayDateKey();
          _dailyAdGemsClaimed = (_dailyAdGemsClaimed + 1).clamp(0, 4);
        });
        unawaited(_saveDailyAdState());
      } else {
        setState(() => _adSecondsLeft--);
      }
    });
  }

  void _watchAdForForkHint() {
    final astronaut = _astronaut;
    if (_watchingAd || _screen != _Screen.playing || astronaut == null) return;
    final hasFork = _planets.any(
      (p) =>
          p.index > astronaut.planet.index &&
          p.forkGroupId > 0 &&
          !p.forkHintRevealed,
    );
    if (!hasFork) return;
    _playSfx('sounds/click.mp3', volume: 0.7);
    _adTimer?.cancel();
    setState(() {
      _watchingAd = true;
      _watchingHintAd = true;
      _adSecondsLeft = 2;
    });
    _adTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_adSecondsLeft <= 1) {
        timer.cancel();
        _playSfx('sounds/shop_buy.wav', volume: 0.85);
        setState(() {
          _watchingAd = false;
          _watchingHintAd = false;
          for (final p in _planets) {
            if (p.index > astronaut.planet.index && p.forkGroupId > 0) {
              p.forkHintRevealed = true;
              p.forkRevealed = true;
            }
          }
          _lastTick = null;
        });
      } else {
        setState(() => _adSecondsLeft--);
      }
    });
  }

  void _watchAdToRevive() {
    if (_watchingAd || _screen != _Screen.over) return;
    _adTimer?.cancel();
    setState(() {
      _watchingAd = true;
      _adSecondsLeft = 2;
    });
    _adTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_adSecondsLeft <= 1) {
        timer.cancel();
        _revive();
      } else {
        setState(() => _adSecondsLeft--);
      }
    });
  }

  void _reviveWithGems() {
    if (_watchingAd || _screen != _Screen.over || _gems < kGemReviveCost) {
      return;
    }
    _playSfx('sounds/powerup.mp3', volume: 0.85);
    _gems -= kGemReviveCost;
    _gemsNotifier.value = _gems;
    unawaited(_saveGems());
    _revive();
  }

  void _revive() {
    final astronaut = _astronaut;
    if (astronaut == null) {
      _watchingAd = false;
      _startGame();
      return;
    }
    if (astronaut.planet.isForkTrap) {
      final safeSibling = _planets.where(
        (p) =>
            p.forkGroupId == astronaut.planet.forkGroupId && !p.isForkTrap,
      );
      if (safeSibling.isNotEmpty) {
        astronaut.planet = safeSibling.first;
      } else if (astronaut.lastPlanet != null) {
        astronaut.planet = astronaut.lastPlanet!;
      }
    }
    if (!_planets.any((candidate) => candidate.index > astronaut.planet.index)) {
      _appendNextStep(astronaut.planet);
    }
    astronaut.mode = _AstronautState.stand;
    _Planet? next;
    for (final candidate in _planets) {
      if (candidate.index > astronaut.planet.index) {
        next = candidate;
        break;
      }
    }
    if (next != null) {
      final targetAngle = math.atan2(
        next.y - astronaut.planet.y,
        next.x - astronaut.planet.x,
      );
      final speedScale = astronaut.planet.type == _PlanetType.freeze
          ? 0.45
          : 1.0;
      final omega = _rotationSpeed * speedScale * astronaut.planet.direction;
      astronaut.angle = targetAngle - omega * 1.0;
    } else {
      astronaut.angle = -math.pi / 2;
    }
    final attachedPosition = _astronautPositionOnPlanet(
      astronaut.planet,
      astronaut.angle,
    );
    astronaut.x = attachedPosition.dx;
    astronaut.y = attachedPosition.dy;
    astronaut.vx = 0;
    astronaut.vy = 0;
    astronaut.planet.bombTimer = 3.0;
    _cameraY = astronaut.planet.y - _cameraFocusY(astronaut.planet.radius);
    _watchingAd = false;
    _adSecondsLeft = 0;
    _autoHopsRemaining = 0;
    _autoHopsNotifier.value = 0;
    _showTapHintNotifier.value = false;
    _autoHopTimer = 0;
    _autoHopFlight = false;
    _trailEmitAccum = 0;
    _catchEffects.clear();
    _trailDots.clear();
    _bombExplodingPlanet = null;
    _bombExplodeAge = 0;
    _trapRevealingPlanet = null;
    _trapRevealAge = 0;
    _forkUiNotifier.value++;
    unawaited(_sfxPlayers['sounds/explosion.mp3']?.stop() ?? Future.value());
    unawaited(_sfxPlayers['sounds/gameover.mp3']?.stop() ?? Future.value());
    _screen = _Screen.playing;
    _lastTick = null;
    if (!_ticker.isActive) _ticker.start();
    if (_musicEnabled) {
      unawaited(_syncMusicState());
    }
    _syncSpecialLoopForCurrentPlanet();
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final previous = _lastTick;
    _lastTick = elapsed;
    final oldScreen = _screen;
    final dt = previous == null
        ? 0.0
        : ((elapsed - previous).inMicroseconds / 1000000)
              .clamp(0.0, .05)
              .toDouble();
    if (_screen == _Screen.playing ||
        _screen == _Screen.home ||
        _screen == _Screen.splash) {
      _time += dt;
      if (_screen == _Screen.playing) _update(dt);
      if (mounted) {
        _frameNotifier.publish();
        if (oldScreen != _screen) {
          setState(() {});
        }
      }
    }
  }

  void _update(double dt) {
    for (final effect in _catchEffects) {
      effect.age += dt;
    }
    _catchEffects.removeWhere((effect) => effect.age >= _CatchEffect.duration);
    for (final dot in _trailDots) {
      dot.age += dt;
    }
    _trailDots.removeWhere((dot) => dot.age >= _TrailDot.duration);

    if (_trapRevealingPlanet != null) {
      _trapRevealAge += dt;
      final astro = _astronaut;
      if (astro != null) {
        final targetCamera =
            astro.planet.y - _cameraFocusY(astro.planet.radius);
        final cameraBlend = 1 - math.exp(-4.0 * dt);
        _cameraY += (targetCamera - _cameraY) * cameraBlend;
      }
      if (_trapRevealAge >= 1.2) {
        _trapRevealingPlanet = null;
        _trapRevealAge = 0;
        _gameOver(playGameOverSfx: false);
      }
      return;
    }

    if (_bombExplodingPlanet != null) {
      _bombExplodeAge += dt;
      if (_bombExplodeAge >= 0.55) {
        final exploding = _bombExplodingPlanet!;
        _bombExplodingPlanet = null;
        _bombExplodeAge = 0;
        if (_hasShield) {
          _hasShield = false;
          exploding.bombTimer = 3.0;
          _playSfx('sounds/powerup.mp3', volume: 0.85);
          _catchEffects.add(
            _CatchEffect(x: exploding.x, y: exploding.y, multiplier: 0),
          );
        } else {
          _gameOver();
        }
      }
      return;
    }

    final astronaut = _astronaut;
    if (astronaut == null) return;
    if (_watchingAd && _watchingHintAd) return;
    for (final planet in _planets) {
      final isOccupied =
          astronaut.mode == _AstronautState.stand &&
          identical(planet, astronaut.planet);
      var speedScale = planet.type == _PlanetType.freeze ? 0.45 : 1.0;
      var directionScale = 1;
      if (planet.type == _PlanetType.chaos && isOccupied) {
        planet.mysteryActiveTime += dt;
      } else if (planet.type == _PlanetType.pulse && isOccupied) {
        planet.mysteryActiveTime += dt;
        planet.pulseScale = 0.84 + 0.22 * math.sin(planet.mysteryActiveTime * 3.8);
        speedScale = 1.25;
      } else if (planet.type == _PlanetType.mystery && isOccupied) {
        planet.mysteryActiveTime += dt;
        final t = planet.mysteryActiveTime;
        final sideMargin = planet.radius * 2.42 * .71 + 8;
        final minX = sideMargin;
        final maxX = _virtualWidth - sideMargin;
        final midX = _virtualWidth / 2;
        final amp = math.max(1.0, (maxX - minX) / 2);
        final startPhase = math.asin(
          ((planet.baseX - midX) / amp).clamp(-1.0, 1.0),
        );
        switch (planet.mysteryMode) {
          case 0:
            // Smooth horizontal glide
            planet.x = midX + math.sin(startPhase + t * 2.1) * amp;
            break;
          case 1:
            // Fast erratic shake + glide
            planet.x =
                (midX +
                        math.sin(startPhase + t * 3.2) * amp +
                        math.sin(t * 28.0) * 8.0)
                    .clamp(minX, maxX)
                    .toDouble();
            planet.y = planet.baseY + math.cos(t * 31.0) * 5.0;
            break;
          case 2:
            // Asymmetric spin reversal (1.35s forward, 0.55s reverse) so it
            // surprises the player while always making net forward progress.
            final cycle = t % 1.9;
            directionScale = cycle < 1.35 ? 1 : -1;
            planet.x =
                (planet.baseX + math.sin(t * 2.6) * 28.0)
                    .clamp(minX, maxX)
                    .toDouble();
            break;
          case 3:
            // Figure-8 / infinity loop motion
            planet.x =
                (midX + math.sin(startPhase + t * 1.8) * (amp * 0.78))
                    .clamp(minX, maxX)
                    .toDouble();
            planet.y = planet.baseY + math.sin(t * 3.6) * 30.0;
            break;
          default:
            // Turbo speed surge (1.0x -> 2.25x) with gentle vertical bob
            speedScale = 1.0 + 1.25 * (0.5 + 0.5 * math.sin(t * 4.2));
            planet.y = planet.baseY + math.sin(t * 2.4) * 18.0;
            break;
        }
      }
      planet.angularVelocity = isOccupied
          ? (planet.type == _PlanetType.chaos
                ? math.cos(planet.mysteryActiveTime * 2.8) * 1.15
                : _rotationSpeed * speedScale * planet.direction * directionScale)
          : 0;
      if (isOccupied) {
        planet.rotation += planet.angularVelocity * dt;
        if (planet.type == _PlanetType.bomb) {
          planet.bombTimer -= dt;
          if (planet.bombTimer <= 0) {
            planet.bombTimer = 0;
            _bombExplodingPlanet = planet;
            _bombExplodeAge = 0;
            _playSfx('sounds/explosion.mp3', volume: 0.78);
            _catchEffects.add(
              _CatchEffect(x: planet.x, y: planet.y, multiplier: -1),
            );
            return;
          }
        }
      }
    }
    if (astronaut.mode == _AstronautState.stand) {
      if (_autoHopsRemaining > 0) {
        _Planet? next;
        for (final candidate in _planets) {
          if (candidate.index > astronaut.planet.index &&
              !candidate.isMysteryChoice &&
              !candidate.isForkTrap &&
              candidate.type != _PlanetType.bomb) {
            next = candidate;
            break;
          }
        }
        next ??= _planets.cast<_Planet?>().firstWhere(
              (c) =>
                  c!.index > astronaut.planet.index &&
                  !c.isForkTrap &&
                  c.type != _PlanetType.bomb,
              orElse: () => null,
            );
        next ??= _planets.cast<_Planet?>().firstWhere(
              (c) => c!.index > astronaut.planet.index,
              orElse: () => null,
            );
        if (_autoHopTimer > 0) {
          _autoHopTimer -= dt;
          astronaut.angle += astronaut.planet.angularVelocity * dt;
        } else if (next != null) {
          final targetAngle = math.atan2(
            next.y - astronaut.planet.y,
            next.x - astronaut.planet.x,
          );
          var diff = (targetAngle - astronaut.angle) % (math.pi * 2);
          if (diff > math.pi) diff -= math.pi * 2;
          if (diff < -math.pi) diff += math.pi * 2;
          final maxStep = 13.0 * dt;
          if (diff.abs() <= math.max(0.04, maxStep)) {
            astronaut.angle = targetAngle;
            _autoHopsRemaining--;
            _autoHopsNotifier.value = _autoHopsRemaining;
            _launchAstronaut(isAuto: true);
          } else {
            astronaut.angle += diff.sign * maxStep;
          }
        }
      } else if (astronaut.planet.type == _PlanetType.chaos) {
        final next = _planets.cast<_Planet?>().firstWhere(
              (c) =>
                  c!.index > astronaut.planet.index &&
                  !c.isMysteryChoice &&
                  !c.isForkTrap &&
                  c.type != _PlanetType.bomb,
              orElse: () => null,
            ) ??
            _planets.cast<_Planet?>().firstWhere(
              (c) => c!.index > astronaut.planet.index,
              orElse: () => null,
            );
        if (next != null) {
          final targetAngle = math.atan2(
            next.y - astronaut.planet.y,
            next.x - astronaut.planet.x,
          );
          final desiredAngle =
              targetAngle + math.sin(astronaut.planet.mysteryActiveTime * 2.8) * 0.42;
          var diff = (desiredAngle - astronaut.angle) % (math.pi * 2);
          if (diff > math.pi) diff -= math.pi * 2;
          if (diff < -math.pi) diff += math.pi * 2;
          astronaut.angle += diff * math.min(1.0, dt * 9.0);
        } else {
          astronaut.angle += astronaut.planet.angularVelocity * dt;
        }
      } else {
        astronaut.angle += astronaut.planet.angularVelocity * dt;
      }
    } else {
      final trailInterval = _autoHopFlight ? 0.016 : 0.032;
      _trailEmitAccum += dt;
      while (_trailEmitAccum >= trailInterval) {
        _trailEmitAccum -= trailInterval;
        _trailDots.add(_TrailDot(x: astronaut.x, y: astronaut.y));
      }
      const collisionSteps = 8;
      for (var step = 0; step < collisionSteps; step++) {
        astronaut.x += astronaut.vx * dt / collisionSteps;
        astronaut.y += astronaut.vy * dt / collisionSteps;
        _Planet? collision;
        for (final planet in _planets) {
          if (planet.index <= astronaut.planet.index ||
              identical(planet, astronaut.lastPlanet)) {
            continue;
          }
          if (planet.powerupMultiplier > 0 && !planet.powerupCollected) {
            final starPos = _powerupPosition(planet);
            final sdx = astronaut.x - starPos.dx;
            final sdy = astronaut.y - starPos.dy;
            final touchRadius = math.max(
              38.0,
              21.0 + _astronautSize(planet.radius) * 0.35,
            );
            if (sdx * sdx + sdy * sdy <= touchRadius * touchRadius) {
              _collectPowerup(planet, starPos);
              collision = planet;
              break;
            }
          }
          if (planet.hasGem && !planet.gemCollected) {
            final gemPos = _gemPosition(planet);
            final gdx = astronaut.x - gemPos.dx;
            final gdy = astronaut.y - gemPos.dy;
            final touchRadius = math.max(
              36.0,
              20.0 + _astronautSize(planet.radius) * 0.34,
            );
            if (gdx * gdx + gdy * gdy <= touchRadius * touchRadius) {
              _collectGem(planet, gemPos);
              collision = planet;
              break;
            }
          }
          final dx = astronaut.x - planet.x;
          final dy = astronaut.y - planet.y;
          final landingDistance = _astronautStandDistance(planet);
          if (dx * dx + dy * dy <= landingDistance * landingDistance) {
            collision = planet;
            break;
          }
        }
        if (collision != null) {
          _landOn(collision);
          break;
        }
      }
      final previous = astronaut.lastPlanet;
      final dx = previous == null ? 0.0 : astronaut.x - previous.x;
      final dy = previous == null ? 0.0 : astronaut.y - previous.y;
      if (astronaut.mode == _AstronautState.fly &&
          (astronaut.x < -10 ||
              astronaut.x > _virtualWidth + 10 ||
              astronaut.y > _cameraY + _worldHeight + 10 ||
              astronaut.y < _cameraY - 10 ||
              dx * dx + dy * dy > 562500)) {
        if (_hasShield && astronaut.lastPlanet != null) {
          _hasShield = false;
          final safePlanet = astronaut.lastPlanet!;
          astronaut.planet = safePlanet;
          astronaut.mode = _AstronautState.stand;
          final pos = _astronautPositionOnPlanet(safePlanet, astronaut.angle);
          astronaut.x = pos.dx;
          astronaut.y = pos.dy;
          astronaut.vx = 0;
          astronaut.vy = 0;
          _playSfx('sounds/powerup.mp3', volume: 0.85);
          _catchEffects.add(
            _CatchEffect(x: safePlanet.x, y: safePlanet.y, multiplier: 0),
          );
        } else {
          _gameOver();
        }
      }
    }
    final targetCamera =
        astronaut.planet.y - _cameraFocusY(astronaut.planet.radius);
    final cameraBlend = 1 - math.exp(-4.0 * dt);
    _cameraY += (targetCamera - _cameraY) * cameraBlend;
    _planets.removeWhere(
      (planet) =>
          planet.index < astronaut.planet.index &&
          !identical(planet, astronaut.lastPlanet) &&
          (planet.y - _cameraY) - _planetDrawExtent(planet.radius) >
              _worldHeight + 40,
    );
  }

  double _angleToNext() {
    final astronaut = _astronaut;
    if (astronaut == null) return math.pi;
    _Planet? next;
    for (final planet in _planets) {
      if (planet.index > astronaut.planet.index &&
          !planet.isMysteryChoice &&
          !planet.isForkTrap &&
          planet.type != _PlanetType.bomb) {
        next = planet;
        break;
      }
    }
    next ??= _planets.cast<_Planet?>().firstWhere(
          (p) =>
              p!.index > astronaut.planet.index &&
              !p.isForkTrap &&
              p.type != _PlanetType.bomb,
          orElse: () => null,
        );
    if (next == null) return math.pi;
    var delta =
        math.atan2(next.y - astronaut.planet.y, next.x - astronaut.planet.x) -
        astronaut.angle;
    while (delta > math.pi) {
      delta -= math.pi * 2;
    }
    while (delta < -math.pi) {
      delta += math.pi * 2;
    }
    return delta;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D28),
      body: LayoutBuilder(
        builder: (context, viewport) {
          final isWideScreen = viewport.maxWidth > 540;
          final contentWidth = isWideScreen ? 480.0 : viewport.maxWidth;
          final contentHeight = isWideScreen
              ? math.min(viewport.maxHeight, 960.0)
              : viewport.maxHeight;
          return Center(
            child: SizedBox(
              width: contentWidth,
              height: contentHeight,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _scale = math.min(
                    constraints.maxWidth / _virtualWidth,
                    constraints.maxHeight / 900.0,
                  );
                  _worldHeight = constraints.maxHeight / _scale;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(isWideScreen ? 30 : 0),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              isComplex: true,
                              painter: const _SpaceBackdropPainter(),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _StarFieldPainter(
                                stars: _stars,
                                scale: _scale,
                                height: _worldHeight,
                                cameraY: () => _cameraY,
                                time: () => _time,
                                repaint: _frameNotifier,
                              ),
                            ),
                          ),
                        ),
                        if (_screen != _Screen.home &&
                            _screen != _Screen.splash)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Center(
                                child: SizedBox(
                                  width: _virtualWidth * _scale,
                                  height: constraints.maxHeight,
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                  isComplex: true,
                                  painter: _GameWorldPainter(
                                    planets: () => _planets,
                                    astronaut: () => _astronaut,
                                    catchEffects: () => _catchEffects,
                                    trailDots: () => _trailDots,
                                    cameraY: () => _cameraY,
                                    time: () => _time,
                                    scale: _scale,
                                    virtualWidth: _virtualWidth,
                                    worldHeight: _worldHeight,
                                    isGameOver: () => _screen == _Screen.over,
                                    isAligned: () => _angleToNext().abs() < .2,
                                    astronautSize: _astronautSize,
                                    astronautPositionOnPlanet:
                                        _astronautPositionOnPlanet,
                                    planetAssets: _planetAssets,
                                    bombFrames: _bombFrames,
                                    bombExplodingPlanet: () =>
                                        _bombExplodingPlanet,
                                    bombExplodeAge: () => _bombExplodeAge,
                                    planetSurfaceFactors: _planetSurfaceFactors,
                                    powerupAssets: _powerupAssets,
                                    poses: _poses,
                                    decodedSprites: _decodedSprites,
                                    astronautColorFilter: () =>
                                        findAstronautSkin(
                                          _equippedSkinId,
                                        ).colorFilter,
                                    astronautSpriteAsset: () =>
                                        findAstronautSkin(
                                          _equippedSkinId,
                                        ).spriteAsset,
                                    trailStyle: () =>
                                        findTrailStyle(_equippedTrailId),
                                    hasShield: () => _hasShield,
                                    repaint: _frameNotifier,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ),
                        ),
                        if (_screen == _Screen.playing)
                          Positioned.fill(
                            child: Listener(
                              behavior: HitTestBehavior.translucent,
                              onPointerDown: (_) => _onTap(),
                            ),
                          ),
                        if (_screen == _Screen.playing) _tapHint(),
                        if (_screen == _Screen.playing) _gameHud(),
                        if (_screen == _Screen.playing) _autoHopBadge(),
                        if (_screen == _Screen.playing) _forkHudOverlay(),
                        if (_screen == _Screen.home ||
                            _screen == _Screen.splash)
                          _homeScreen(),
                        if (_screen == _Screen.paused) _pauseScreen(),
                        if (_screen == _Screen.over) _gameOverScreen(),
                        if (_shopOpen) _shopDialog(),
                        if (_freeGemsOpen) _freeGemsDialog(),
                        if (_screen == _Screen.splash) _splashScreen(),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _forkHudOverlay() {
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final hudTop = math.max(6.0, safeTop - 6);

    return Positioned.fill(
      child: ValueListenableBuilder<int>(
        valueListenable: _forkUiNotifier,
        builder: (context, _, _) {
          final astronaut = _astronaut;
          if (astronaut == null) return const SizedBox.shrink();
          final forkPlanets = _planets
              .where((p) => p.index > astronaut.planet.index && p.forkGroupId > 0)
              .toList();
          if (forkPlanets.isEmpty) return const SizedBox.shrink();
          final hintRevealed = forkPlanets.every((p) => p.forkHintRevealed);

          return LayoutBuilder(
            builder: (context, constraints) {
              final hudWidth = math
                  .min(constraints.maxWidth * .64, 248.0)
                  .toDouble();
              final hudHeight = hudWidth / 3;
              final bannerW = math
                  .min(constraints.maxWidth * 0.36, 142.0)
                  .toDouble();
              final bannerH = bannerW * (262 / 999);
              final btnW = math
                  .min(constraints.maxWidth * 0.34, 136.0)
                  .toDouble();
              final btnH = btnW * (236 / 735);
              return Stack(
                children: [
                  Positioned(
                    top: hudTop + hudHeight + 8,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Image.asset(
                          'sprites/banner-choose-planet.png',
                          width: bannerW,
                          height: bannerH,
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                          cacheWidth: _interfaceCacheWidths[
                              'sprites/banner-choose-planet.png'],
                        ),
                      ),
                    ),
                  ),
                  if (!hintRevealed && _autoHopsRemaining <= 0)
                    Positioned(
                      bottom: math.max(18.0, safeBottom + 12),
                      left: 0,
                      right: 0,
                      child: Center(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _watchAdForForkHint,
                          child: Image.asset(
                            'sprites/btn-hint-ad.png',
                            width: btnW,
                            height: btnH,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.high,
                            cacheWidth:
                                _interfaceCacheWidths['sprites/btn-hint-ad.png'],
                          ),
                        ),
                      ),
                    ),
                  if (_watchingAd && _watchingHintAd)
                    _reviveAdOverlay(
                      subtitle: 'Revealing Safe Planet in $_adSecondsLeft...',
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _autoHopBadge() {
    final safeTop = MediaQuery.paddingOf(context).top;
    final hudTop = math.max(6.0, safeTop - 6);
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final badgeWidth = math
                .min(constraints.maxWidth * .64, 248.0)
                .toDouble();
            final badgeHeight = badgeWidth / 3;
            return Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: hudTop + badgeHeight + 8),
                child: ValueListenableBuilder<int>(
                  valueListenable: _autoHopsNotifier,
                  builder: (context, remaining, child) {
                    if (remaining <= 0) return const SizedBox.shrink();
                    final pillW = math
                        .min(constraints.maxWidth * 0.24, 96.0)
                        .toDouble();
                    final pillH = pillW * (198 / 684);
                    return SizedBox(
                      width: pillW,
                      height: pillH,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'sprites/btn-auto-hop.png',
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.high,
                            cacheWidth: _interfaceCacheWidths[
                                'sprites/btn-auto-hop.png'],
                          ),
                          Positioned(
                            left: pillW * 0.14,
                            right: pillW * 0.14,
                            top: pillH * 0.22,
                            bottom: pillH * 0.22,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'AUTO HOP x$remaining',
                                  style: TextStyle(
                                    fontFamily: 'OrbitRoboto',
                                    fontSize: pillH * 0.44,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.6,
                                    color: Colors.white,
                                    shadows: const [
                                      Shadow(
                                        color: Color(0xAA032266),
                                        offset: Offset(0, 1.5),
                                        blurRadius: 2,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _gameHud() {
    final safeTop = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: math.max(6.0, safeTop - 6),
      left: 0,
      right: 0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPad = (constraints.maxWidth * .038)
              .clamp(10.0, 22.0)
              .toDouble();
          final innerWidth = math.max(
            200.0,
            constraints.maxWidth - horizontalPad * 2,
          );
          final badgeWidth = math.min(innerWidth * .54, 226.0).toDouble();
          final badgeHeight = badgeWidth / 3;
          final pauseSize = (badgeHeight * .66).clamp(36.0, 48.0).toDouble();
          final gemHeight = math
              .min(pauseSize * .76, (innerWidth - badgeWidth - pauseSize - 18) / (512 / 180))
              .clamp(22.0, 36.0)
              .toDouble();
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            child: RepaintBoundary(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: SizedBox(
                  width: innerWidth,
                  child: Row(
                    children: [
                      SizedBox(
                        width: badgeWidth,
                        height: badgeHeight,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'sprites/hud-scoreboard-reference.png',
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.high,
                              cacheWidth: 1440,
                            ),
                            Positioned(
                              left: badgeWidth * .276,
                              top: badgeHeight * .32,
                              width: badgeWidth * .19,
                              height: badgeHeight * .35,
                              child: ValueListenableBuilder<int>(
                                valueListenable: _scoreNotifier,
                                builder: (context, score, _) =>
                                    _referenceHudValue(
                                      score.toString().padLeft(2, '0'),
                                      badgeHeight,
                                    ),
                              ),
                            ),
                            Positioned(
                              left: badgeWidth * .765,
                              top: badgeHeight * .32,
                              width: badgeWidth * .17,
                              height: badgeHeight * .35,
                              child: ValueListenableBuilder<int>(
                                valueListenable: _scoreNotifier,
                                builder: (context, _, _) => _referenceHudValue(
                                  _best.toString(),
                                  badgeHeight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      _gemHudPill(height: gemHeight, showPlus: false),
                      const SizedBox(width: 6),
                      _pauseButton('Pause game', _pause, size: pauseSize),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _gemHudPill({
    required double height,
    bool showPlus = true,
    VoidCallback? onTap,
  }) {
    final pillHeight = height.clamp(22.0, 54.0);
    final pillWidth = pillHeight * (512 / 180);
    final body = ValueListenableBuilder<int>(
      valueListenable: _gemsNotifier,
      builder: (context, gems, _) {
        return SizedBox(
          width: pillWidth,
          height: pillHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'sprites/hud-gem-pill.png',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                cacheWidth: 512,
              ),
              Positioned(
                left: pillWidth * 0.305,
                top: pillHeight * 0.23,
                width: pillWidth * 0.425,
                height: pillHeight * 0.53,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          '$gems',
                          style: TextStyle(
                            fontFamily: 'OrbitRoboto',
                            fontSize: pillHeight * 0.46,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            foreground: Paint()
                              ..style = PaintingStyle.stroke
                              ..strokeWidth = pillHeight * 0.12
                              ..color = const Color(0xFF072578),
                          ),
                        ),
                        Text(
                          '$gems',
                          style: TextStyle(
                            fontFamily: 'OrbitRoboto',
                            fontSize: pillHeight * 0.46,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (showPlus)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _openFreeGemsDialog,
                  ),
                ),
            ],
          ),
        );
      },
    );
    if (onTap == null) return body;
    return Semantics(
      button: true,
      label: 'Open Space Shop',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _ensureBgmStarted();
          _playSfx('sounds/click.mp3', volume: 0.8);
          onTap();
        },
        child: body,
      ),
    );
  }

  Widget _referenceHudValue(
    String value,
    double badgeHeight, {
    double fontScale = .275,
    double outlineScale = .045,
  }) => FittedBox(
    fit: BoxFit.contain,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: 'OrbitRoboto',
            fontSize: badgeHeight * fontScale,
            fontWeight: FontWeight.w900,
            height: 1,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = badgeHeight * outlineScale
              ..color = const Color(0xFF082F91),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'OrbitRoboto',
            color: Colors.white,
            fontSize: badgeHeight * fontScale,
            fontWeight: FontWeight.w900,
            height: 1,
            shadows: const [
              Shadow(
                color: Color(0xCC061C61),
                offset: Offset(0, 3),
                blurRadius: 2,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _pauseButton(String label, VoidCallback action, {double size = 46}) =>
      SizedBox(
        width: size,
        height: size,
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                _ensureBgmStarted();
                _playSfx('sounds/click.mp3', volume: 0.8);
                action();
              },
              customBorder: const CircleBorder(),
              child: Ink(
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('sprites/ui-pause-clean.png'),
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _tapHint() {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final hopWidth = math
                .min(constraints.maxWidth * .28, 130.0)
                .toDouble();
            return ValueListenableBuilder<bool>(
              valueListenable: _showTapHintNotifier,
              builder: (context, visible, child) => AnimatedOpacity(
                opacity: visible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                child: child,
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: safeBottom + 14),
                  child: SizedBox(
                    width: hopWidth,
                    child: RepaintBoundary(
                      child: Image.asset(
                        'sprites/hud-hop-reference.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        cacheWidth: 690,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Splash Screen Widget ────────────────────────────────────────────────────

  Widget _splashScreen() {
    return Positioned.fill(
      child: _SplashScreenWidget(
        assetsReadyListenable: _assetsReadyNotifier,
        onComplete: () {
          if (!mounted || _screen != _Screen.splash) return;
          setState(() => _screen = _Screen.home);
        },
      ),
    );
  }

  Widget _homeScreen() {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x4D090F29), Color(0x1A090F29), Color(0xB3090F29)],
            stops: [0, .43, 1],
          ),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.only(top: 4),
          child: LayoutBuilder(
            builder: (context, safe) {
              final horizontalPad = (safe.maxWidth * .045)
                  .clamp(12.0, 22.0)
                  .toDouble();
              final badgeWidth = math
                  .min(safe.maxWidth * .40, 168.0)
                  .toDouble();
              final playWidth = math
                  .min(safe.maxWidth * .58, safe.maxHeight * .25)
                  .clamp(160.0, 255.0)
                  .toDouble();
              final playHeight = playWidth / (590 / 266);
              const heroAspect = 1199 / 1312;
              return Stack(
                children: [
                  Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          4,
                          horizontalPad,
                          0,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: math.max(
                                200.0,
                                safe.maxWidth - horizontalPad * 2,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                _bestScoreBadge(width: badgeWidth),
                                const SizedBox(width: 8),
                                _gemHudPill(
                                  height: math.min(
                                    38.0,
                                    badgeWidth * 0.24,
                                  ),
                                  onTap: _openFreeGemsDialog,
                                ),
                                const SizedBox(width: 8),
                                _homeSettingsButton(badgeWidth: badgeWidth),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          14,
                          horizontalPad,
                          0,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _homeShopButton(
                            width: math.min(badgeWidth * 0.44, 62.0),
                          ),
                        ),
                      ),
                      if (_headStartCharges > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF1E9BFF), Color(0xFF0A66D6)],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFFFB422),
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              'HEAD START READY ×$_headStartCharges',
                              style: const TextStyle(
                                fontFamily: 'OrbitRoboto',
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, body) {
                            final maxHeroW = body.maxWidth * 1.12;
                            final maxHeroH =
                                (body.maxHeight - playHeight * .30) * .98;
                            final heroWidth = math
                                .min(maxHeroW, maxHeroH * heroAspect)
                                .clamp(180.0, maxHeroW)
                                .toDouble();
                            final heroHeight = heroWidth / heroAspect;
                            return Center(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: playHeight * .32,
                                ),
                                child: OverflowBox(
                                  maxWidth: heroWidth,
                                  maxHeight: heroHeight,
                                  child: SizedBox(
                                    width: heroWidth,
                                    height: heroHeight,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      alignment: Alignment.bottomCenter,
                                      children: [
                                        Positioned.fill(
                                          child: Image.asset(
                                            'sprites/orbit-hop-home-clean.png',
                                            fit: BoxFit.fill,
                                            filterQuality: FilterQuality.high,
                                          ),
                                        ),
                                        Positioned(
                                          bottom: -playHeight * .30,
                                          child: _homePlayButton(
                                            width: playWidth,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  if (_settingsOpen) _settingsDialog(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _homeSettingsButton({required double badgeWidth}) {
    final gearSize = (badgeWidth * 459 / 1504) * .82;
    final hitSize = math.max(44.0, gearSize + 8);
    return Semantics(
      button: true,
      label: 'Settings',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _ensureBgmStarted();
          _playSfx('sounds/click.mp3', volume: 0.8);
          setState(() => _settingsOpen = true);
        },
        child: SizedBox(
          width: hitSize,
          height: hitSize,
          child: Center(
            child: SizedBox(
              width: gearSize,
              height: gearSize,
              child: Image.asset(
                'sprites/settings-gear-smooth.png',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                cacheWidth: 156,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _homePlayButton({required double width}) =>
      _gamePillButton('PLAY', _startGame, width: width);

  Widget _homeShopButton({required double width}) => Semantics(
    button: true,
    label: 'Open Space Shop',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _ensureBgmStarted();
        _playSfx('sounds/click.mp3', volume: 0.8);
        setState(() => _shopOpen = true);
      },
      child: SizedBox(
        width: width,
        child: Image.asset(
          'sprites/shop-icon.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          cacheWidth: 256,
        ),
      ),
    ),
  );

  bool _isSkinOwned(String id) =>
      kUnlockAllSuitsForTesting || _ownedSkins.contains(id);

  bool _isTrailOwned(String id) =>
      kUnlockAllTrailsForTesting || _ownedTrails.contains(id);

  void _buyOrEquipSkin(AstronautSkin skin) {
    _playSfx('sounds/click.mp3', volume: 0.8);
    if (_isSkinOwned(skin.id)) {
      setState(() => _equippedSkinId = skin.id);
      unawaited(_saveShopState());
      return;
    }
    if (_gems < skin.cost) return;
    _playSfx('sounds/shop_buy.wav', volume: 0.85);
    setState(() {
      _gems -= skin.cost;
      _gemsNotifier.value = _gems;
      _ownedSkins.add(skin.id);
      _equippedSkinId = skin.id;
    });
    unawaited(_saveShopState());
  }

  void _buyOrEquipTrail(TrailStyle trail) {
    _playSfx('sounds/click.mp3', volume: 0.8);
    if (_isTrailOwned(trail.id)) {
      setState(() => _equippedTrailId = trail.id);
      unawaited(_saveShopState());
      return;
    }
    if (_gems < trail.cost) return;
    _playSfx('sounds/shop_buy.wav', volume: 0.85);
    setState(() {
      _gems -= trail.cost;
      _gemsNotifier.value = _gems;
      _ownedTrails.add(trail.id);
      _equippedTrailId = trail.id;
    });
    unawaited(_saveShopState());
  }

  void _buyHeadStart() {
    if (_gems < kHeadStartCost) return;
    _playSfx('sounds/shop_buy.wav', volume: 0.85);
    setState(() {
      _gems -= kHeadStartCost;
      _gemsNotifier.value = _gems;
      _headStartCharges++;
    });
    unawaited(_saveShopState());
  }

  Widget _shopDialog() => Positioned.fill(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: const Color(0xC8040818),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final aspect = _shopTab == 0 ? 935 / 973 : 890 / 933;
              final width = math
                  .min(
                    math.min(constraints.maxWidth * .95, 430.0),
                    constraints.maxHeight * .86 * aspect,
                  )
                  .toDouble();
              final height = width / aspect;
              final shopAsset = switch (_shopTab) {
                1 => 'sprites/shop-trails.png',
                2 => 'sprites/shop-boost.png',
                _ => 'sprites/shop-suits.png',
              };
              return Center(
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        shopAsset,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.high,
                        cacheWidth: _interfaceCacheWidths[shopAsset],
                      ),
                      Positioned(
                        left: width * 0.415,
                        top: height * 0.020,
                        width: width * 0.155,
                        height: height * 0.064,
                        child: ValueListenableBuilder<int>(
                          valueListenable: _gemsNotifier,
                          builder: (context, gems, _) => Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$gems',
                                style: TextStyle(
                                  fontFamily: 'OrbitRoboto',
                                  fontSize: height * 0.043,
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_shopTab == 0) ...[
                        Positioned(
                          left: width * 0.056,
                          top: height * 0.354,
                          width: width * 0.824,
                          height: height * 0.468,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF06379C),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: GridView.builder(
                              controller: _suitsScrollController,
                              padding: EdgeInsets.symmetric(
                                horizontal: width * 0.018,
                                vertical: height * 0.012,
                              ),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: width * 0.022,
                                    mainAxisSpacing: height * 0.016,
                                    childAspectRatio: 0.57,
                                  ),
                              itemCount: kShopSuits.length,
                              itemBuilder: (context, index) => _buildSuitCard(
                                skin: kShopSuits[index],
                                cardWidth: width * 0.245,
                                cardHeight: height * 0.43,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: width * 0.892,
                          top: height * 0.415,
                          width: width * 0.060,
                          height: height * 0.355,
                          child: _suitsScrollbarThumb(
                            trackHeight: height * 0.355,
                            thumbWidth: width * 0.060,
                          ),
                        ),
                        Positioned(
                          left: width * 0.892,
                          top: height * 0.352,
                          width: width * 0.060,
                          height: height * 0.058,
                          child: _settingsTapSpot('Scroll suits up', () {
                            if (!_suitsScrollController.hasClients) return;
                            _playSfx('sounds/click.mp3', volume: 0.6);
                            final target = math.max(
                              0.0,
                              _suitsScrollController.offset - height * 0.25,
                            );
                            unawaited(
                              _suitsScrollController.animateTo(
                                target,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                              ),
                            );
                          }),
                        ),
                        Positioned(
                          left: width * 0.892,
                          top: height * 0.770,
                          width: width * 0.056,
                          height: height * 0.055,
                          child: _settingsTapSpot('Scroll suits down', () {
                            if (!_suitsScrollController.hasClients) return;
                            _playSfx('sounds/click.mp3', volume: 0.6);
                            final maxExt = _suitsScrollController
                                .position
                                .maxScrollExtent;
                            final target = math.min(
                              maxExt,
                              _suitsScrollController.offset + height * 0.25,
                            );
                            unawaited(
                              _suitsScrollController.animateTo(
                                target,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                              ),
                            );
                          }),
                        ),
                      ],
                      if (_shopTab != 0)
                        Positioned(
                          left: width * 0.072,
                          top: height * 0.372,
                          width: width * 0.856,
                          height: height * 0.435,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF06379C),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: ListView(
                              padding: const EdgeInsets.all(6),
                              children: [
                                if (_shopTab == 1)
                                  for (final trail in kTrailStyles)
                                    _buildTrailRow(trail),
                                if (_shopTab == 2) ...[
                                  _buildHeadStartCard(),
                                  const SizedBox(height: 8),
                                  _buildEarnGemsInfoCard(),
                                ],
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        left: width * 0.06,
                        top: height * 0.23,
                        width: width * 0.29,
                        height: height * 0.11,
                        child: _settingsTapSpot('Suits tab', () {
                          _playSfx('sounds/click.mp3', volume: 0.7);
                          setState(() => _shopTab = 0);
                        }),
                      ),
                      Positioned(
                        left: width * 0.355,
                        top: height * 0.23,
                        width: width * 0.29,
                        height: height * 0.11,
                        child: _settingsTapSpot('Trails tab', () {
                          _playSfx('sounds/click.mp3', volume: 0.7);
                          setState(() => _shopTab = 1);
                        }),
                      ),
                      Positioned(
                        left: width * 0.65,
                        top: height * 0.23,
                        width: width * 0.29,
                        height: height * 0.11,
                        child: _settingsTapSpot('Boost tab', () {
                          _playSfx('sounds/click.mp3', volume: 0.7);
                          setState(() => _shopTab = 2);
                        }),
                      ),
                      Positioned(
                        left: width * 0.33,
                        top: height * 0.005,
                        width: width * 0.34,
                        height: height * 0.095,
                        child: _settingsTapSpot('Free gems', _openFreeGemsDialog),
                      ),
                      Positioned(
                        left: width * 0.84,
                        top: height * 0.09,
                        width: width * 0.15,
                        height: height * 0.15,
                        child: _settingsTapSpot('Close shop', () {
                          setState(() => _shopOpen = false);
                        }),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _suitsScrollbarThumb({
    required double trackHeight,
    required double thumbWidth,
  }) {
    final thumbH = trackHeight * 0.42;
    final travel = math.max(1.0, trackHeight - thumbH);
    return AnimatedBuilder(
      animation: _suitsScrollController,
      builder: (context, _) {
        double progress = 0.0;
        if (_suitsScrollController.hasClients &&
            _suitsScrollController.position.hasContentDimensions) {
          final maxExt = _suitsScrollController.position.maxScrollExtent;
          if (maxExt > 0) {
            progress = (_suitsScrollController.offset / maxExt).clamp(0.0, 1.0);
          }
        }
        final topOffset = travel * progress;
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragUpdate: (details) {
            if (!_suitsScrollController.hasClients ||
                !_suitsScrollController.position.hasContentDimensions) {
              return;
            }
            final maxExt = _suitsScrollController.position.maxScrollExtent;
            if (maxExt <= 0) return;
            final next = (_suitsScrollController.offset +
                    (details.delta.dy / travel) * maxExt)
                .clamp(0.0, maxExt);
            _suitsScrollController.jumpTo(next);
          },
          child: Stack(
            children: [
              Positioned(
                left: thumbWidth * 0.06,
                right: thumbWidth * 0.06,
                top: topOffset,
                height: thumbH,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF4BE8FF),
                        Color(0xFF06C4FF),
                        Color(0xFF0088F5),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xFF023996),
                      width: 1.6,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66001342),
                        offset: Offset(0, 2),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: EdgeInsets.only(
                        top: thumbWidth * 0.14,
                        left: thumbWidth * 0.16,
                        right: thumbWidth * 0.16,
                      ),
                      height: thumbWidth * 0.24,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSuitCard({
    required AstronautSkin skin,
    required double cardWidth,
    required double cardHeight,
  }) {
    final owned = _isSkinOwned(skin.id);
    final equipped = _equippedSkinId == skin.id;
    final canAfford = _gems >= skin.cost;
    final asset = skin.displayAsset;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _buyOrEquipSkin(skin),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(cardWidth * 0.20),
          border: Border.all(
            color: equipped
                ? const Color(0xFF16C94F)
                : owned
                ? const Color(0xFF0EA5E9)
                : const Color(0xFF2CB5FF),
            width: equipped ? 3.2 : 2.4,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x3A00164D),
              offset: Offset(0, 3),
              blurRadius: 5,
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(
          cardWidth * 0.06,
          cardHeight * 0.03,
          cardWidth * 0.06,
          cardHeight * 0.035,
        ),
        child: Column(
          children: [
            Expanded(
              child: asset != null
                  ? Image.asset(
                      asset,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      cacheWidth: 280,
                    )
                  : const SizedBox.shrink(),
            ),
            SizedBox(height: cardHeight * 0.025),
            _buildSuitCardBadge(
              skin: skin,
              owned: owned,
              equipped: equipped,
              canAfford: canAfford,
              cardWidth: cardWidth,
              cardHeight: cardHeight,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShopPillSprite({
    required bool owned,
    required bool equipped,
    required int cost,
    required double height,
    double? width,
  }) {
    if (equipped) {
      return SizedBox(
        width: width,
        height: height,
        child: Image.asset(
          'sprites/shop-btn-equipped.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          cacheWidth: 420,
        ),
      );
    }
    if (owned) {
      return SizedBox(
        width: width,
        height: height,
        child: Image.asset(
          'sprites/shop-btn-equip.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          cacheWidth: 420,
        ),
      );
    }
    final priceWidth = width ?? height * (420 / 174);
    final fontSize = height * 0.44;
    return SizedBox(
      width: priceWidth,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Image.asset(
              'sprites/shop-btn-price.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              cacheWidth: 420,
            ),
          ),
          Positioned(
            left: priceWidth * 0.42,
            right: priceWidth * 0.12,
            top: height * 0.16,
            bottom: height * 0.20,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Stack(
                  children: [
                    Text(
                      '$cost',
                      style: TextStyle(
                        fontFamily: 'OrbitRoboto',
                        fontSize: fontSize,
                        fontWeight: FontWeight.w900,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = math.max(2.6, fontSize * 0.24)
                          ..strokeJoin = StrokeJoin.round
                          ..color = const Color(0xFF041C5C),
                      ),
                    ),
                    Text(
                      '$cost',
                      style: TextStyle(
                        fontFamily: 'OrbitRoboto',
                        fontSize: fontSize,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuitCardBadge({
    required AstronautSkin skin,
    required bool owned,
    required bool equipped,
    required bool canAfford,
    required double cardWidth,
    required double cardHeight,
  }) {
    final badgeHeight = cardHeight * 0.185;
    final maxWidth = cardWidth * 0.88;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: maxWidth,
          height: badgeHeight,
          child: Center(
            child: _buildShopPillSprite(
              owned: owned,
              equipped: equipped,
              cost: skin.cost,
              height: badgeHeight,
              width: maxWidth,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrailRow(TrailStyle trail) {
    final owned = _isTrailOwned(trail.id);
    final equipped = _equippedTrailId == trail.id;
    final canAfford = _gems >= trail.cost;
    return _shopRowShell(
      equipped: equipped,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF0A1438),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: trail.primaryColor.withValues(alpha: 0.75),
            width: 1.6,
          ),
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _trailDotPreview(
                trail.isRainbow ? const Color(0xFFFF59B4) : trail.secondaryColor,
                8,
              ),
              const SizedBox(width: 3),
              _trailDotPreview(
                trail.isRainbow ? const Color(0xFFFFD60A) : trail.primaryColor,
                11,
              ),
              const SizedBox(width: 3),
              _trailDotPreview(
                trail.isRainbow ? const Color(0xFF38E4FF) : trail.primaryColor,
                14,
              ),
            ],
          ),
        ),
      ),
      title: trail.name,
      subtitle: owned
          ? (equipped ? 'Currently equipped' : 'Unlocked')
          : 'Flight particle trail',
      action: _shopActionButton(
        owned: owned,
        equipped: equipped,
        cost: trail.cost,
        canAfford: canAfford,
        onTap: () => _buyOrEquipTrail(trail),
      ),
    );
  }

  Widget _trailDotPreview(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 5)],
    ),
  );

  Widget _buildHeadStartCard() {
    final canAfford = _gems >= kHeadStartCost;
    final hasCharges = _headStartCharges > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF17348A), Color(0xFF0C1B4E)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasCharges ? const Color(0xFFFFC933) : const Color(0xFF3373FF),
          width: hasCharges ? 2.2 : 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: (hasCharges
                    ? const Color(0xFFFFB422)
                    : const Color(0xFF1D6BFF))
                .withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: const RadialGradient(
                colors: [Color(0xFF2048AD), Color(0xFF0A1438)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFC933), width: 1.8),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55FFB422),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Image.asset('sprites/powerup-x2.png', fit: BoxFit.contain),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        '2x Auto-Hop Start',
                        style: TextStyle(
                          fontFamily: 'OrbitRoboto',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Color(0xAA040A24),
                              offset: Offset(0, 1.5),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (hasCharges) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFE04D), Color(0xFFFF9500)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF072578),
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          '×$_headStartCharges',
                          style: const TextStyle(
                            fontFamily: 'OrbitRoboto',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF081B54),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  hasCharges
                      ? 'Ready for next run! Tap to stack more'
                      : 'Start next run with 2 auto-hops',
                  style: TextStyle(
                    fontFamily: 'OrbitRoboto',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: hasCharges
                        ? const Color(0xFFFFE074)
                        : const Color(0xFF9EC3FF),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canAfford ? _buyHeadStart : null,
            child: Opacity(
              opacity: canAfford ? 1.0 : 0.55,
              child: _buildShopPillSprite(
                owned: false,
                equipped: false,
                cost: kHeadStartCost,
                height: 36,
                width: 92,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEarnGemsInfoCard() => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF142D78), Color(0xFF0A163E)],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF3373FF), width: 1.8),
      boxShadow: const [
        BoxShadow(
          color: Color(0x331D6BFF),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset('sprites/gem.png', width: 18, height: 18),
            const SizedBox(width: 6),
            const Text(
              'HOW TO EARN DIAMONDS',
              style: TextStyle(
                fontFamily: 'OrbitRoboto',
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: Color(0xFF7CE8FF),
                shadows: [
                  Shadow(
                    color: Color(0xAA040A24),
                    offset: Offset(0, 1.5),
                    blurRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _earnGemTipRow(
          icon: Image.asset('sprites/gem.png', width: 18, height: 18),
          text: 'Catch glowing diamonds orbiting planets',
        ),
        const SizedBox(height: 6),
        _earnGemTipRow(
          icon: Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF47E4FF), Color(0xFF0088FF)],
              ),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF072578), width: 1.2),
            ),
            child: const Text(
              '+1',
              style: TextStyle(
                fontFamily: 'OrbitRoboto',
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          text: '+1 Bonus Diamond every 10 planets hopped',
        ),
        const SizedBox(height: 6),
        _earnGemTipRow(
          icon: Image.asset(
            'sprites/hud-best-trophy.png',
            width: 18,
            height: 18,
          ),
          text: '+2 Bonus Diamonds when you beat Best Score',
        ),
      ],
    ),
  );

  Widget _earnGemTipRow({required Widget icon, required String text}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF0A1438),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: const Color(0xFF23479E), width: 1.2),
        ),
        child: Row(
          children: [
            SizedBox(width: 22, child: Center(child: icon)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'OrbitRoboto',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFDCE8FF),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _shopRowShell({
    required bool equipped,
    required Widget leading,
    required String title,
    required String subtitle,
    required Widget action,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFF0E1D4D),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: equipped ? const Color(0xFFFFB422) : const Color(0xFF24408E),
        width: equipped ? 2.0 : 1.4,
      ),
    ),
    child: Row(
      children: [
        leading,
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'OrbitRoboto',
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontFamily: 'OrbitRoboto',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF9CB4EC),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        action,
      ],
    ),
  );

  Widget _shopActionButton({
    required bool owned,
    required bool equipped,
    required int cost,
    required bool canAfford,
    required VoidCallback onTap,
  }) {
    if (equipped) {
      return _buildShopPillSprite(
        owned: true,
        equipped: true,
        cost: cost,
        height: 32,
        width: 96,
      );
    }
    if (owned) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _buildShopPillSprite(
          owned: true,
          equipped: false,
          cost: cost,
          height: 32,
          width: 96,
        ),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: canAfford ? onTap : null,
      child: Opacity(
        opacity: canAfford ? 1.0 : 0.55,
        child: _buildShopPillSprite(
          owned: false,
          equipped: false,
          cost: cost,
          height: 36,
          width: 96,
        ),
      ),
    );
  }

  Widget _settingsDialog() => Positioned.fill(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: const Color(0xB8040818),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math
                .min(
                  math.min(constraints.maxWidth * .96, 470.0),
                  constraints.maxHeight * 1.38,
                )
                .toDouble();
            final height = width * 985 / 1449;
            return Center(
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'sprites/settings-panel-smooth.png',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.high,
                    ),
                    Positioned(
                      left: width * .61,
                      top: height * .30,
                      width: width * .28,
                      height: height * .17,
                      child: _settingsSwitch(
                        label: 'Sound',
                        enabled: _soundEnabled,
                        onChanged: (value) =>
                            _setSetting('orbitHopSound', value),
                      ),
                    ),
                    Positioned(
                      left: width * .61,
                      top: height * .50,
                      width: width * .28,
                      height: height * .17,
                      child: _settingsSwitch(
                        label: 'Music',
                        enabled: _musicEnabled,
                        onChanged: (value) =>
                            _setSetting('orbitHopMusic', value),
                      ),
                    ),
                    Positioned(
                      left: width * .28,
                      top: height * .68,
                      width: width * .45,
                      height: height * .22,
                      child: _settingsTapSpot(
                        'Back to home',
                        () => setState(() => _settingsOpen = false),
                      ),
                    ),
                    Positioned(
                      left: width * .81,
                      top: height * .02,
                      width: width * .17,
                      height: height * .22,
                      child: _settingsTapSpot(
                        'Close settings',
                        () => setState(() => _settingsOpen = false),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _settingsTapSpot(String label, VoidCallback action) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      _ensureBgmStarted();
      _playSfx('sounds/click.mp3', volume: 0.8);
      action();
    },
    child: Semantics(
      button: true,
      label: label,
      child: const SizedBox.expand(),
    ),
  );

  Widget _settingsSwitch({
    required String label,
    required bool enabled,
    required ValueChanged<bool> onChanged,
  }) => Semantics(
    button: true,
    toggled: enabled,
    label: '$label ${enabled ? 'on' : 'off'}',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!enabled),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOutCubic,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: enabled
                ? const [
                    Color(0xFF19BDF5),
                    Color(0xFF0873E8),
                    Color(0xFF0750C8),
                  ]
                : const [
                    Color(0xFFAEB8CA),
                    Color(0xFF8793A8),
                    Color(0xFF69768E),
                  ],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x6603194A),
              blurRadius: 3,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: enabled
                  ? const Color(0xFF063A9F)
                  : const Color(0xFF59657B),
              width: 1.5,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final knobSize = constraints.maxHeight - 6;
              return Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment(enabled ? -.20 : .20, 0),
                    child: Text(
                      enabled ? 'ON' : 'OFF',
                      style: TextStyle(
                        fontFamily: 'OrbitRoboto',
                        fontSize: constraints.maxHeight * .49,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        color: Colors.white,
                        shadows: const [
                          Shadow(
                            color: Color(0xBB062B79),
                            blurRadius: 1.5,
                            offset: Offset(0, 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeInOutCubic,
                    alignment: enabled
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      width: knobSize,
                      height: knobSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.white, Color(0xFFE1E9F8)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF14284D)
                                .withValues(alpha: .3),
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  void _setSetting(String key, bool value) {
    setState(() {
      if (key == 'orbitHopSound') _soundEnabled = value;
      if (key == 'orbitHopMusic') _musicEnabled = value;
    });
    _playSfx('sounds/click.mp3', volume: 0.8);
    if (key == 'orbitHopSound' && !value) {
      _stopSpecialLoop();
    }
    if (key == 'orbitHopMusic') {
      unawaited(_syncMusicState());
    }
    unawaited(_preferences.setBool(key, value));
  }

  Widget _bestScoreBadge({required double width}) {
    final height = width * 459 / 1504;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'sprites/hud-best-trophy.png',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
            cacheWidth: 564,
          ),
          Positioned(
            left: width * .785,
            top: height * .19,
            width: width * .15,
            height: height * .45,
            child: _referenceHudValue(
              '$_best',
              height,
              fontScale: .47,
              outlineScale: .065,
            ),
          ),
        ],
      ),
    );
  }

  Widget _gamePillButton(String label, VoidCallback action, {double? width}) {
    final String asset;
    final double aspectRatio;
    switch (label) {
      case 'PLAY':
        asset = 'sprites/ui-play-clean.png';
        aspectRatio = 590 / 266;
        break;
      case 'RESUME':
        asset = 'sprites/ui-resume-clean.png';
        aspectRatio = 578 / 266;
        break;
      case 'RESTART':
        asset = 'sprites/ui-restart-clean.png';
        aspectRatio = 542 / 270;
        break;
      case 'RETRY':
        asset = 'sprites/ui-retry-clean.png';
        aspectRatio = 477 / 270;
        break;
      case 'HOME':
        asset = 'sprites/ui-home-clean.png';
        aspectRatio = 492 / 270;
        break;
      default:
        asset = 'sprites/ui-play-clean.png';
        aspectRatio = 590 / 266;
    }
    final double buttonWidth;
    final double buttonHeight;
    if (width != null) {
      buttonWidth = width.clamp(110.0, 296.0).toDouble();
      buttonHeight = buttonWidth / aspectRatio;
    } else {
      buttonHeight = 110;
      buttonWidth = buttonHeight * aspectRatio;
    }

    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: buttonWidth,
        height: buttonHeight,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              _ensureBgmStarted();
              _playSfx('sounds/click.mp3', volume: 0.8);
              action();
            },
            borderRadius: BorderRadius.circular(buttonHeight / 2),
            child: Ink(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(asset),
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pauseScreen() => Positioned.fill(
    child: ColoredBox(
      color: const Color(0xA6040818),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math
              .min(
                math.min(constraints.maxWidth * .94, 500.0),
                constraints.maxHeight * 1.35,
              )
              .toDouble();
          final height = width * 2 / 3;
          return Center(
            child: SizedBox(
              width: width,
              height: height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'sprites/pause-dialog.png',
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  Positioned(
                    left: width * .065,
                    top: height * .455,
                    width: width * .87,
                    height: height * .395,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00F4F5FC),
                            Color(0xFFF4F5FC),
                            Color(0xFFEEF1FB),
                          ],
                          stops: [0.0, 0.06, 1.0],
                        ),
                        borderRadius: BorderRadius.circular(width * .035),
                      ),
                    ),
                  ),
                  Positioned(
                    left: width * .82,
                    top: height * .08,
                    width: width * .16,
                    height: height * .25,
                    child: _settingsTapSpot('Close pause menu', _resume),
                  ),
                  Positioned(
                    top: height * .458,
                    left: width * .27,
                    right: width * .27,
                    height: height * .08,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Tap Home to return',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: const Color(0xFF52699F),
                            fontSize: height * .072,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: width * .05,
                    top: height * .59,
                    width: width * .40,
                    child: _gamePillButton('HOME', () {
                      setState(() {
                        _screen = _Screen.home;
                        _astronaut = null;
                      });
                      _lastTick = null;
                      if (!_ticker.isActive) _ticker.start();
                    }, width: width * .40),
                  ),
                  Positioned(
                    right: width * .05,
                    top: height * .59,
                    width: width * .40,
                    child: _gamePillButton(
                      'RESTART',
                      _startGame,
                      width: width * .40,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _gameOverScreen() => Positioned.fill(
    child: ColoredBox(
      color: const Color(0xA6040818),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math
              .min(
                constraints.maxWidth * .92,
                constraints.maxHeight * .74 * 2 / 3,
              )
              .toDouble();
          final height = width * 1.5;
          final totalRunGems = _runCollectedGems + _runMilestoneGems;
          return Stack(
            children: [
              Center(
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'sprites/game-over-dialog-reference.png',
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.high,
                      ),
                      Positioned(
                        left: width * .157,
                        top: height * .335,
                        width: width * .315,
                        height: height * .075,
                        child: _gameOverScoreValue(_score, height),
                      ),
                      Positioned(
                        left: width * .535,
                        top: height * .335,
                        width: width * .315,
                        height: height * .075,
                        child: _gameOverScoreValue(_best, height),
                      ),
                      Positioned(
                        left: width * .155,
                        top: height * .475,
                        width: width * .665,
                        height: height * .155,
                        child: _settingsTapSpot(
                          'Watch ad to revive',
                          _watchAdToRevive,
                        ),
                      ),
                      Positioned(
                        left: width * .225,
                        top: height * .632,
                        width: width * .55,
                        height: height * .152,
                        child: _settingsTapSpot('Retry', _startGame),
                      ),
                      Positioned(
                        left: width * .225,
                        top: height * .788,
                        width: width * .55,
                        height: height * .148,
                        child: _settingsTapSpot('Home', () {
                          setState(() {
                            _screen = _Screen.home;
                            _astronaut = null;
                          });
                          _lastTick = null;
                          if (!_ticker.isActive) _ticker.start();
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (totalRunGems > 0)
                        SizedBox(
                          width: 152,
                          height: 41,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                'sprites/btn-gems-earned.png',
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.high,
                                cacheWidth: _interfaceCacheWidths[
                                    'sprites/btn-gems-earned.png'],
                              ),
                              Positioned(
                                left: 48,
                                right: 14,
                                top: 8,
                                bottom: 8,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '+$totalRunGems EARNED',
                                      style: const TextStyle(
                                        fontFamily: 'OrbitRoboto',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.4,
                                        color: Color(0xFFBDF7FF),
                                        shadows: [
                                          Shadow(
                                            color: Color(0xCC021440),
                                            offset: Offset(0, 1.5),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      const SizedBox(width: 8),
                      _gemHudPill(
                        height: 34,
                        onTap: _openFreeGemsDialog,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: math.max(14.0, MediaQuery.paddingOf(context).bottom + 8),
                child: Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _gems >= kGemReviveCost ? _reviveWithGems : null,
                    child: Opacity(
                      opacity: _gems >= kGemReviveCost ? 1.0 : 0.45,
                      child: Image.asset(
                        'sprites/btn-revive-gems.png',
                        width: 210,
                        height: 50,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.high,
                        cacheWidth: _interfaceCacheWidths[
                            'sprites/btn-revive-gems.png'],
                      ),
                    ),
                  ),
                ),
              ),
              if (_watchingAd) _reviveAdOverlay(),
            ],
          );
        },
      ),
    ),
  );

  Widget _freeGemsDialog() {
    final claimed = _dailyAdGemsClaimed.clamp(0, 4);
    final limitReached = claimed >= 4;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: const Color(0xC8040818),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const aspect = 768 / 1024;
                final width = math
                    .min(
                      math.min(constraints.maxWidth * .92, 390.0),
                      constraints.maxHeight * .86 * aspect,
                    )
                    .toDouble();
                final height = width / aspect;
                return Stack(
                  children: [
                    Center(
                      child: SizedBox(
                        width: width,
                        height: height,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'sprites/free-gems-dialog.png',
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.high,
                              cacheWidth: _interfaceCacheWidths[
                                  'sprites/free-gems-dialog.png'],
                            ),
                            Positioned(
                              left: width * 0.692,
                              top: height * 0.517,
                              width: width * 0.125,
                              height: height * 0.042,
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '$claimed/4',
                                    style: TextStyle(
                                      fontFamily: 'OrbitRoboto',
                                      fontSize: height * 0.032,
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFFFFD84D),
                                      shadows: const [
                                        Shadow(
                                          color: Color(0xAA021440),
                                          offset: Offset(0, 1.5),
                                          blurRadius: 2,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: width * 0.105,
                              top: height * 0.578,
                              width: width * 0.790,
                              height: height * 0.110,
                              child: _freeGemsProgressTrack(
                                claimed: claimed,
                                trackWidth: width * 0.790,
                                trackHeight: height * 0.110,
                              ),
                            ),
                            Positioned(
                              left: width * 0.115,
                              top: height * 0.765,
                              width: width * 0.770,
                              height: height * 0.145,
                              child: limitReached
                                  ? Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC0A1C4D),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: const Color(0xFF47C5FF),
                                          width: 2.2,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          child: Text(
                                            'DAILY LIMIT REACHED (4/4)',
                                            style: TextStyle(
                                              fontFamily: 'OrbitRoboto',
                                              fontSize: height * 0.025,
                                              fontWeight: FontWeight.w900,
                                              color: const Color(0xFFFFD84D),
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  : _settingsTapSpot(
                                      'Watch ad for +1 gem',
                                      _watchAdForGem,
                                    ),
                            ),
                            Positioned(
                              left: width * 0.835,
                              top: height * 0.142,
                              width: width * 0.145,
                              height: height * 0.112,
                              child: _settingsTapSpot('Close free gems', () {
                                _playSfx('sounds/click.mp3', volume: 0.7);
                                setState(() => _freeGemsOpen = false);
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_watchingAd && _watchingGemAd)
                      _reviveAdOverlay(
                        subtitle: 'Claiming +1 Gem in $_adSecondsLeft...',
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _freeGemsProgressTrack({
    required int claimed,
    required double trackWidth,
    required double trackHeight,
  }) {
    final gemSize = trackHeight * 0.62;
    final barH = trackHeight * 0.13;
    final filledRatio = claimed <= 1
        ? 0.0
        : ((claimed - 1) / 3.0).clamp(0.0, 1.0);
    final innerSpan = trackWidth - gemSize;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(
          left: gemSize * 0.5,
          right: gemSize * 0.5,
          top: gemSize * 0.50 - barH * 0.5,
          height: barH,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFF08225C), width: 1.0),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Stack(
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF5D80C4), Color(0xFF395694)],
                      ),
                    ),
                    child: SizedBox.expand(),
                  ),
                  if (filledRatio > 0)
                    FractionallySizedBox(
                      widthFactor: filledRatio,
                      heightFactor: 1,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xFF8CFF2E),
                              Color(0xFF38E422),
                              Color(0xFF17B516),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        for (int i = 0; i < 4; i++)
          Positioned(
            left: (innerSpan / 3) * i,
            top: 0,
            width: gemSize,
            height: trackHeight,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  width: gemSize,
                  height: gemSize,
                  decoration: i < claimed
                      ? const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x771EC8FF),
                              blurRadius: 10,
                            ),
                          ],
                        )
                      : null,
                  child: Image.asset(
                    i < claimed ? 'sprites/gem.png' : 'sprites/gem-grey.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    cacheWidth: 256,
                  ),
                ),
                if (i < claimed)
                  Positioned(
                    bottom: trackHeight * 0.08,
                    child: Container(
                      width: trackHeight * 0.34,
                      height: trackHeight * 0.34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF42F048), Color(0xFF10A81C)],
                        ),
                        border: Border.all(color: Colors.white, width: 2.0),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88000000),
                            blurRadius: 3,
                            offset: Offset(0, 1.5),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: trackHeight * 0.22,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _reviveAdOverlay({String? subtitle}) {
    final progress = ((3 - _adSecondsLeft) / 2.0).clamp(0.15, 1.0);
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: const Color(0xCC040818),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const aspect = 905 / 911;
                final width = math
                    .min(
                      math.min(constraints.maxWidth * .88, 360.0),
                      constraints.maxHeight * .82 * aspect,
                    )
                    .toDouble();
                final height = width / aspect;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'sprites/rewarded-ad-dialog.png',
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.high,
                          cacheWidth: _interfaceCacheWidths[
                              'sprites/rewarded-ad-dialog.png'],
                        ),
                        Positioned(
                          left: width * 0.14,
                          right: width * 0.14,
                          top: height * 0.562,
                          height: height * 0.078,
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                subtitle ?? 'Reviving in $_adSecondsLeft...',
                                style: TextStyle(
                                  fontFamily: 'OrbitRoboto',
                                  fontSize: height * 0.054,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0xCC021033),
                                      offset: Offset(0, 2),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: width * 0.148,
                          top: height * 0.6718,
                          width: width * 0.704,
                          height: height * 0.0527,
                          child: Padding(
                            padding: EdgeInsets.all(height * 0.003),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  begin: 0.15,
                                  end: progress,
                                ),
                                duration: const Duration(milliseconds: 550),
                                curve: Curves.easeOutCubic,
                                builder: (context, value, _) => Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: value,
                                    heightFactor: 1,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        gradient: const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0xFF9DFBFF),
                                            Color(0xFF1DF2FF),
                                            Color(0xFF00B8FF),
                                          ],
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0xAA25F4FF),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _gameOverScoreValue(int value, double dialogHeight) {
    final digits = '$value';
    final fontSize =
        dialogHeight * .075 * (digits.length > 3 ? 3 / digits.length : 1);
    return Center(
      child: Text(
        digits,
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'Arial Rounded MT Bold',
          color: const Color(0xFF092A78),
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

class _SpaceBackdropPainter extends CustomPainter {
  const _SpaceBackdropPainter();

  void _drawNebula(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    Color core,
    Color haze,
  ) {
    final shader = RadialGradient(
      colors: [core, haze, Colors.transparent],
      stops: const [0, .42, 1],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF171844), Color(0xFF121B46), Color(0xFF090D28)],
      ).createShader(rect);
    canvas.drawRect(rect, background);

    _drawNebula(
      canvas,
      size,
      Offset(size.width * .12, size.height * .35),
      size.width * .88,
      const Color(0x245E3CC8),
      const Color(0x164D36B5),
    );
    _drawNebula(
      canvas,
      size,
      Offset(size.width * .94, size.height * .55),
      size.width * .72,
      const Color(0x203E91D8),
      const Color(0x103778C1),
    );
    _drawNebula(
      canvas,
      size,
      Offset(size.width * .47, size.height * .98),
      size.width * .74,
      const Color(0x1AD4568E),
      const Color(0x10BD4D78),
    );

    // Thin, low contrast nebula ribbons add depth without busying the playfield.
    final ribbonPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * .11
      ..color = const Color(0x075C75D9);
    final ribbon = Path()
      ..moveTo(-size.width * .2, size.height * .42)
      ..cubicTo(
        size.width * .25,
        size.height * .23,
        size.width * .62,
        size.height * .72,
        size.width * 1.18,
        size.height * .38,
      );
    canvas.drawPath(ribbon, ribbonPaint);

    final secondRibbon = Path()
      ..moveTo(-size.width * .15, size.height * .82)
      ..cubicTo(
        size.width * .3,
        size.height * .61,
        size.width * .73,
        size.height * 1.08,
        size.width * 1.15,
        size.height * .76,
      );
    canvas.drawPath(
      secondRibbon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = size.width * .08
        ..color = const Color(0x08A943C9),
    );
  }

  @override
  bool shouldRepaint(covariant _SpaceBackdropPainter oldDelegate) => false;
}

class _StarFieldPainter extends CustomPainter {
  static final Paint _starPaint = Paint();
  static final Paint _glowPaint = Paint();

  _StarFieldPainter({
    required this.stars,
    required this.scale,
    required this.height,
    required this.cameraY,
    required this.time,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final List<_Star> stars;
  final double scale;
  final double height;
  final double Function() cameraY;
  final double Function() time;

  @override
  void paint(Canvas canvas, Size size) {
    final frameTime = time();
    final frameCameraY = cameraY();
    for (final star in stars) {
      final twinkle = math.sin(frameTime * 1.5 + star.phase);
      final pulse = .72 + .28 * twinkle;
      var y = (star.y - frameCameraY * star.depth) % height;
      if (y < 0) y += height;
      final alpha = (.38 + .48 * twinkle.abs()).clamp(0.0, 1.0).toDouble();
      _starPaint.color =
          (star.size > 1.25 ? const Color(0xFFDCD8FF) : const Color(0xFFB9C9FF))
              .withValues(alpha: alpha);
      final point = Offset(star.x * scale, y * scale);
      if (star.size > 1.25) {
        _glowPaint.color = const Color(0xFF9AAEFF)
            .withValues(alpha: alpha * .12);
        canvas.drawCircle(point, star.size * pulse * scale * 2.8, _glowPaint);
      }
      canvas.drawCircle(point, star.size * pulse * scale, _starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarFieldPainter oldDelegate) =>
      oldDelegate.time != time ||
      oldDelegate.cameraY != cameraY ||
      oldDelegate.scale != scale ||
      oldDelegate.height != height;
}

class _GameWorldPainter extends CustomPainter {
  static final Paint _spritePaint = Paint()
    ..filterQuality = FilterQuality.medium;
  static final Paint _astronautPaint = Paint()
    ..filterQuality = FilterQuality.high
    ..isAntiAlias = true;
  static final Paint _aimAlignedPaint = Paint()
    ..color = _mint.withValues(alpha: .9);
  static final Paint _aimIdlePaint = Paint()
    ..color = Colors.white.withValues(alpha: .6);

  static final Paint _effectRingPaint = Paint()..style = PaintingStyle.stroke;
  static final Paint _effectSparkPaint = Paint();
  static final Map<int, TextPainter> _bombCountdownStrokeCache = {};
  static final Map<int, TextPainter> _bombCountdownFillCache = {};

  static (TextPainter stroke, TextPainter fill) _getBombCountdownPainters(
    int secondsLeft,
    double fontSize,
  ) {
    final sizeBucket = (fontSize * 2).round();
    final key = secondsLeft * 10000 + sizeBucket;
    final actualSize = sizeBucket / 2.0;
    final fillColor = secondsLeft == 1
        ? const Color(0xFFFF4D4D)
        : (secondsLeft == 2
              ? const Color(0xFFFF9F1C)
              : const Color(0xFFFFD60A));
    final stroke = _bombCountdownStrokeCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: '$secondsLeft',
          style: TextStyle(
            fontFamily: 'OrbitRoboto',
            fontSize: actualSize,
            fontWeight: FontWeight.w900,
            height: 1,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = actualSize * .20
              ..color = const Color(0xFF082F91),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    final fill = _bombCountdownFillCache.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: '$secondsLeft',
          style: TextStyle(
            fontFamily: 'OrbitRoboto',
            fontSize: actualSize,
            fontWeight: FontWeight.w900,
            height: 1,
            color: fillColor,
            shadows: const [
              Shadow(
                color: Color(0xCC041036),
                offset: Offset(0, 3),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    return (stroke, fill);
  }

  _GameWorldPainter({
    required this.planets,
    required this.astronaut,
    required this.catchEffects,
    required this.trailDots,
    required this.cameraY,
    required this.time,
    required this.scale,
    required this.virtualWidth,
    required this.worldHeight,
    required this.isGameOver,
    required this.isAligned,
    required this.astronautSize,
    required this.astronautPositionOnPlanet,
    required this.planetAssets,
    required this.bombFrames,
    required this.bombExplodingPlanet,
    required this.bombExplodeAge,
    required this.planetSurfaceFactors,
    required this.powerupAssets,
    required this.poses,
    required this.decodedSprites,
    required this.astronautColorFilter,
    required this.astronautSpriteAsset,
    required this.trailStyle,
    required this.hasShield,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final List<_Planet> Function() planets;
  final _Astronaut? Function() astronaut;
  final List<_CatchEffect> Function() catchEffects;
  final List<_TrailDot> Function() trailDots;
  final double Function() cameraY;
  final double Function() time;
  final double scale;
  final double virtualWidth;
  final double worldHeight;
  final bool Function() isGameOver;
  final bool Function() isAligned;
  final double Function(double planetRadius) astronautSize;
  final Offset Function(_Planet planet, double angle) astronautPositionOnPlanet;
  final List<String> planetAssets;
  final List<String> bombFrames;
  final _Planet? Function() bombExplodingPlanet;
  final double Function() bombExplodeAge;
  final List<double> planetSurfaceFactors;
  final Map<int, String> powerupAssets;
  final Map<String, String> poses;
  final Map<String, ui.Image> decodedSprites;
  final ColorFilter? Function() astronautColorFilter;
  final String? Function() astronautSpriteAsset;
  final TrailStyle Function() trailStyle;
  final bool Function() hasShield;

  @override
  void paint(Canvas canvas, Size size) {
    final frameCameraY = cameraY();
    final frameTime = time();
    final currentAstronautRef = astronaut();
    final explodingPlanet = bombExplodingPlanet();
    final explodeAge = bombExplodeAge();
    final viewportWidth = virtualWidth * scale;
    final viewportHeight = worldHeight * scale;

    for (final planet in planets()) {
      final spriteSize = planet.radius * 2.42 * planet.visualScale * scale;
      var screenX = planet.x * scale;
      var screenY = (planet.y - frameCameraY) * scale;
      final fullExtent = spriteSize * .71;
      if (screenX + fullExtent < 0 ||
          screenX - fullExtent > viewportWidth ||
          screenY + fullExtent < 0 ||
          screenY - fullExtent > viewportHeight) {
        continue;
      }
      final isOccupiedBomb =
          planet.type == _PlanetType.bomb &&
          currentAstronautRef != null &&
          identical(planet, currentAstronautRef.planet) &&
          currentAstronautRef.mode == _AstronautState.stand;
      final isExplodingBomb = identical(planet, explodingPlanet);

      String assetKey = (planet.forkGroupId > 0 && !planet.forkRevealed)
          ? planetAssets[9]
          : planetAssets[planet.artIndex];
      var drawSize = spriteSize;
      if (isExplodingBomb) {
        final t = (explodeAge / 0.55).clamp(0.0, 1.0);
        final bombFrameIdx = t < 0.33 ? 3 : (t < 0.66 ? 4 : 5);
        assetKey = bombFrames[bombFrameIdx];
        drawSize = spriteSize * (1.05 + 0.32 * t);
      } else if (isOccupiedBomb) {
        final t = planet.bombTimer;
        if (t <= 0.8) {
          screenX += math.sin(frameTime * 48.0) * 2.2 * scale;
          screenY += math.cos(frameTime * 53.0) * 1.8 * scale;
        }
      }

      final img = decodedSprites[assetKey];
      if (img == null) continue;
      final src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      final dst = Rect.fromCenter(
        center: Offset.zero,
        width: drawSize,
        height: drawSize,
      );
      canvas.save();
      canvas.translate(screenX, screenY);
      canvas.rotate(planet.rotation);
      canvas.drawImageRect(img, src, dst, _spritePaint);
      canvas.restore();

      if (planet.forkGroupId > 0 &&
          planet.forkHintRevealed &&
          planet.isMysteryChoice &&
          currentAstronautRef != null &&
          planet.index > currentAstronautRef.planet.index) {
        final isTrapBadge =
            planet.isForkTrap || planet.type == _PlanetType.bomb;
        final badgeKey = isTrapBadge
            ? 'sprites/badge-trap.png'
            : 'sprites/badge-safe.png';
        final badgeImg = decodedSprites[badgeKey];
        if (badgeImg != null) {
          final bW = 38.0 * scale;
          final bH = bW * (badgeImg.height / badgeImg.width);
          final planetTopY =
              screenY - (planet.radius * planet.visualScale * 1.15) * scale;
          final bSrc = Rect.fromLTWH(
            0,
            0,
            badgeImg.width.toDouble(),
            badgeImg.height.toDouble(),
          );
          final bDst = Rect.fromCenter(
            center: Offset(screenX, planetTopY - bH * 0.52),
            width: bW,
            height: bH,
          );
          canvas.drawImageRect(badgeImg, bSrc, bDst, _spritePaint);
        }
      }

      if (isOccupiedBomb) {
        final secondsLeft = planet.bombTimer.ceil().clamp(1, 3);
        final secFrac = (planet.bombTimer - (secondsLeft - 1)).clamp(0.0, 1.0);
        final popScale = 1.0 + 0.22 * math.pow(secFrac, 2).toDouble();
        final (strokeTp, fillTp) = _getBombCountdownPainters(
          secondsLeft,
          34.0 * scale,
        );
        canvas.save();
        canvas.translate(screenX, screenY);
        canvas.scale(popScale);
        final textOffset = Offset(-fillTp.width / 2, -fillTp.height / 2);
        strokeTp.paint(canvas, textOffset);
        fillTp.paint(canvas, textOffset);
        canvas.restore();
      }

      if (planet.powerupMultiplier > 0 && !planet.powerupCollected) {
        final starAsset = powerupAssets[planet.powerupMultiplier];
        final starImg = starAsset == null ? null : decodedSprites[starAsset];
        if (starImg != null) {
          final surfaceRadius =
              planet.radius * planetSurfaceFactors[planet.artIndex];
          final starDist = (surfaceRadius + 16.0) * scale;
          final starAngle = planet.powerupAngle + planet.rotation;
          final starX = screenX + math.cos(starAngle) * starDist;
          final starY = screenY + math.sin(starAngle) * starDist;
          final pulse = 1.0 + 0.06 * math.sin(frameTime * 4.5);
          final starDrawSize = 42.0 * scale * pulse;
          final starSrc = Rect.fromLTWH(
            0,
            0,
            starImg.width.toDouble(),
            starImg.height.toDouble(),
          );
          final starDst = Rect.fromCenter(
            center: Offset.zero,
            width: starDrawSize,
            height: starDrawSize,
          );
          canvas.save();
          canvas.translate(starX, starY);
          canvas.rotate(starAngle + math.pi / 2);
          canvas.drawImageRect(starImg, starSrc, starDst, _spritePaint);
          canvas.restore();
        }
      }

      if (planet.hasGem && !planet.gemCollected) {
        final gemImg = decodedSprites['sprites/gem.png'];
        if (gemImg != null) {
          final surfaceRadius =
              planet.radius * planetSurfaceFactors[planet.artIndex];
          final gemDist = (surfaceRadius + 16.0) * scale;
          final gemAngle = planet.gemAngle + planet.rotation;
          final gemX = screenX + math.cos(gemAngle) * gemDist;
          final gemY = screenY + math.sin(gemAngle) * gemDist;
          final pulse = 1.0 + 0.08 * math.sin(frameTime * 5.2);
          final gemDrawW = 38.0 * scale * pulse;
          final gemDrawH = gemDrawW * (gemImg.height / gemImg.width);
          final gemSrc = Rect.fromLTWH(
            0,
            0,
            gemImg.width.toDouble(),
            gemImg.height.toDouble(),
          );
          final gemDst = Rect.fromCenter(
            center: Offset.zero,
            width: gemDrawW,
            height: gemDrawH,
          );
          canvas.save();
          canvas.translate(gemX, gemY);
          canvas.rotate(gemAngle + math.pi / 2);
          canvas.drawImageRect(gemImg, gemSrc, gemDst, _spritePaint);
          canvas.restore();
        }
      }
    }

    final activeTrail = trailStyle();
    final currentTrailDots = trailDots();
    for (var i = 0; i < currentTrailDots.length; i++) {
      final dot = currentTrailDots[i];
      final t = (dot.age / _TrailDot.duration).clamp(0.0, 1.0);
      final alpha = (1 - t) * 0.78;
      final r = (8.5 * (1 - t * 0.75)) * scale;
      final Color dotColor;
      if (activeTrail.isRainbow) {
        final hue = ((frameTime * 240 + i * 28) % 360).toDouble();
        dotColor = HSVColor.fromAHSV(alpha, hue, 0.85, 1.0).toColor();
      } else {
        dotColor = (t < 0.45
                ? activeTrail.primaryColor
                : activeTrail.secondaryColor)
            .withValues(alpha: alpha);
      }
      _effectSparkPaint.color = dotColor;
      canvas.drawCircle(
        Offset(dot.x * scale, (dot.y - frameCameraY) * scale),
        r,
        _effectSparkPaint,
      );
    }

    final currentAstronaut = currentAstronautRef;
    if (currentAstronaut == null || explodingPlanet != null) return;

    if (currentAstronaut.mode == _AstronautState.stand) {
      final aimPaint = isAligned() ? _aimAlignedPaint : _aimIdlePaint;
      for (var i = 1; i <= 9; i++) {
        final distance = currentAstronaut.planet.radius + 14 + i * 20;
        final x =
            (currentAstronaut.planet.x +
                math.cos(currentAstronaut.angle) * distance) *
            scale;
        final y =
            (currentAstronaut.planet.y +
                math.sin(currentAstronaut.angle) * distance -
                frameCameraY) *
            scale;
        canvas.drawCircle(Offset(x, y), 2.2 * scale, aimPaint);
      }

      final pos = astronautPositionOnPlanet(
        currentAstronaut.planet,
        currentAstronaut.angle,
      );
      var astroX = pos.dx;
      var astroY = pos.dy;
      if (currentAstronaut.planet.type == _PlanetType.bomb &&
          currentAstronaut.planet.bombTimer <= 0.8) {
        astroX += math.sin(frameTime * 48.0) * 2.2;
        astroY += math.cos(frameTime * 53.0) * 1.8;
      }
      _drawAstronaut(
        canvas,
        x: astroX,
        y: astroY,
        frameCameraY: frameCameraY,
        angle: currentAstronaut.angle,
        widgetSize: astronautSize(currentAstronaut.planet.radius) * scale,
        pose: 'orbit',
      );
      if (hasShield()) {
        final shieldPulse = 1.0 + 0.06 * math.sin(frameTime * 6.0);
        final shieldCenter = Offset(
          astroX * scale,
          (astroY - frameCameraY) * scale,
        );
        final shieldRadius =
            astronautSize(currentAstronaut.planet.radius) * 0.48 * scale * shieldPulse;
        canvas.drawCircle(
          shieldCenter,
          shieldRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0 * scale
            ..color = const Color(0xFF38F8FF).withValues(alpha: 0.85),
        );
        canvas.drawCircle(
          shieldCenter,
          shieldRadius * 1.08,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4 * scale
            ..color = const Color(0xFFFFD644).withValues(alpha: 0.6),
        );
      }
    } else {
      final pose = isGameOver() ? 'miss' : 'orbit';
      _drawAstronaut(
        canvas,
        x: currentAstronaut.x,
        y: currentAstronaut.y,
        frameCameraY: frameCameraY,
        angle: math.atan2(currentAstronaut.vy, currentAstronaut.vx),
        widgetSize: astronautSize(currentAstronaut.planet.radius) * scale,
        pose: pose,
      );
    }

    for (final effect in catchEffects()) {
      final t = (effect.age / _CatchEffect.duration).clamp(0.0, 1.0);
      final ease = 1 - math.pow(1 - t, 3).toDouble();
      final alpha = (1 - t).clamp(0.0, 1.0);
      final ex = effect.x * scale;
      final ey = (effect.y - frameCameraY) * scale;

      final isBlast = effect.multiplier < 0;
      _effectRingPaint
        ..color = (isBlast ? const Color(0xFFFF3B30) : const Color(0xFF47C5FF))
            .withValues(alpha: alpha * .9)
        ..strokeWidth = ((isBlast ? 6.0 : 4.0) * (1 - t * .6)) * scale;
      canvas.drawCircle(
        Offset(ex, ey),
        ((isBlast ? 20 : 14) + ease * (isBlast ? 84 : 44)) * scale,
        _effectRingPaint,
      );

      for (var i = 0; i < 10; i++) {
        final angle = i * (math.pi * 2 / 10);
        final dist = (10 + ease * (isBlast ? 78 : 42)) * scale;
        final sx = ex + math.cos(angle) * dist;
        final sy = ey + math.sin(angle) * dist;
        _effectSparkPaint.color =
            (isBlast
                    ? (i.isEven
                          ? const Color(0xFFFF6B00)
                          : const Color(0xFFFFD60A))
                    : (i.isEven
                          ? const Color(0xFFFFC83D)
                          : const Color(0xFF8CE0CD)))
                .withValues(alpha: alpha);
        canvas.drawCircle(
          Offset(sx, sy),
          (3.2 * (1 - t * .5)) * scale,
          _effectSparkPaint,
        );
      }
    }
  }

  void _drawAstronaut(
    Canvas canvas, {
    required double x,
    required double y,
    required double frameCameraY,
    required double angle,
    required double widgetSize,
    required String pose,
  }) {
    final customAsset = astronautSpriteAsset();
    final asset = customAsset ?? poses[pose] ?? poses['orbit']!;
    final img = decodedSprites[asset];
    if (img == null) return;

    final boxW = widgetSize * .62;
    final imgAspect = img.width / img.height;
    final fittedW = boxW;
    final fittedH = boxW / imgAspect;
    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );
    final dst = Rect.fromCenter(
      center: Offset.zero,
      width: fittedW,
      height: fittedH,
    );

    _astronautPaint.colorFilter = customAsset != null
        ? null
        : astronautColorFilter();
    canvas.save();
    canvas.translate(x * scale, (y - frameCameraY) * scale);
    canvas.rotate(angle + math.pi / 2);
    canvas.drawImageRect(img, src, dst, _astronautPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GameWorldPainter oldDelegate) =>
      oldDelegate.scale != scale || oldDelegate.worldHeight != worldHeight;
}

// ═══════════════════════════════════════════════════════════════════════════
// SPLASH SCREEN
// ═══════════════════════════════════════════════════════════════════════════

class _SplashScreenWidget extends StatefulWidget {
  const _SplashScreenWidget({
    required this.assetsReadyListenable,
    required this.onComplete,
  });

  final ValueNotifier<bool> assetsReadyListenable;
  final VoidCallback onComplete;

  @override
  State<_SplashScreenWidget> createState() => _SplashScreenWidgetState();
}

class _SplashScreenWidgetState extends State<_SplashScreenWidget>
    with TickerProviderStateMixin {
  late final AnimationController _progressCtrl;
  late final AnimationController _ambientCtrl;
  late final AnimationController _fadeOutCtrl;
  bool _finishing = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();

    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();

    _fadeOutCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: 1.0,
    );

    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _progressCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_finishing) {
        _tryFinish();
      }
    });

    widget.assetsReadyListenable.addListener(_onAssetsReady);

    // Smoothly cruise to 94% while assets precache in parallel.
    _progressCtrl
        .animateTo(
          0.94,
          duration: const Duration(milliseconds: 2050),
          curve: Curves.easeInOutCubic,
        )
        .then((_) {
          if (!mounted) return;
          _tryFinish();
        });
  }

  void _onAssetsReady() {
    if (widget.assetsReadyListenable.value &&
        _progressCtrl.value >= 0.93 &&
        !_finishing) {
      _tryFinish();
    }
  }

  Future<void> _tryFinish() async {
    if (_finishing || !mounted) return;
    if (!widget.assetsReadyListenable.value) return;
    _finishing = true;

    await _progressCtrl.animateTo(
      1.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    if (!mounted) return;

    // Hold briefly at 100% so the golden sparkle burst is clearly visible.
    await Future<void>.delayed(const Duration(milliseconds: 340));
    if (!mounted) return;

    await _fadeOutCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
    if (!mounted || _completed) return;
    _completed = true;
    widget.onComplete();
  }

  @override
  void dispose() {
    widget.assetsReadyListenable.removeListener(_onAssetsReady);
    _progressCtrl.dispose();
    _ambientCtrl.dispose();
    _fadeOutCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return FadeTransition(
      opacity: _fadeOutCtrl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final barWidth = (w * 0.82).clamp(260.0, 430.0).toDouble();
          final barHeight = barWidth * (38.0 / 324.0);
          final labelSize = (w * 0.070).clamp(22.0, 32.0).toDouble();
          final percentSize = (w * 0.058).clamp(18.0, 26.0).toDouble();

          return DecoratedBox(
            decoration: const BoxDecoration(color: Color(0xFF060C3B)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: Image.asset(
                    'sprites/splash-bg-clean.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    filterQuality: FilterQuality.high,
                  ),
                ),

                // ── Loading... + golden progress bar + percentage ───────
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: math.max(safeBottom + 22, h * 0.070),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_progressCtrl, _ambientCtrl]),
                    builder: (context, _) {
                      final p = _progressCtrl.value.clamp(0.0, 1.0);
                      final pct = (p * 100).round();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _OutlinedSplashText(
                            text: 'Loading...',
                            fontSize: labelSize,
                          ),
                          SizedBox(height: h * 0.010),
                          _SplashProgressBar(
                            progress: p,
                            barWidth: barWidth,
                            barHeight: barHeight,
                            sparklePhase: _ambientCtrl.value,
                          ),
                          SizedBox(height: h * 0.010),
                          _OutlinedSplashText(
                            text: '$pct%',
                            fontSize: percentSize,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OutlinedSplashText extends StatelessWidget {
  const _OutlinedSplashText({required this.text, required this.fontSize});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          style: TextStyle(
            fontFamily: 'OrbitRoboto',
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            height: 1.05,
            letterSpacing: 0.4,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize * 0.19
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF07164A),
          ),
        ),
        Text(
          text,
          style: TextStyle(
            fontFamily: 'OrbitRoboto',
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            height: 1.05,
            letterSpacing: 0.4,
            color: Colors.white,
            shadows: const [
              Shadow(
                color: Color(0xCC040D30),
                offset: Offset(0, 2.5),
                blurRadius: 4,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Glossy golden progress bar with 100% sparkle burst ──────────────────────

class _SplashProgressBar extends StatelessWidget {
  const _SplashProgressBar({
    required this.progress,
    required this.barWidth,
    required this.barHeight,
    required this.sparklePhase,
  });

  final double progress;
  final double barWidth;
  final double barHeight;
  final double sparklePhase;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final inset = barHeight * (5.0 / 38.0);
    final innerWidth = barWidth - inset * 2;
    final innerHeight = barHeight - inset * 2;
    final fillWidth = clamped <= 0.0
        ? 0.0
        : math.max(innerHeight, innerWidth * clamped);

    return SizedBox(
      width: barWidth,
      height: barHeight,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Positioned.fill(
            child: Image.asset(
              'sprites/splash-bar-track.png',
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
            ),
          ),
          if (fillWidth > 0)
            Positioned(
              left: inset,
              top: inset,
              width: fillWidth.clamp(0.0, innerWidth),
              height: innerHeight,
              child: Image.asset(
                'sprites/splash-bar-fill.png',
                fit: BoxFit.fill,
                centerSlice: const Rect.fromLTWH(20, 8, 180, 12),
                filterQuality: FilterQuality.high,
              ),
            ),
          if (clamped > 0.96)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BarSparkleBurstPainter(
                    intensity: ((clamped - 0.96) / 0.04).clamp(0.0, 1.0),
                    phase: sparklePhase,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BarSparkleBurstPainter extends CustomPainter {
  const _BarSparkleBurstPainter({required this.intensity, required this.phase});

  final double intensity;
  final double phase;

  static const List<(double, double, double)> _sparks = [
    (-0.02, 0.20, 6.0),
    (0.03, -0.35, 5.0),
    (0.08, 1.25, 4.5),
    (0.92, -0.30, 5.0),
    (0.97, 1.20, 5.5),
    (1.02, 0.45, 6.5),
    (0.50, -0.45, 4.0),
    (0.74, 1.30, 4.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < _sparks.length; i++) {
      final s = _sparks[i];
      final twinkle = 0.6 + 0.4 * math.sin(phase * math.pi * 2 + i * 1.1);
      final pos = Offset(s.$1 * size.width, s.$2 * size.height);
      final r = s.$3 * intensity * twinkle;
      paint.color = const Color(0xFFFFE57F)
          .withValues(alpha: intensity * twinkle);
      final inner = r * 0.26;
      final path = Path()
        ..moveTo(pos.dx, pos.dy - r)
        ..lineTo(pos.dx + inner, pos.dy - inner)
        ..lineTo(pos.dx + r, pos.dy)
        ..lineTo(pos.dx + inner, pos.dy + inner)
        ..lineTo(pos.dx, pos.dy + r)
        ..lineTo(pos.dx - inner, pos.dy + inner)
        ..lineTo(pos.dx - r, pos.dy)
        ..lineTo(pos.dx - inner, pos.dy - inner)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_BarSparkleBurstPainter old) =>
      old.intensity != intensity || old.phase != phase;
}
