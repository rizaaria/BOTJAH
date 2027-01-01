import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'theme.dart';
import 'services/ble_service.dart';
import 'services/botjah_link.dart';
import 'services/ai_service.dart';
import 'services/inbox.dart';
import 'services/notif.dart';
import 'services/performa.dart';
import 'services/progress.dart' hide Badge;
import 'services/social.dart';
import 'services/updates.dart';
import 'services/water.dart';
import 'models/botjah_device.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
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
  final botjah = BotjahDevice(), ai = AiService(), progress = Progress(), notif = Notif(), updates = Updates(), water = Water(), performa = Performa();
  await Future.wait([botjah.load(), ai.load(), progress.load(), notif.load(), updates.load(), water.load(), performa.load()]);
  void shareAi() => ai.sharedUrl = updates.ai;
  shareAi();
  updates.addListener(shareAi);
  final social = Social(device: botjah, progress: progress);
  if (notif.headless) social.setForeground(false);
  notif.onBeat = () {
    social.beat();
    updates.check(); // paling sering tiap 12 jam
  };
  await social.load();
  runApp(botjahProviders(botjah, ai: ai, progress: progress, social: social, notif: notif, updates: updates, water: water, performa: performa, child: const BotjahApp()));
}

/// Service dibuat di sini, bukan di dalam `create`, karena BotjahLink langsung
/// mengirim status dan itu tidak boleh terjadi saat widget sedang dibangun.
Widget botjahProviders(BotjahDevice device, {required Widget child, AiService? ai, Inbox? inbox, Progress? progress, Social? social, Notif? notif, Updates? updates, Water? water, Performa? performa}) {
  final ble = BleService();
  final link = BotjahLink(ble: ble, device: device, inbox: inbox);
  final p = progress ?? Progress();
  final s = social ?? Social(device: device, progress: p);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: device),
      ChangeNotifierProvider(create: (_) => ble, lazy: false),
      ChangeNotifierProvider(create: (_) => ai ?? AiService()),
      ChangeNotifierProvider(create: (_) => link.inbox, lazy: false),
      ChangeNotifierProvider(create: (_) => link, lazy: false),
      ChangeNotifierProvider(create: (_) => p, lazy: false),
      ChangeNotifierProvider(create: (_) => notif ?? Notif(supported: false), lazy: false),
      ChangeNotifierProvider(create: (_) => updates ?? Updates(enabled: false), lazy: false),
      ChangeNotifierProvider(create: (_) => water ?? Water(), lazy: false),
      ChangeNotifierProvider(create: (_) => performa ?? Performa(), lazy: false),
      ChangeNotifierProvider(create: (_) => s, lazy: false),
    ],
    child: child,
  );
}

class BotjahApp extends StatelessWidget {
  const BotjahApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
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
  int _tab = 0;
  late final _device = context.read<BotjahDevice>();
  late final _link = context.read<BotjahLink>();
  late final _progress = context.read<Progress>();
  late final _social = context.read<Social>();
  late final _notif = context.read<Notif>();
  late final _updates = context.read<Updates>();
  late final _water = context.read<Water>();
  String _waterSent = '';
  late bool _visible = !_notif.headless;
  Timer? _minute;

  final _opened = {0}; // tab dibangun saat pertama dibuka, supaya mulai lebih cepat

