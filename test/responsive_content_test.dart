import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futebol_racha/widgets/responsive_content.dart';

void main() {
  testWidgets('supports mobile and tablet content widths', (tester) async {
    double? childWidth;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    Future<void> pumpAtWidth(double width) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      childWidth = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                height: 400,
                child: ResponsiveContent(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      childWidth = constraints.maxWidth;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpAtWidth(360);
    expect(childWidth, 336);

    await pumpAtWidth(1024);
    expect(childWidth, 852);
  });
}
