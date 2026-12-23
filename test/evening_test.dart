import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/styles/evening.dart';

void main() {
  testWidgets(
    'Unavailable artwork leaves a local illustration and a stable layout',
    (tester) async {
      for (final plane in [false, true]) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SizedBox(
                width: 320,
                height: 150,
                child: EveningArt('missing-art.jpg', plane: plane),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final drawing = find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is EveningSky,
        );
        expect(drawing, findsOneWidget);
        expect(tester.getSize(drawing).height, 150);
        expect(tester.getSize(drawing).width, closeTo(plane ? 118.4 : 320, .1));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
