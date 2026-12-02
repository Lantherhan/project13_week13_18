import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:faculty_consultation_scheduler/main.dart';

void main() {
  testWidgets('shows the consultation scheduler preview', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SchedulerHome(api: _OfflineApi())),
    );
    await tester.pump();

    expect(find.text('Faculty Consultation Scheduler'), findsOneWidget);
    expect(find.text('WEEK 13'), findsOneWidget);
    expect(find.text('Automation Foundation'), findsOneWidget);
    expect(find.textContaining('Preview data'), findsOneWidget);
  });

  testWidgets('continues a consultation request after signing in', (
    WidgetTester tester,
  ) async {
    final api = _BookingApi();
    await tester.pumpWidget(MaterialApp(home: SchedulerHome(api: api)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Request consultation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request consultation'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'student@example.test',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'password-with-12-chars',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Request a consultation'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Project planning');
    await tester.tap(find.text('Request slot'));
    await tester.pumpAndSettle();

    expect(api.appointmentRequests, 1);
    expect(find.text('Consultation requested and saved.'), findsOneWidget);
  });

  testWidgets('availability navigation shows the slot view', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SchedulerHome(api: _OfflineApi())),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Faculty availability'), findsNWidgets(2));
    expect(find.text('Capstone project consultation'), findsNothing);
  });
}

class _OfflineApi extends SchedulerApi {
  @override
  Future<bool> checkHealth() async => false;
}

class _BookingApi extends SchedulerApi {
  int appointmentRequests = 0;

  @override
  Future<bool> checkHealth() async => true;

  @override
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async => {
    'token': 'test-token',
    'user': {
      'id': 42,
      'name': 'Test Student',
      'email': email,
      'role': 'student',
    },
  };

  @override
  Future<List<Map<String, dynamic>>> getList(String path, String token) async {
    if (path == '/slots') {
      return [
        {
          'id': 17,
          'startsAt': DateTime.now()
              .add(const Duration(days: 1))
              .toIso8601String(),
          'endsAt': DateTime.now()
              .add(const Duration(days: 1, minutes: 30))
              .toIso8601String(),
          'status': 'available',
          'facultyName': 'Demo Faculty',
        },
      ];
    }
    return [];
  }

  @override
  Future<void> createAppointment({
    required String token,
    required dynamic slotId,
    required String topic,
  }) async {
    appointmentRequests++;
  }
}