  void go(int tab) => setState(() => _opened.add(_tab = tab));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<Inbox>().onNew = _fromDevice;
    _social.onEvent = _fromFriend;
    _progress
      ..onBadge = ((b) => _say('Lencana baru: ${b.title}', b.icon))
      ..onLevel = _levelUp;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _context();
      _syncWater();
      _notif.onOpen = _openTarget;
      _updates
        ..onNew = ((v) => _say('Aplikasi versi $v tersedia. Buka Pengaturan untuk mengunduh.', Icons.system_update_rounded, target: 'botjah', title: 'Versi baru BOTJAH'))
        ..check();
    });
    _device.addListener(_context);
    _water.addListener(_syncWater);
    _progress.addListener(_syncWater);
    _minute = Timer.periodic(const Duration(minutes: 1), (_) => _progress.roll());
  }

  void _context() => _progress.setContext(friend: _social.friends.isNotEmpty, couple: _social.partner != null, virtual: _device.isDemo);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _device.removeListener(_context);
    _water.removeListener(_syncWater);
    _progress.removeListener(_syncWater);
    _minute?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _visible = true;
      _progress.roll();
      _social.setForeground(true);
      if (_social.openChat != null) _readOpen();
      _link.ble.retry();
      _updates.check();
      _notif
        ..clear('botjah')
        ..clear('minum')
        ..refresh();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      _visible = false;
      _social.setForeground(false);
    }
  }

  /// Jadwal atau jumlah gelas berubah: kabari BOTJAH dan alarm Android.
  void _syncWater() {
    final n = _progress.count(Act.water), day = _progress.today, key = '$day $n ${_water.active}';
    if (key == _waterSent) return;
    _waterSent = key;
    if (n > 0) _notif.clear('minum');
    _link.setWater(_water.payload(n));
    _notif.water(_water.active, n, day);
  }

  void _readOpen() {
    final f = _social.friends.where((f) => f.id == _social.openChat).firstOrNull;
    if (f == null) return;
    _social.read(f);
    _notif.clear(f.id);
  }

  /// Notifikasi diketuk.
  void _openTarget(String target) {
    if (!mounted || _device.deviceMac.isEmpty) return;
    final nav = Navigator.of(context);
    final f = _social.friends.where((f) => f.id == target).firstOrNull;
    if (f != null && _social.openChat == f.id) return;
    nav.popUntil((r) => r.isFirst);
    go(target == 'botjah' || target == 'minum' ? 0 : 2);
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
    final b = Backdrop.all.where((b) => b.level == l).firstOrNull;
    _say('Naik ke level $l: ${_progress.levelName}!${b == null ? '' : ' Latar ${b.name} terbuka.'}', Icons.auto_awesome_rounded);
  }

  /// Sentuhan dan suara dari BOTJAH. Pelukan diteruskan ke pasangan, suara ke teman yang dipilih.
  bool _fromDevice(InboxItem i) {
    if (!mounted) return false;
    HapticFeedback.mediumImpact();
    final w = _social.walkieFriend, p = _social.partner;
    if (i.voice != null && w != null) {
      _social.walkieTo = null;
      _social.sendVoice(w, i.voice!);
      _say('Suara dikirim ke ${w.name}', Icons.graphic_eq_rounded);
      return true;
    }
    if (i.action == 0 && p != null) {
      _social.sendAction(p, 'hug');
      _say('Pelukan dikirim ke ${p.name}', Icons.favorite_rounded);
      return true;
    }
    _say(i.voice != null ? '${_device.name} mengirim pesan suara' : i.action == 0 ? '${_device.name} memelukmu' : '${_device.name} mengirim ${i.title}',
        i.voice != null ? Icons.graphic_eq_rounded : Icons.favorite_rounded, target: 'botjah');
    return false;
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
          _link.notifyMessage(f.name, 'Minum dulu, yuk!');
        case 'voice':
          _link.voiceArrived(f.name);
        case 'text':
          _link.notifyMessage(f.name, e.text);
        case 'bye' || 'cx':
          break;
        default:
          _link.notifyMessage('Teman', e.text);
      }
    }
    if (_visible && _social.openChat == f.id && const {'text', 'voice', 'hug', 'pinch', 'miss', 'sip'}.contains(e.kind)) return;
    final more = f.unread > 1 ? ' (${f.unread})' : '';
    _say(e.kind == 'text' && _visible ? '${f.name}: ${e.text}' : e.text, target: f.id, title: '${f.name}$more', switch (e.kind) { 'text' => Icons.chat_bubble_rounded, 'voice' => Icons.graphic_eq_rounded, 'sip' => Icons.water_drop_rounded, 'req' || 'acc' => Icons.person_add_rounded, 'bye' || 'cx' => Icons.person_off_rounded, _ => Icons.favorite_rounded });
  }

  static const _screens = [HomeScreen(), MissionsScreen(), FriendsScreen(), SettingsScreen()];

  @override
  Widget build(BuildContext context) {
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
          const NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Beranda'),
          NavigationDestination(icon: icon(Icons.flag_rounded, gifts), label: 'Misi'),
          NavigationDestination(icon: icon(Icons.group_rounded, unread), label: 'Teman'),
          NavigationDestination(icon: icon(Icons.tune_rounded, news), label: 'Pengaturan'),
        ],
      )),
    );
  }
}
