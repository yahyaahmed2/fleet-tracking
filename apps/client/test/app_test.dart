import 'package:client/src/app/app.dart';
import 'package:client/src/features/auth/data/data_sources/auth_session_storage.dart';
import 'package:client/src/features/auth/domain/entities/auth_session.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySessionStorage implements AuthSessionStorage {
  @override
  Future<AuthSession?> read() async => null;

  @override
  Future<void> write(AuthSession session) async {}

  @override
  Future<void> clear() async {}
}

void main() {
  testWidgets('shows login after restoring an empty session', (tester) async {
    await tester.pumpWidget(FleetApp(sessionStorage: _MemorySessionStorage()));
    await tester.pump();

    expect(find.text('Sign in to Fleet Live'), findsOneWidget);
  });
}
