import 'package:early_sleep/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Map<String, dynamic> state;
  late List<String> calls;
  setUp(() {
    state = {
      'time': '22:45',
      'daily': true,
      'guard': true,
      'running': true,
      'volume': 4,
      'max': 7,
      'notifications': true,
      'exact': true,
      'vibrate': true,
      'tone': 'star',
      'next': DateTime.now()
          .add(const Duration(hours: 1))
          .millisecondsSinceEpoch,
    };
    calls = [];
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call.method);
      if (call.method == 'tone') state['tone'] = call.arguments;
      if (call.method == 'test')
        state['testAt'] = DateTime.now()
            .add(const Duration(seconds: 15))
            .millisecondsSinceEpoch;
      if (call.method == 'cancelTest') state['testAt'] = 0;
      return state;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  Future<void> open(WidgetTester tester, {double width = 360}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const BedtimeApp());
    await tester.pump(const Duration(milliseconds: 850));
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String name) async {
    final item = find.text(name);
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  }

  testWidgets('select and audition a tone independently of the alarm', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('22:45'), findsOneWidget);
    expect(find.text('守护运行中'), findsOneWidget);
    await tap(tester, '木琴');
    expect(state['tone'], 'wood');
    await tap(tester, '试听');
    await tap(tester, '停止');
    expect(calls, containsAllInOrder(['tone', 'preview', 'silence']));
    expect(calls, isNot(contains('test')));
  });
  testWidgets('schedule and cancel a background test on a narrow phone', (
    tester,
  ) async {
    await open(tester, width: 320);
    await tap(tester, '去后台测试');
    expect(calls, contains('test'));
    final cancel = find.textContaining('取消测试');
    expect(cancel, findsOneWidget);
    await tester.tap(cancel);
    await tester.pump();
    expect(calls, contains('cancelTest'));
    expect(find.text('去后台测试'), findsOneWidget);
  });
  testWidgets('zero alarm volume and inactive service remain visible', (
    tester,
  ) async {
    state['volume'] = 0;
    state['running'] = false;
    await open(tester);
    expect(find.text('守护未运行'), findsOneWidget);
    await tap(tester, '闹钟音量为零，点此调高');
    expect(calls, contains('volume'));
    await tap(tester, '检查提醒设置');
    expect(find.text('后台守护'), findsOneWidget);
    expect(calls, isNot(contains('test')));
  });
  testWidgets('display an active alarm and its stop control', (tester) async {
    state['active'] = true;
    await open(tester);
    await tap(tester, '停止响铃');
    expect(calls, contains('stop'));
  });
}
