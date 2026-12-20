import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

const _bridge = MethodChannel('com.earlysleep.app/alarm');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EarlySleepApp());
}

class EarlySleepApp extends StatelessWidget {
  const EarlySleepApp({super.key});

  @override
  Widget build(BuildContext context) {
    return prism.PrismApp(
      theme: prism.ThemeData(
        colorScheme: prism.ColorScheme.fromSeed(
          seedColor: const Color(0xFF7886DA),
          style: prism.ColorStyle.soft,
        ),
      ),
      home: const SleepHome(),
    );
  }
}

class SleepHome extends StatefulWidget {
  const SleepHome({super.key});

  @override
  State<SleepHome> createState() => _SleepHomeState();
}

class _SleepHomeState extends State<SleepHome> {
  Map<String, dynamic> _status = const {};
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final result = await _bridge.invokeMapMethod<String, dynamic>('status');
      if (mounted) setState(() => _status = result ?? {});
    } on PlatformException catch (e) {
      if (mounted) setState(() => _message = e.message ?? e.code);
    }
  }

  Future<void> _invoke(String method) async {
    try {
      await _bridge.invokeMethod<void>(method);
      await _refresh();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _message = e.message ?? e.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _status['remindersEnabled'] == true;
    final ready = _status['notificationsEnabled'] == true;
    return prism.Surface(
      color: const Color(0xFF111624),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Text('早点睡', style: TextStyle(fontSize: 34, color: Color(0xFFF4F1FF), fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                const Text('给今晚留一点安静。', style: TextStyle(fontSize: 16, color: Color(0xFFC1C4D8))),
                const SizedBox(height: 30),
                const Text('23:00', style: TextStyle(fontSize: 64, color: Color(0xFFC2C9FF), fontWeight: FontWeight.w600)),
                const Text('每日睡眠提醒', style: TextStyle(fontSize: 15, color: Color(0xFFE4E6F4))),
                const SizedBox(height: 26),
                prism.Card(
                  inert: true,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(enabled ? '提醒已启用' : '提醒已关闭', style: const TextStyle(fontSize: 21)),
                        const SizedBox(height: 8),
                        prism.TonalButton(
                          onPressed: () => _invoke(enabled ? 'disableReminder' : 'enableReminder'),
                          label: enabled ? '关闭提醒' : '开启提醒',
                        ),
                        const SizedBox(height: 12),
                        prism.TonalButton(
                          onPressed: () => _invoke('testReminder'),
                          label: '5 秒后测试提醒',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                prism.Card(
                  inert: true,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('后台提醒诊断', style: TextStyle(fontSize: 21)),
                        const SizedBox(height: 12),
                        Text(ready ? '通知权限：可用' : '通知已关闭，请在系统设置里开启'),
                        const SizedBox(height: 8),
                        Text('下次闹钟：${_status['nextTrigger'] ?? '未知'}'),
                        const SizedBox(height: 12),
                        prism.TonalButton(onPressed: _refresh, label: '刷新状态'),
                      ],
                    ),
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 16),
                  Text(_message!, style: const TextStyle(color: Color(0xFFFFC0B5))),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
