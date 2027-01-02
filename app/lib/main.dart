import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'lang.dart';
import 'theme.dart';
import 'services/account.dart';
import 'services/ble_service.dart';
import 'services/botjah_link.dart';
import 'services/foto_latar.dart';
import 'services/ai_service.dart';
import 'services/inbox.dart';
import 'services/notif.dart';
import 'services/performa.dart';
import 'services/progress.dart' hide Badge;
import 'services/pusher.dart';
import 'services/social.dart';
import 'services/speech.dart';
import 'services/sync.dart';
import 'services/talk.dart';
import 'services/updates.dart';
import 'services/water.dart';
import 'models/aksesori.dart';
import 'models/botjah_device.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/missions_screen.dart';
import 'screens/friends_screen.dart';
import 'screens/friend_chat_screen.dart';
import 'screens/settings_screen.dart';
import 'widgets/ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Nunito'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  await start();
}

Account? _account;
Sync? _sync;

/// Membangun semua layanan dari isi HP. Dipanggil lagi sesudah masuk atau keluar akun, karena isinya berganti.
Future<void> start({bool visible = false, @visibleForTesting Account? account, @visibleForTesting Sync? sync}) async {
  final botjah = BotjahDevice(), ai = AiService(), progress = Progress(), notif = Notif(), updates = Updates(), water = Water(), meals = Meals(), performa = Performa();
  await Future.wait([botjah.load(), ai.load(), progress.load(), notif.load(), updates.load(), water.load(), meals.load(), performa.load(), Lang.i.load(), FotoLatar.load()]);
  void shareAi() => ai.sharedUrl = updates.ai;
  shareAi();
  updates.addListener(shareAi);
  final social = Social(device: botjah, progress: progress);
  if (visible) notif.headless = false;
  if (notif.headless) social.setForeground(false);
  final acc = _account = account ?? _account ?? Account(setup: FirebaseSetup.parse(await notif.firebase())), cloud = _sync = sync ?? _sync ?? Sync(acc);
  if (!visible) {
    await acc.load();
    await cloud.start();
  }
  cloud.relaunch = (change) async {
    runApp(const ColoredBox(color: AppColors.card2, child: Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 3))));
    // Semua layanan lama berhenti dulu, supaya tidak menimpa isi yang baru
    await Future<void>.delayed(const Duration(milliseconds: 400));
    try {
      await change();
    } on AccountException catch (e) {
      acc.notice = e.message;
    } catch (e) {
      debugPrint('[Akun] $e');
      acc.notice = tr('Data akun belum bisa dibuka. Coba lagi sebentar.', 'Could not open your account data. Try again in a moment.');
    }
    await start(visible: true);
  };
  notif.onBeat = () {
    social.beat();
    onBeat?.call();
    updates.check(); // paling sering tiap 12 jam
  };
  await social.load();
  runApp(botjahProviders(botjah, ai: ai, progress: progress, social: social, notif: notif, updates: updates, water: water, meals: meals, performa: performa, account: acc, sync: cloud, child: BotjahApp(key: UniqueKey())));
}

/// Denyut untuk jalur internet ke alat, yang baru ada sesudah botjahProviders.
VoidCallback? onBeat;

/// Service dibuat di sini, bukan di dalam `create`, karena BotjahLink langsung
/// mengirim status dan itu tidak boleh terjadi saat widget sedang dibangun.
Widget botjahProviders(BotjahDevice device, {required Widget child, AiService? ai, Inbox? inbox, Progress? progress, Social? social, Notif? notif, Updates? updates, Water? water, Meals? meals, Performa? performa, Speech? speech, Account? account, Sync? sync}) {
  final ble = BleService();
  final link = BotjahLink(ble: ble, device: device, inbox: inbox)..loadNet();
  onBeat = () => link.net?.beat();
  link.playOnPhone = link.inbox.play;
  final p = progress ?? Progress(), a = ai ?? AiService();
  final talk = Talk(ai: a, link: link, progress: p, speech: speech)..load();
  final s = social ?? Social(device: device, progress: p), acc = account ?? Account(), cloud = sync ?? Sync(acc);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: device),
      ChangeNotifierProvider.value(value: acc),
      ChangeNotifierProvider.value(value: cloud),
      ChangeNotifierProvider(create: (_) => ble, lazy: false),
      ChangeNotifierProvider(create: (_) => a),
      ChangeNotifierProvider(create: (_) => talk, lazy: false),
      ChangeNotifierProvider(create: (_) => link.inbox, lazy: false),
      ChangeNotifierProvider(create: (_) => link, lazy: false),
      ChangeNotifierProvider(create: (_) => p, lazy: false),
      ChangeNotifierProvider(create: (_) => notif ?? Notif(supported: false), lazy: false),
      ChangeNotifierProvider(create: (_) => updates ?? Updates(enabled: false), lazy: false),
      ChangeNotifierProvider(create: (_) => water ?? Water(), lazy: false),
      ChangeNotifierProvider(create: (_) => meals ?? Meals(), lazy: false),
      ChangeNotifierProvider(create: (_) => performa ?? Performa(), lazy: false),
      ChangeNotifierProvider(create: (_) => s, lazy: false),
    ],
    child: child,
  );
}

