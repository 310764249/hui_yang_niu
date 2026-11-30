import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intellectual_breed/app/models/user_resource.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/controllers/intelligent_controller.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/view/intelligent_page.dart';
import 'package:intellectual_breed/app/services/colors.dart';
import 'package:intellectual_breed/app/services/user_info_tool.dart';
import 'package:intellectual_breed/generated/assets.dart';

void main() {
  testWidgets('welcome page uses home blue and keeps the guidance layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    const recorder = MethodChannel('com.llfbandit.record/messages');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(recorder, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(recorder, null));

    final previousUser = UserInfoTool.user;
    UserInfoTool.user = UserResource(
      userId: 'test-user',
      nickName: '大吉123',
      type: 1,
      status: 1,
      farmerType: 1,
    );
    addTearDown(() => UserInfoTool.user = previousUser);
    Get.put(IntelligentController());
    addTearDown(Get.reset);

    await tester.pumpWidget(
      ScreenUtilInit(
        builder: (context, child) => const GetMaterialApp(home: IntelligentPage()),
      ),
    );
    await tester.pumpAndSettle();

    final title = find.text('AI 养牛助手');
    final image =
        find.image(const AssetImage(Assets.imagesIcIntelligentNoData));
    final greeting = find.text('大吉123，你好，我是你的 AI 养牛助手。');
    final voice = find.text(
      '按住下方麦克风说话，可以安排我帮你创建牛只档案，录入牛只健康繁殖信息，生成收支报表和日粮配方。',
    );
    final keyboard = find.text('也可以直接打字，我会更好识别你的意图。');

    expect(title, findsOneWidget);
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    final sendButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.send),
    );
    expect(appBar.backgroundColor, SaienteColors.blue275CF3);
    expect(appBar.foregroundColor, Colors.white);
    expect(appBar.titleTextStyle?.fontSize, 18);
    expect(appBar.titleTextStyle?.fontWeight, FontWeight.bold);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      Colors.white,
    );
    expect(sendButton.style?.backgroundColor?.resolve({}), appBar.backgroundColor);
    expect(sendButton.style?.foregroundColor?.resolve({}), Colors.white);
    expect(tester.getTopLeft(image).dy, lessThan(120));
    expect(tester.getBottomLeft(image).dy,
        lessThan(tester.getTopLeft(greeting).dy));
    expect(
        tester.getTopLeft(greeting).dy, lessThan(tester.getTopLeft(voice).dy));
    expect(
        tester.getTopLeft(voice).dy, lessThan(tester.getTopLeft(keyboard).dy));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
