import "dart:async";
import "package:flutter/material.dart" show Icons;
import "lake.dart";
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/prism_ui.dart' as p;

class Strings implements p.UiLocalizations {
  @override
  String get back => '返回';
  @override
  String get cancel => '取消';
  @override
  String get clearSearch => '清空搜索';
  @override
  String get close => '关闭';
  @override
  String get copy => '复制';
  @override
  String get cut => '剪切';
  @override
  String get dialog => '对话框';
  @override
  String get hidePassword => '隐藏密码';
  @override
  String get more => '更多';
  @override
  String get noSearchResults => '没有结果';
  @override
  String get paste => '粘贴';
  @override
  String get reset => '重置';
  @override
  String get select => '选择';
  @override
  String get search => '搜索';
  @override
  String get selectAll => '全选';
  @override
  String get showLess => '收起';
  @override
  String get showMore => '展开';
  @override
  String get showPassword => '显示密码';
  @override
  String get sort => '排序';
  @override
  String get submit => '提交';
}

class Chinese extends LocalizationsDelegate<p.UiLocalizations> {
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<p.UiLocalizations> load(Locale locale) async => Strings();
  @override
  bool shouldReload(Chinese old) => false;
}

void main() => runApp(const BedtimeApp());

const night = Color(0xff101627);
const panel = Color(0xff1c243b);
const ink = Color(0xfff5f5ff);
const muted = Color(0xffb4bfd9);
const lavender = Color(0xffc2c5ff);
const mint = Color(0xff8ee1c8);
const honey = Color(0xffffd59e);
const channel = MethodChannel('com.earlysleep.app/alarm');

class BedtimeApp extends StatelessWidget {
  const BedtimeApp({super.key});
  @override
  Widget build(BuildContext context) => p.PrismApp(
    debugShowCheckedModeBanner: false,
    theme: p.ThemeData(
      colorScheme: p.ColorScheme.fromSeed(
        seedColor: lavender,
        brightness: Brightness.dark,
        style: p.ColorStyle.soft,
      ),
    ),
    localizationsDelegates: [Chinese()],
    builder: (context, child) {
      final size = MediaQuery.sizeOf(context);
      return p.ViewScope(size: size, isMobile: size.width < 600, child: child!);
    },
    home: const Home(),
  );
}

