import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlyfavs/main.dart';
import 'package:onlyfavs/services/auth_service.dart';
import 'package:onlyfavs/services/post_service.dart';
import 'package:onlyfavs/services/profile_service.dart';
import 'package:visibility_detector/visibility_detector.dart';

Future<void> mountTestApp(
  WidgetTester tester, {
  required AuthService auth,
  required ProfileService profiles,
  PostService? posts,
}) async {
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
    profiles.dispose();
    posts?.dispose();
  });
  await tester.pumpWidget(
    OnlyFavsApp(
      authService: auth,
      profileService: profiles,
      postService: posts,
    ),
  );
  await tester.pumpAndSettle();
}

void useImmediatePostVisibility() {
  final controller = VisibilityDetectorController.instance;
  final interval = controller.updateInterval;
  controller.updateInterval = Duration.zero;
  addTearDown(() => controller.updateInterval = interval);
}