class BotjahApp extends StatelessWidget {
  const BotjahApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Lang.i, builder: (_, __) => _app());

  /// Ganti bahasa membangun ulang semuanya, lalu kembali ke Pengaturan.
  static Widget _app() => MaterialApp(
        key: ValueKey(Lang.code),
        title: 'BOTJAH',
        theme: AppTheme.theme,
        debugShowCheckedModeBanner: false,
        // Di layar lebar (Chrome/desktop) tampil selebar ponsel
        builder: (_, child) => ColoredBox(
          color: AppColors.card2,
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: ClipRect(child: child))),
        ),
        home: const AppRoot(),
      );
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});
  @override
  State<AppRoot> createState() => AppRootState();
}

class AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  static String? _lang;
  int _tab = 0;
  late final _device = context.read<BotjahDevice>();
  late final _link = context.read<BotjahLink>();
  late final _progress = context.read<Progress>();
  late final _social = context.read<Social>();
  late final _notif = context.read<Notif>();
  late final _updates = context.read<Updates>();
  late final _water = context.read<Water>();
  late final _meals = context.read<Meals>();
  late final _talk = context.read<Talk>();
  late final _sync = context.read<Sync>();
  String _waterSent = '', _mealsSent = '', _widgetSent = '';
  (int?, int?)? _needsSent;
  late bool _visible = !_notif.headless;
  Timer? _minute;

  late final _opened = {_tab}; // tab dibangun saat pertama dibuka, supaya mulai lebih cepat

  void go(int tab) => setState(() => _opened.add(_tab = tab));

  @override
  void initState() {
    super.initState();
    if (_lang != null && _lang != Lang.code) _tab = 3;
    WidgetsBinding.instance.addObserver(this);
    context.read<Inbox>().onNew = _fromDevice;
    _social
      ..onEvent = _fromFriend
      ..onCouple = (f) {
        if (_link.isConnected) _link.vowDone(f.name);
      };
    _link.onVow = _vowed;
    _sync.deviceLive = () => _link.isConnected && !_link.demo;
    _progress
      ..onBadge = ((b) => _say(tr('Lencana baru: ${b.title}', 'New badge: ${b.title}'), b.icon))
      ..onLevel = _levelUp
      ..onMonth = ((m) => _say(tr('Rekap bulan ${longMonths[m.month - 1]} sudah siap. Buka dari Beranda.', 'Your ${longMonths[m.month - 1]} recap is ready. Open it from Home.'), Icons.insights_rounded, target: 'botjah'));
    _lang = Lang.code;
    _link.needs = () => (_progress.minutesToLow(Act.eat), _progress.minutesToLow(Act.water));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _context();
      _syncCare();
      _notif.language(Lang.code);
      _link.syncLanguage();
      _notif.onOpen = _openTarget;
      // Kiriman baru diterima sesudah onEvent terpasang, supaya notifikasinya tampil
      _social
        ..pusher = _sync.account.supported ? Pusher(_sync.account, () => _updates.ai).call : null
        ..pushAddress = _notif.push;
      _notif
        ..onAddress = ((a) => _social.pushAddress = a)
        ..onPush = _social.receive;
      _updates
        ..onNew = ((v) => _say(tr('Aplikasi versi $v tersedia. Buka Pengaturan untuk mengunduh.', 'App version $v is available. Open Settings to download it.'), Icons.system_update_rounded, target: 'botjah', title: tr('Versi baru BOTJAH', 'New BOTJAH version')))
        ..check();
    });
    _device.addListener(_context);
    _device.addListener(_homeWidget);
    _water.addListener(_syncCare);
    _meals.addListener(_syncCare);
    _progress.addListener(_syncCare);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      _progress.roll();
      if (_visible) _progress.tick(); // bar lapar dan haus turun sendiri
    });
  }

  void _context() => _progress.setContext(friend: _social.friends.isNotEmpty, couple: _social.partner != null, virtual: _device.isDemo);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _device.removeListener(_context);
    _device.removeListener(_homeWidget);
    _water.removeListener(_syncCare);
    _meals.removeListener(_syncCare);
    _progress.removeListener(_syncCare);
    _minute?.cancel();
    _notif
      ..onAddress = null
      ..onPush = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _visible = true;
      _progress.roll();
      _social.setForeground(true);
      _link.setBackground(false);
      if (_social.openChat != null) _readOpen();
      _link.ble.retry();
      _updates.check();
      _sync.push();
      _notif
        ..clear('botjah')
        ..clear('minum')
        ..clear('makan')
        ..refresh();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      _visible = false;
      _social.setForeground(false);
      _link.setBackground(true);
      if (state == AppLifecycleState.paused) _sync.push();
    }
  }

  /// Jadwal, jumlah gelas, atau jumlah makan berubah: kabari BOTJAH dan alarm Android.
  void _syncCare() {
    final day = _progress.today, n = _progress.count(Act.water), m = _progress.count(Act.eat);
    final w = '$day $n ${_water.active}', e = '$day $m ${_meals.active}';
    if (w != _waterSent) {
      _waterSent = w;
      if (n > 0) _notif.clear('minum');
      _link.setWater(_water.payload(n));
      _notif.remind('minum', _water.active, n, day);
    }
    if (e != _mealsSent) {
      _mealsSent = e;
      if (m > 0) _notif.clear('makan');
      _link.setMeals(_meals.payload(m));
      _notif.remind('makan', _meals.active, m, day);
    }
    final last = (_progress.lastAt(Act.eat), _progress.lastAt(Act.water));
    _homeWidget();
    if (last != _needsSent) {
      _needsSent = last;
      _link.syncNeeds();
    }
  }

  void _homeWidget() {
    final name = _device.deviceMac.isEmpty || _sync.account.blocked ? '' : _device.name, level = name.isEmpty ? '' : 'Level ${_progress.level}';
    final eat = _progress.lastAt(Act.eat), water = _progress.lastAt(Act.water), now = '$name|$level|$eat|$water';
    if (now == _widgetSent) return;
    _widgetSent = now;
    _notif.homeWidget(name, level, eat, water);
  }

  void _readOpen() {
    final f = _social.friends.where((f) => f.id == _social.openChat).firstOrNull;
    if (f == null) return;
    _social.read(f);
    _notif.clear(f.id);
  }

  /// Notifikasi diketuk.
  void _openTarget(String target) {
    if (!mounted || _device.deviceMac.isEmpty || _sync.account.blocked) return;
    final nav = Navigator.of(context);
    final f = _social.friends.where((f) => f.id == target).firstOrNull;
    if (f != null && _social.openChat == f.id) return;
    nav.popUntil((r) => r.isFirst);
    go(const {'botjah', 'minum', 'makan'}.contains(target) ? 0 : 2);
    if (f != null) nav.push(MaterialPageRoute<void>(builder: (_) => FriendChatScreen(id: f.id)));
  }

  /// Pesan singkat di aplikasi, atau notifikasi bila aplikasinya sedang tidak dibuka.
  void _say(String t, IconData i, {String? target, String? title}) {
    if (!_visible && _notif.supported) {
      if (target != null) _notif.show(target, title ?? _device.name, title == null || t != title ? t : '');
    } else if (mounted) {
      toast(context, t, icon: i);
    }
  }

  void _levelUp(int l) {
    final b = Backdrop.all.where((b) => b.level == l).firstOrNull, a = Aksesori.all.where((a) => a.level == l).firstOrNull;
    final id = [if (b != null) 'Latar ${b.name}', if (a != null) a.name].join(' dan '), en = [if (b != null) '${b.name} backdrop', if (a != null) a.name].join(' and ');
    _say(tr('Naik ke level $l: ${_progress.levelName}!${id.isEmpty ? '' : ' $id terbuka.'}', 'Reached level $l: ${_progress.levelName}!${en.isEmpty ? '' : ' $en unlocked.'}'), Icons.auto_awesome_rounded);
  }

  /// Sentuhan dan suara dari BOTJAH. Pelukan diteruskan ke pasangan, suara ke teman yang dipilih.
  void _fromDevice(InboxItem i) {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    final w = _social.walkieFriend, p = _social.partner;
    if (i.voice != null && w != null) {
      _social.walkieTo = null;
      _social.sendVoice(w, i.voice!);
      _say(tr('Suara dikirim ke ${w.name}', 'Voice sent to ${w.name}'), Icons.graphic_eq_rounded);
      return;
    }
    if (_talk.hear(i)) return; // dijawab AI, lalu masuk riwayat obrolan
    if (i.action == 0 && p != null) {
      _social.sendAction(p, 'hug');
      _say(tr('Pelukan dikirim ke ${p.name}', 'Hug sent to ${p.name}'), Icons.favorite_rounded);
      return;
    }
    _say(i.voice != null ? tr('${_device.name} mengirim pesan suara', '${_device.name} sent a voice message') : i.action == 0 ? tr('${_device.name} memelukmu', '${_device.name} hugged you') : tr('${_device.name} mengirim ${i.title}', '${_device.name} sent: ${i.title}'),
        i.voice != null ? Icons.graphic_eq_rounded : Icons.favorite_rounded, target: 'botjah');
  }

  /// Kedua telinga BOTJAH ditahan: ajakan jadi pasangan dikirim atau diterima.
  void _vowed() {
    final f = _social.friends.where((f) => f.id == _link.vowFor).firstOrNull;
    _link.vowFor = null;
    if (f == null) return;
    try {
      _social.askCouple(f); // menerima, bila dia yang lebih dulu mengajak
    } on SocialException catch (e) {
      _say(e.message, Icons.favorite_rounded);
    }
  }

  /// Kiriman teman muncul di BOTJAH dan di aplikasi.
  void _fromFriend(SocialEvent e) {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    final f = e.friend;
    if (_link.isConnected) {
      switch (e.kind) {
        case 'hug' || 'pinch' || 'miss' when _link.namesSender || f.couple == CoupleState.active:
          _link.coupleAction(const {'hug': 0, 'pinch': 1, 'miss': 2}[e.kind]!, f.name);
        case 'sip':
          _link.notifyMessage(f.name, tr('Minum dulu, yuk!', 'Time for some water!'));
        case 'voice':
          final v = _social.messages(f).where((m) => !m.me && m.voice != null).lastOrNull?.voice;
          if (v != null) _link.voiceArrived(f.name, v);
        case 'text':
          _link.notifyMessage(f.name, e.text);
        case 'cq' when _link.canVow && !_link.demo:
          _link
            ..vowFor = f.id
            ..vow(1, f.name);
        case 'cx' when _link.vowFor == f.id:
          _link
            ..vowFor = null
            ..vow(2);
        case 'bye' || 'cx' || 'couple':
          break;
        default:
          _link.notifyMessage(tr('Teman', 'Friend'), e.text);
      }
    }
    if (_visible && _social.openChat == f.id && const {'text', 'voice', 'hug', 'pinch', 'miss', 'sip', 'suit', 'draw', 'play'}.contains(e.kind)) return;
    final more = f.unread > 1 ? ' (${f.unread})' : '';
    _say(e.kind == 'text' && _visible ? '${f.name}: ${e.text}' : e.text, target: f.id, title: '${f.name}$more', switch (e.kind) { 'text' => Icons.chat_bubble_rounded, 'voice' => Icons.graphic_eq_rounded, 'suit' || 'draw' || 'play' => Icons.sports_esports_rounded, 'sip' => Icons.water_drop_rounded, 'req' || 'acc' => Icons.person_add_rounded, 'bye' || 'cx' => Icons.person_off_rounded, _ => Icons.favorite_rounded });
  }

  static const _screens = [HomeScreen(), MissionsScreen(), FriendsScreen(), SettingsScreen()];

  @override
  Widget build(BuildContext context) {
    if (context.select<Account, bool>((a) => a.blocked)) return const LoginScreen();
    final paired = context.select<BotjahDevice, bool>((d) => d.deviceMac.isNotEmpty);
    if (!paired) return const OnboardingScreen();
    final gifts = context.select<Progress, int>((p) => p.waiting), unread = context.select<Social, int>((s) => s.unread);
    final u = context.watch<Updates>(), news = (u.app == null ? 0 : 1) + (u.firmwareFor(context.watch<BotjahDevice>()) == null ? 0 : 1);
    Widget icon(IconData i, int n) => Badge.count(count: n, isLabelVisible: n > 0, backgroundColor: AppColors.pink, child: Icon(i));
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        for (var i = 0; i < _screens.length; i++) TickerMode(enabled: i == _tab, child: _opened.contains(i) ? _screens[i] : const SizedBox.shrink()),
      ]),
      bottomNavigationBar: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_rounded), label: tr('Beranda', 'Home')),
          NavigationDestination(icon: icon(Icons.flag_rounded, gifts), label: tr('Misi', 'Missions')),
          NavigationDestination(icon: icon(Icons.group_rounded, unread), label: tr('Teman', 'Friends')),
          NavigationDestination(icon: icon(Icons.tune_rounded, news), label: tr('Pengaturan', 'Settings')),
        ],
      )),
    );
  }
}
