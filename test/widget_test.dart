import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusnflow/main.dart';

void main() {
  testWidgets('Main destinations open and return to Home', (tester) async {
    await tester.pumpWidget(const FocusNFlowApp());
    expect(find.text('FocusNFlow'), findsOneWidget);

    final destinations = {
      Icons.meeting_room_outlined: 'Discover rooms by capacity',
      Icons.groups_outlined: 'Create course groups',
      Icons.calendar_month_outlined: 'Plan study tasks',
      Icons.person_outline: 'Manage your account',
      Icons.home_outlined: 'Find a room, organize',
    };

    for (final destination in destinations.entries) {
      await tester.tap(find.byIcon(destination.key));
      await tester.pumpAndSettle();
      expect(find.textContaining(destination.value), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
