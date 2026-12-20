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

void main() => runApp(p.PrismApp(
  debugShowCheckedModeBanner: false,
  theme: p.ThemeData(colorScheme: p.ColorScheme.fromSeed(
    seedColor: const Color(0xff5563be), style: p.ColorStyle.soft)),
  localizationsDelegates: [Chinese()],
  builder: (context, child) {
    final size = MediaQuery.sizeOf(context);
    return p.ViewScope(size: size, isMobile: size.width < 600, child: child!);
  },
  home: const Home(),
));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  static const channel = MethodChannel('com.earlysleep.app/alarm');
  Map<String,dynamic> data = {};
  String note = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    send('sync');
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) send('status');
  }
  Future<void> send(String action, [bool? value]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (action == 'pick') {
        if (await channel.invokeMethod<bool>('pick') != true) return;
        action = 'sync';
      }
      final response = await channel.invokeMapMethod<String,dynamic>(action, value);
      if (mounted) setState(() {
        data = response ?? {};
        note = action == 'test' ? '已安排测试，请立即锁屏，等待 15 秒。' : '';
      });
    } catch (e) {
      if (mounted) setState(() => note = '操作失败，请重试。  $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget panel(List<Widget> children) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    decoration: BoxDecoration(color: const Color(0xffffffff),borderRadius: BorderRadius.circular(24)),
    child: Column(children: children));
  Widget row(String title, String hint, String key, [String? button]) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 13),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,style: const TextStyle(fontSize: 16,fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(hint,style: const TextStyle(fontSize: 13,color: Color(0xff646b86))),
      ])),
      const SizedBox(width: 8),
      if (button == null) p.Switch(value: data[key] == true,semanticLabel: title,
        onChanged: busy ? null : (v) => send(key,v))
      else p.TonalButton(label: button,onPressed: busy ? null : () => send(key)),
    ]));
  @override
  Widget build(BuildContext context) {
    final next = DateTime.fromMillisecondsSinceEpoch(data['next'] ?? 0);
    final now = DateTime.now();
    final day = next.day == now.day ? '今天' : '明天';
    const gap = SizedBox(height: 16);
    return p.Surface(color: const Color(0xffeff1fa), child: DefaultTextStyle(
      style: const TextStyle(color: Color(0xff202641),fontSize: 15),
      child: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(padding: const EdgeInsets.all(20),children: [
          const Text('早点睡',style: TextStyle(fontSize: 30,fontWeight: FontWeight.bold)),
          gap,
          GestureDetector(onTap: () => send('pick'),child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: CustomPaint(painter: Night(),child: Padding(padding: const EdgeInsets.fromLTRB(24,28,20,44),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
                Text(data.isEmpty ? '正在读取…' : data['daily']==true ? '$day · 入睡提醒' : '提醒已暂停',
                  style: const TextStyle(color: Color(0xffcfd8ff))),
                Text(data['time'] ?? '--:--',style: const TextStyle(fontSize: 58,letterSpacing: -2,color: Color(0xffffffff))),
                const Text('轻触修改时间  ›',style: TextStyle(color: Color(0xffb8f3e2),fontSize: 14)),
              ]))))),
          gap,
          panel([
            row('每日提醒','到点响铃并振动','daily'),
            row('后台守护',data['daily']==true ? '用常驻通知保持服务运行' : '开启每日提醒后生效','guard'),
          ]),
          gap,
          panel([
            row('锁屏测试','15 秒后响铃一次','test','开始'),
            row('提醒通知',data['notifications']==true ? '通知已允许' : '请检查通知权限','notifications','设置'),
            row('电池优化',data['battery']==true ? '未限制后台运行' : '建议将测试版设为不优化','battery','查看'),
          ]),
          gap,
          if (note.isNotEmpty) Text(note,style: const TextStyle(color: Color(0xff454f9f))),
          if (data.isEmpty && !busy) p.TonalButton(label:'重新连接',onPressed: () => send('sync')),
        ]))))));
  }
}

class Night extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w=size.width, h=size.height;
    final rect=Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader=const LinearGradient(begin: Alignment.topLeft,end: Alignment.bottomRight,
      colors:[Color(0xff101a41),Color(0xff414987),Color(0xff928dc6)]).createShader(rect));
    final light=Paint()..color=const Color(0xffffefd2);
    for (var i=0;i<29;i++) {
      canvas.drawCircle(Offset(w*(0.5+(i*17%47)/100),h*(0.06+(i*23%71)/100)),i%3==0?1.3:0.6,light);
    }
    final moon=Offset(w*0.79,h*0.33);
    canvas.drawPath(Path.combine(PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center:moon,radius:w*.095)),
      Path()..addOval(Rect.fromCircle(center:moon+Offset(w*.039,-w*.036),radius:w*.086))),light);
    for(var i=0;i<3;i++){
      final y=h*(.67+.1*i);
      canvas.drawPath(Path()..moveTo(0,h)..lineTo(0,h*.92)..cubicTo(w*.35,h*1.06,w*.68,y-h*.18,w,y)
        ..lineTo(w,h)..close(),Paint()..color=[const Color(0xff55598b),const Color(0xff333c71),const Color(0xff1b254e)][i]);
    }
  }
  @override
  bool shouldRepaint(Night old) => false;
}
