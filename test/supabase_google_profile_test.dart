import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tarcare/models/app_user.dart';
import 'package:tarcare/services/auth/profile_cache.dart';
import 'package:tarcare/services/auth/supabase_auth_repository.dart';

void main() {
  test('active profile refresh reads the same account cache offline', () async {
    const userId = '12345678-aaaa-4444-8888-123456789012';
    var offline = false;
    final client = SupabaseClient(
      'https://example.invalid',
      'test-key',
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/logout') {
          return http.Response('', 204, request: request);
        }
        if (offline) throw http.ClientException('Offline', request.url);
        final row = {
          'id': userId,
          'full_name': 'Test Student',
          'institutional_id': '2414248',
          'email': 'test@example.invalid',
          'account_type': 'student',
          'role': 'reporter',
        };
        return http.Response(
          jsonEncode(
            request.headers['Accept'] == 'application/vnd.pgrst.object+json'
                ? row
                : [row],
          ),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);
    await client.auth.recoverSession(
      jsonEncode({
        'access_token': 'test-token',
        'refresh_token': 'test-refresh',
        'token_type': 'bearer',
        'user': {
          'id': userId,
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
    final cache = _TestProfileCache();
    final auth = SupabaseAuthRepository(client, profileCache: cache);
    addTearDown(auth.dispose);
    while (auth.isLoading) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(cache.profiles[userId]?.institutionalId, '2414248');
    offline = true;
    expect((await auth.refreshProfileDetails())?.fullName, 'Test Student');
    expect(cache.requestedUserId, userId);
    await client.auth.signOut(scope: SignOutScope.local);
    expect(await auth.refreshProfileDetails(), isNull);
  });

  for (final deleted in [false, true]) {
    test(
      deleted
          ? 'a deleted account with a cached Google identity is signed out'
          : 'a linked Google identity with no profile opens student setup',
      () async {
        const userId = '12345678-aaaa-4444-8888-123456789012';
        final authUser = {
          'id': userId,
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': {
            'provider': 'email',
            'providers': ['email', 'google'],
          },
        };
        final client = SupabaseClient(
          'https://example.invalid',
          'test-key',
          httpClient: MockClient((request) async {
            if (request.url.path == '/auth/v1/user') {
              return http.Response(
                jsonEncode(
                  deleted
                      ? {'code': 'user_not_found', 'msg': 'User not found'}
                      : authUser,
                ),
                deleted ? 403 : 200,
                request: request,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path == '/auth/v1/logout') {
              return http.Response('', 204, request: request);
            }
            expect(request.url.path, '/rest/v1/profiles');
            expect(request.url.queryParameters['id'], 'eq.$userId');
            return http.Response(
              '[]',
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(client.dispose);
        await client.auth.recoverSession(
          jsonEncode({
            'access_token': 'test-token',
            'refresh_token': 'test-refresh',
            'token_type': 'bearer',
            'user': authUser,
          }),
        );
        final auth = SupabaseAuthRepository(client);
        addTearDown(auth.dispose);
        while (auth.isLoading) {
          await Future<void>.delayed(Duration.zero);
        }
        expect(auth.isLoading, isFalse);
        expect(auth.currentUser, isNull);
        expect(auth.needsGoogleProfile, !deleted);
        expect(client.auth.currentSession == null, deleted);
        expect(auth.googleSignInErrorKey, isNull);
      },
    );
  }
}

class _TestProfileCache implements ProfileCache {
  final profiles = <String, CachedProfile>{};
  String? requestedUserId;

  @override
  Future<CachedProfile?> load(String userId) async {
    requestedUserId = userId;
    return profiles[userId];
  }

  @override
  Future<void> save(AppUser user, DateTime syncedAt) async {
    profiles[user.id] = CachedProfile(
      user.fullName,
      user.institutionalId,
      syncedAt,
    );
  }
}