class Press extends StatefulWidget {
  const Press(this.label, this.action, this.child, {super.key});
  final String label;
  final VoidCallback? action;
  final Widget child;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    button: true,
    enabled: widget.action != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: widget.action,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 110),
        scale: down ? 0.966 : 1.0,
        child: widget.child,
      ),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Map<String, dynamic> data = {};
  bool busy = false, details = false, playing = false;
  String error = '';
  Timer? ticker, previewTimer, refresh;
  bool get ready => data.isNotEmpty;
  bool get daily => data['daily'] == true;
  bool get active => data['active'] == true;
  bool get wood => data['tone'] == 'wood';
  bool get canTest =>
      data['notifications'] == true &&
      data['exact'] == true &&
      data['volume'] != 0;
  int get now => DateTime.now().millisecondsSinceEpoch;
  int get untilTest => (((data['testAt'] as int? ?? 0) - now) / 1000).ceil();
  bool get pending => (data['testAt'] ?? 0) > 0 && untilTest > -4;
  String get guardText => !daily
      ? '每日提醒已暂停'
      : data['guard'] != true
      ? '仅系统闹钟'
      : data['running'] == true
      ? '守护运行中'
      : '守护未运行';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    channel.setMethodCallHandler((call) async {
      if (mounted && call.method == 'previewError') {
        setState(() {
          playing = false;
          error = '铃声无法播放，请检查声音设置。';
        });
      }
    });
    send('sync');
    watch();
  }

  void watch() {
    ticker?.cancel();
    ticker = Timer.periodic(const Duration(seconds: 1), (tick) {
      if (!mounted || busy) return;
      if (pending ||
          active ||
          (data['testAt'] ?? 0) > 0 && untilTest >= -6 ||
          tick.tick % 10 == 0) {
        send('status');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    channel.setMethodCallHandler(null);
    ticker?.cancel();
    previewTimer?.cancel();
    refresh?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      watch();
      send('status');
    } else {
      ticker?.cancel();
      refresh?.cancel();
      if (playing) setState(() => playing = false);
    }
  }

  Future<void> send(String action, [Object? value]) async {
    if (busy) return;
    busy = true;
    try {
      if (action == 'pick') {
        if (await channel.invokeMethod<bool>('pick') != true) return;
        action = 'sync';
      }
      final result = await channel.invokeMapMethod<String, dynamic>(
        action,
        value,
      );
      if (!mounted) return;
      setState(() {
        data = result ?? data;
        if (action != 'status') error = '';
        if (action == 'preview') {
          playing = true;
          previewTimer?.cancel();
          previewTimer = Timer(Duration(milliseconds: wood ? 3500 : 4200), () {
            if (mounted) setState(() => playing = false);
          });
        }
        if (['tone', 'test', 'silence'].contains(action) || active)
          playing = false;
      });
      if (['guard', 'sync', 'daily', 'stop', 'snooze'].contains(action)) {
        refresh?.cancel();
        refresh = Timer(const Duration(milliseconds: 650), () {
          if (mounted) send('status');
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '操作未完成，请稍后重试。');
    } finally {
      busy = false;
    }
  }

  String countdown() {
    if (!ready) return '正在读取提醒时间';
    if (!daily) return '每日提醒已暂停';
    final minutes = (((data['next'] as int) - now) / 60000).ceil().clamp(
      0,
      1440,
    );
    if (minutes == 0) return '即将提醒';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return '距提醒还有 ${hours > 0 ? "$hours 小时 " : ""}${rest > 0 ? "$rest 分钟" : ""}'
        .trim();
  }

  String lastEvent() {
    if (pending) return untilTest > 0 ? '$untilTest 秒后测试响铃' : '等待闹钟触发';
    if ((data['testAt'] ?? 0) > 0) return '未收到测试闹钟，请检查后台权限';
    if ((data['firedAt'] ?? 0) == 0) return '尚无记录';
    final date = DateTime.fromMillisecondsSinceEpoch(data['firedAt']);
    String two(int n) => n.toString().padLeft(2, '0');
    final time =
        '${date.month}/${date.day}  ${two(date.hour)}:${two(date.minute)}';
    final state =
        const {
          'started': '已启动播放',
          'alternate': '已改用备用铃声',
          'muted': '闹钟音量为零',
          'received': '已收到闹钟',
          'backup': '已发备用通知',
          'failed': '播放失败',
        }[data['last']] ??
        '已触发';
    return '$time  ${data["wasTest"] == true ? "测试" : "提醒"} · $state';
  }

  Widget label(
    String t, {
    double size = 15,
    Color color = ink,
    FontWeight weight = FontWeight.w500,
  }) => Text(
    t,
    style: TextStyle(
      fontSize: size,
      height: 1.36,
      color: color,
      fontWeight: weight,
    ),
  );
  Widget circle(IconData icon, Color color, {double size = 38}) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .105),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, color: color, size: size * .54),
  );
  Widget box(List<Widget> children) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      color: panel,
      border: Border.all(color: const Color(0x15ffffff)),
    ),
    child: Column(children: children),
  );
  Widget get divider => Container(
    height: 1,
    margin: const EdgeInsets.only(left: 50),
    color: const Color(0x12ffffff),
  );
  Widget toggle(String key, String title) => p.Switch(
    value: data[key] == true,
    semanticLabel: title,
    onChanged: ready ? (value) => send(key, value) : null,
  );
  Widget line(
    IconData icon,
    Color color,
    String title,
    Widget end, {
    String? subtitle,
    VoidCallback? tap,
  }) {
    final child = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          circle(icon, color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(title, size: 16, weight: FontWeight.w600),
                if (subtitle != null) label(subtitle, size: 12.5, color: muted),
              ],
            ),
          ),
          const SizedBox(width: 6),
          end,
        ],
      ),
    );
    return tap == null ? child : Press(title, tap, child);
  }

  Widget action(
    String title,
    IconData icon,
    VoidCallback onTap, {
    Color fill = lavender,
  }) => Press(
    title,
    onTap,
    Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        color: fill,
      ),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: night, size: 22),
          const SizedBox(width: 8),
          Flexible(
            child: label(
              title,
              size: 16,
              weight: FontWeight.bold,
              color: night,
            ),
          ),
        ],
      ),
    ),
  );
  Widget hero() {
    final s = MediaQuery.sizeOf(context);
    final compact = s.height - MediaQuery.paddingOf(context).top < 746;
    final safe = MediaQuery.paddingOf(context).top;
    final height = (s.height - 462).clamp(244.0, 316.0) + safe;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(child: CustomPaint(painter: Lake())),
          Positioned(
            left: 22,
            top: safe + 6,
            right: 14,
            child: Row(
              children: [
                const Icon(Icons.nightlight_round, size: 21, color: honey),
                const SizedBox(width: 6),
                label('早点睡', size: 19, weight: FontWeight.w600),
                const Spacer(),
                Press(
                  '后台设置',
                  () => setState(() => details = true),
                  SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: circle(Icons.tune_rounded, ink, size: 38),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 24,
            right: s.width.clamp(0.0, 530.0) * .33,
            top: safe + (compact ? 53 : 74),
            bottom: height * .35,
            child: Press(
              '修改提醒时间',
              () => send('pick'),
              FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          data['time'] ?? '– – : – –',
                          style: const TextStyle(
                            fontSize: 70,
                            height: 1.1,
                            letterSpacing: -2.6,
                            fontWeight: FontWeight.w500,
                            color: ink,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: Color(0xffe0e3ff),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    label(
                      countdown(),
                      size: 15,
                      color: const Color(0xffeceaff),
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

  Widget tone(bool isWood) {
    final on = wood == isWood;
    final title = isWood ? '木琴' : '星光';
    return Expanded(
      child: Press(
        title,
        () => send('tone', isWood ? 'wood' : 'star'),
        AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          decoration: BoxDecoration(
            color: on ? const Color(0xff40496d) : const Color(0xff121a2e),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                on
                    ? Icons.check_rounded
                    : (isWood
                          ? Icons.forest_outlined
                          : Icons.auto_awesome_outlined),
                size: 16,
                color: on ? ink : muted,
              ),
              const SizedBox(width: 5),
              Flexible(child: label(title, color: on ? ink : muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget get arrow => const Icon(Icons.chevron_right_rounded, color: muted);
  Widget issue(String title, String key) => Press(
    title,
    () => send(key),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: honey, size: 19),
          const SizedBox(width: 8),
          Expanded(child: label(title, color: honey, size: 14)),
          arrow,
        ],
      ),
    ),
  );
  Widget check(
    String title,
    IconData icon,
    String value,
    String key, {
    bool good = true,
  }) => line(
    icon,
    good ? mint : honey,
    title,
    arrow,
    subtitle: value,
    tap: () => send(key),
  );
  Widget feedback() {
    if (error.isEmpty) return const SizedBox.shrink();
    return Press(
      '重试',
      () => send('sync'),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: label('$error  点击重试', color: honey),
      ),
    );
  }

  Widget alarms() => Column(
    children: [
      action(
        '停止响铃',
        Icons.stop_circle_outlined,
        () => send('stop'),
        fill: mint,
      ),
      Press(
        '稍后提醒',
        () => send('snooze'),
        Padding(padding: const EdgeInsets.all(14), child: label('再等 10 分钟')),
      ),
    ],
  );
  Widget mainPage() => ListView(
    key: const PageStorageKey('home'),
    padding: EdgeInsets.zero,
    children: [
      hero(),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            feedback(),
            if (active) alarms(),
            box([
              line(
                Icons.alarm_rounded,
                lavender,
                '每日提醒',
                toggle('daily', '每日提醒'),
              ),
              divider,
              line(
                Icons.graphic_eq_rounded,
                honey,
                '提醒铃声',
                Press(
                  playing ? '停止试听' : '试听',
                  active ? null : () => send(playing ? 'silence' : 'preview'),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          playing
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          color: lavender,
                          size: 23,
                        ),
                        label(playing ? '停止' : '试听', size: 14, color: lavender),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [tone(false), const SizedBox(width: 10), tone(true)],
              ),
              const SizedBox(height: 12),
              divider,
              line(
                Icons.vibration_rounded,
                mint,
                '同时振动',
                toggle('vibrate', '同时振动'),
              ),
            ]),
            const SizedBox(height: 10),
            line(
              Icons.shield_outlined,
              data['running'] == true ? mint : muted,
              '后台提醒',
              arrow,
              subtitle: ready ? guardText : '读取中',
              tap: () => setState(() => details = true),
            ),
            if (ready && data['volume'] == 0) issue('闹钟音量为零，点此调高', 'volume'),
            if (ready && data['notifications'] != true)
              issue('请开启通知，方便在后台停止响铃', 'notifications'),
            if (ready && data['exact'] != true) issue('请允许精确闹钟', 'exact'),
            if (data['dnd'] == true) issue('勿扰模式可能会静音', 'volume'),
            const SizedBox(height: 8),
            if (!active)
              action(
                pending
                    ? '取消测试 · ${untilTest.clamp(0, 15)} 秒'
                    : canTest || !ready
                    ? '去后台测试'
                    : '检查提醒设置',
                pending ? Icons.close_rounded : Icons.timer_outlined,
                () {
                  if (pending) {
                    send('cancelTest');
                  } else if (!canTest) {
                    setState(() => details = true);
                  } else {
                    send('test');
                  }
                },
              ),
            const SizedBox(height: 10),
            Center(
              child: label(
                pending ? lastEvent() : '自动回到桌面，15 秒后响铃',
                size: 13,
                color: muted,
              ),
            ),
            if (ready &&
                !pending &&
                ((data['testAt'] ?? 0) > 0 || (data['firedAt'] ?? 0) > 0))
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: label(lastEvent(), size: 13, color: honey),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget settings() => SafeArea(
    child: ListView(
      key: const PageStorageKey('settings'),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Row(
          children: [
            Press(
              '返回',
              () => setState(() => details = false),
              SizedBox.square(
                dimension: 48,
                child: Center(child: circle(Icons.arrow_back_rounded, ink)),
              ),
            ),
            const SizedBox(width: 10),
            label('后台提醒', size: 22, weight: FontWeight.w600),
          ],
        ),
        const SizedBox(height: 20),
        feedback(),
        if (active) alarms(),
        box([
          line(
            Icons.shield_outlined,
            mint,
            '后台守护',
            toggle('guard', '后台守护'),
            subtitle: guardText,
          ),
          divider,
          check(
            '闹钟音量',
            Icons.volume_up_rounded,
            '${data["volume"] ?? 0} / ${data["max"] ?? 0}  ·  ${data["dnd"] == true ? "勿扰已开" : "系统声音设置"}',
            'volume',
            good: data['volume'] != 0,
          ),
          divider,
          check(
            '提醒通知',
            Icons.notifications_none_rounded,
            data['notifications'] == true ? '已允许' : '未开启',
            'notifications',
            good: data['notifications'] == true,
          ),
          if (data['exact'] != true) ...[
            divider,
            check('精确闹钟', Icons.alarm_rounded, '需要授权', 'exact', good: false),
          ],
          divider,
          check(
            '电池优化',
            Icons.battery_saver_outlined,
            data['battery'] == true ? '已设为不优化' : '可在系统中选择不优化',
            'battery',
            good: data['battery'] == true,
          ),
        ]),
        const SizedBox(height: 22),
        label('最近一次提醒', size: 17, weight: FontWeight.w600),
        const SizedBox(height: 8),
        label(lastEvent(), color: mint, size: 14),
        const SizedBox(height: 22),
        label('后台测试', size: 17, weight: FontWeight.w600),
        const SizedBox(height: 8),
        label(
          '回到首页点「去后台测试」，保持屏幕亮着或打开其他应用。响铃后下拉通知栏，可停止或延后 10 分钟。测试铃声最多持续 20 秒。',
          size: 14,
          color: muted,
        ),
        const SizedBox(height: 12),
        label(
          '如果没有响铃，请允许自启动和后台运行，并检查闹钟音量。强行停止应用后，请重新打开一次以恢复提醒。',
          size: 14,
          color: muted,
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !details,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && details) setState(() => details = false);
    },
    child: p.Surface(
      color: night,
      child: DefaultTextStyle(
        style: const TextStyle(
          color: ink,
          fontSize: 15,
          decoration: TextDecoration.none,
        ),
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 530),
              child: details ? settings() : mainPage(),
            ),
          ),
        ),
      ),
    ),
  );
}
