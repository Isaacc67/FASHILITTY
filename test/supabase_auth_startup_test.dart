import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tarcare/services/auth/supabase_auth_repository.dart';

void main() {
  test(
    'startup stays loading until the saved session profile is ready',
    () async {
      const userId = '12345678-aaaa-4444-8888-123456789012';
      final profileRequested = Completer<void>();
      final releaseProfile = Completer<void>();
      final client = SupabaseClient(
        'https://example.invalid',
        'test-key',
        httpClient: MockClient((request) async {
          expect(request.url.path, '/rest/v1/profiles');
          expect(request.url.queryParameters['id'], 'eq.$userId');
          profileRequested.complete();
          await releaseProfile.future;
          return http.Response(
            jsonEncode([
              {
                'id': userId,
                'full_name': 'Test Student',
                'institutional_id': '2414248',
                'email': 'test@example.invalid',
                'account_type': 'student',
                'role': 'reporter',
              },
            ]),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final auth = SupabaseAuthRepository(client);
      addTearDown(auth.dispose);
      final startupFinished = Completer<void>();
      auth.addListener(() {
        if (!auth.isLoading && !startupFinished.isCompleted) {
          startupFinished.complete();
        }
      });

      expect(auth.isLoading, isTrue);
      expect(auth.currentUser, isNull);

      await client.auth.setInitialSession(
        jsonEncode({
          'access_token': 'test-token',
          'refresh_token': 'test-refresh',
          'token_type': 'bearer',
          'user': {'id': userId, 'aud': 'authenticated'},
        }),
      );
      await profileRequested.future;
      expect(auth.isLoading, isTrue);

      releaseProfile.complete();
      await startupFinished.future;
      expect(auth.isLoading, isFalse);
      expect(auth.currentUser?.id, userId);
    },
  );
}
