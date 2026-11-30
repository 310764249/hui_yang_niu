import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intellectual_breed/app/models/cattle.dart';
import 'package:intellectual_breed/app/models/cattle_event.dart';
import 'package:intellectual_breed/app/models/simple_event.dart';
import 'package:intellectual_breed/app/modules/cattle_detail/controllers/cattle_detail_controller.dart';
import 'package:intellectual_breed/app/modules/cattle_detail/views/cattle_detail_view.dart';
import 'package:intellectual_breed/app/modules/event_list/controllers/event_list_controller.dart';
import 'package:intellectual_breed/app/modules/event_list/views/event_list_view.dart';

const _date = '2026-11-30';
const _sources = {'ai': 1, 'string-ai': '1', 'manual': 0, 'legacy': null};

void main() {
  testWidgets('event list badges appear only beside AI event titles', (
    tester,
  ) async {
    await _openPage(
      tester,
      page: const EventListView(),
      register: () => Get.put<EventListController>(_EventListController()),
      arguments: EventsArgument('/api/test', '事件列表', '/create', '事件'),
    );

    expect(find.text('AI'), findsNWidgets(2));
    expect(find.text('耳号-manual'), findsOneWidget);
    expect(find.text('耳号-legacy'), findsOneWidget);
    _expectBadgeAtUpperRight(tester, '耳号-ai');
    _expectBadgeAtUpperRight(tester, '耳号-string-ai', badgeIndex: 1);
  });

  testWidgets('cattle production records badge only AI events', (tester) async {
    await _openPage(
      tester,
      page: const CattleDetailView(),
      register:
          () => Get.put<CattleDetailController>(_CattleDetailController()),
      arguments: _Cattle(),
    );

    await tester.tap(find.text('生产记录'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('AI'), findsNWidgets(2));
    expect(find.text('manual'), findsOneWidget);
    expect(find.text('legacy'), findsOneWidget);
    _expectBadgeAtUpperRight(tester, 'ai');
    _expectBadgeAtUpperRight(tester, 'string-ai', badgeIndex: 1);
  });
}

Future<void> _openPage(
  WidgetTester tester, {
  required Widget page,
  required VoidCallback register,
  required Object arguments,
}) async {
  addTearDown(Get.reset);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(375, 813);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ScreenUtilInit(
      builder:
          (context, child) => GetMaterialApp(
            home: const SizedBox.shrink(),
            getPages: [
              GetPage(
                name: '/test',
                page: () => page,
                binding: BindingsBuilder(register),
                transition: Transition.noTransition,
              ),
            ],
          ),
    ),
  );
  Get.toNamed('/test', arguments: arguments);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void _expectBadgeAtUpperRight(
  WidgetTester tester,
  String title, {
  int badgeIndex = 0,
}) {
  final badge = tester.getRect(find.text('AI').at(badgeIndex));
  final titleRect = tester.getRect(find.text(title));
  expect(badge.left, greaterThanOrEqualTo(titleRect.right));
  expect(badge.center.dy, closeTo(titleRect.center.dy, 5));
}

class _EventListController extends EventListController {
  @override
  Future<void> searchEventsList({bool isRefresh = true}) async {
    items.assignAll(
      _sources.entries.map(
        (entry) => SimpleEvent.fromJson({
          'id': entry.key,
          'cowCode': entry.key,
          'executor': '测试',
          'created': _date,
          'rowVersion': '',
          if (entry.value != null) 'source': entry.value,
        }),
      ),
    );
    isLoading.value = false;
  }
}

class _Cattle extends Fake implements Cattle {}

class _CattleDetailController extends CattleDetailController {
  @override
  Future<void> getCattleTotalData() async {
    items.assignAll(
      _sources.entries.map(
        (entry) => CattleEvent.fromJson({
          'id': entry.key,
          'busiId': entry.key,
          'date': _date,
          'created': _date,
          'rowVersion': '',
          'tenantId': '',
          'calvNum': 0,
          'category': 0,
          'type': 24,
          'content': entry.key,
          if (entry.value != null) 'source': entry.value,
        }),
      ),
    );
  }
}
