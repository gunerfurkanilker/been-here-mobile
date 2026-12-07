import 'dart:convert';
import 'dart:typed_data';

import 'package:been_here_mobile/data/services/been_here_api_client.dart';
import 'package:been_here_mobile/data/services/media_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('MediaApiService.requestRouteDocumentUploadUrl', () {
    test(
      'POST /media/presigned-url istegini ROUTE_DOCUMENT ve route_id ile gonderip yaniti ayristirir',
      () async {
        Uri? capturedUri;
        String? capturedMethod;
        Map<String, dynamic>? capturedBody;

        final apiHttpClient = MockClient((request) async {
          capturedUri = request.url;
          capturedMethod = request.method;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'upload_url':
                    'https://r2.cloudflarestorage.com/been-here-media/private/doc-1.pdf?X-Amz-Signature=abc',
                'public_url': null,
                'is_private': true,
                'object_key': 'users/u1/routes/r1/documents/doc-1.pdf',
                'mime_type': 'application/pdf',
                'expires_in_seconds': 900,
                'provider': 'CLOUDFLARE_R2',
              },
            }),
            201,
            headers: <String, String>{'content-type': 'application/json'},
          );
        });

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: apiHttpClient,
        );
        final service = MediaApiService(apiClient: apiClient);

        final response = await service.requestRouteDocumentUploadUrl(
          fileName: '  ucak_bileti.pdf  ',
          mimeType: ' application/pdf ',
          routeId: '  route-uuid-123  ',
        );

        expect(capturedMethod, 'POST');
        expect(capturedUri?.path, '/media/presigned-url');
        expect(capturedBody, <String, dynamic>{
          'file_name': 'ucak_bileti.pdf',
          'mime_type': 'application/pdf',
          'target_type': 'ROUTE_DOCUMENT',
          'route_id': 'route-uuid-123',
        });

        expect(
          response.uploadUrl,
          'https://r2.cloudflarestorage.com/been-here-media/private/doc-1.pdf?X-Amz-Signature=abc',
        );
        expect(response.publicUrl, isNull);
        expect(response.objectKey, 'users/u1/routes/r1/documents/doc-1.pdf');
        expect(response.mimeType, 'application/pdf');
        expect(response.expiresInSeconds, 900);
        expect(response.provider, 'CLOUDFLARE_R2');
        expect(response.isPrivate, isTrue);
      },
    );

    test(
      'routeId bos veya null ise istek govdesine route_id eklemez ve non-private yaniti destekler',
      () async {
        Map<String, dynamic>? capturedBody;

        final apiHttpClient = MockClient((request) async {
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{
                'upload_url':
                    'https://mock-r2-upload.beenhere.app/been-here-media/doc.webp?expires=900',
                'public_url': 'https://media.beenhere.app/doc.webp',
                'object_key': 'users/u1/documents/doc.webp',
                'mime_type': 'image/webp',
                'expires_in_seconds': 900,
                'provider': 'MOCK_R2_DEV',
              },
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        });

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: apiHttpClient,
        );
        final service = MediaApiService(apiClient: apiClient);

        final response = await service.requestRouteDocumentUploadUrl(
          fileName: 'vize.webp',
          mimeType: 'image/webp',
          routeId: '   ',
        );

        expect(capturedBody?.containsKey('route_id'), isFalse);
        expect(capturedBody?['target_type'], 'ROUTE_DOCUMENT');
        expect(response.publicUrl, 'https://media.beenhere.app/doc.webp');
        expect(response.isPrivate, isFalse);
        expect(response.provider, 'MOCK_R2_DEV');
      },
    );

    test(
      'beklenmeyen JSON formatinda BeenHereApiException firlatir',
      () async {
        final apiHttpClient = MockClient(
          (_) async => http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String>['unexpected'],
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          ),
        );

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: apiHttpClient,
        );
        final service = MediaApiService(apiClient: apiClient);

        await expectLater(
          service.requestRouteDocumentUploadUrl(
            fileName: 'bilet.pdf',
            mimeType: 'application/pdf',
          ),
          throwsA(
            isA<BeenHereApiException>().having(
              (e) => e.path,
              'path',
              '/media/presigned-url',
            ),
          ),
        );
      },
    );
  });

  group('MediaApiService.uploadBytesToPresignedUrl', () {
    test(
      'mock-r2-upload.beenhere.app adresinde gercek ag PUT istegi atmadan basariyla doner',
      () async {
        var uploadCallCount = 0;
        final uploadClient = MockClient((_) async {
          uploadCallCount += 1;
          return http.Response('', 500);
        });

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((_) async => http.Response('{}', 200)),
        );
        final service = MediaApiService(
          apiClient: apiClient,
          uploadHttpClient: uploadClient,
        );

        await service.uploadBytesToPresignedUrl(
          uploadUrl:
              'https://mock-r2-upload.beenhere.app/been-here-media/users/u1/doc.pdf?expires=900',
          bytes: Uint8List.fromList(<int>[37, 80, 68, 70]),
          mimeType: 'application/pdf',
        );

        expect(uploadCallCount, 0);
      },
    );

    test(
      'gercek presigned URL adresine dogru Content-Type ve ham byte govdesiyle PUT gonderir',
      () async {
        http.Request? capturedRequest;
        final payloadBytes = Uint8List.fromList(<int>[137, 80, 78, 71, 13, 10]);

        final uploadClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response('', 200);
        });

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((_) async => http.Response('{}', 200)),
        );
        final service = MediaApiService(
          apiClient: apiClient,
          uploadHttpClient: uploadClient,
        );

        const targetUrl =
            'https://account.r2.cloudflarestorage.com/been-here-media/doc.png?X-Amz-Expires=900';

        await service.uploadBytesToPresignedUrl(
          uploadUrl: targetUrl,
          bytes: payloadBytes,
          mimeType: 'image/png',
        );

        expect(capturedRequest, isNotNull);
        expect(capturedRequest!.method, 'PUT');
        expect(capturedRequest!.url.toString(), targetUrl);
        expect(capturedRequest!.headers['Content-Type'], 'image/png');
        expect(capturedRequest!.bodyBytes, payloadBytes);
      },
    );

    test(
      'presigned PUT 2xx disi durum kodu donerse BeenHereApiException firlatir',
      () async {
        final uploadClient = MockClient(
          (_) async => http.Response(
            '<Error><Code>AccessDenied</Code><Message>Signature expired</Message></Error>',
            403,
          ),
        );

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((_) async => http.Response('{}', 200)),
        );
        final service = MediaApiService(
          apiClient: apiClient,
          uploadHttpClient: uploadClient,
        );

        await expectLater(
          service.uploadBytesToPresignedUrl(
            uploadUrl:
                'https://account.r2.cloudflarestorage.com/been-here-media/doc.pdf',
            bytes: Uint8List.fromList(<int>[1, 2, 3]),
            mimeType: 'application/pdf',
          ),
          throwsA(
            isA<BeenHereApiException>()
                .having((e) => e.statusCode, 'statusCode', 403)
                .having((e) => e.path, 'path', '/been-here-media/doc.pdf'),
          ),
        );
      },
    );

    test(
      'ag baglanti hatasini veya gecersiz URL degerini BeenHereApiException olarak sarar',
      () async {
        final failingUploadClient = MockClient(
          (_) => throw http.ClientException('Connection reset'),
        );

        final apiClient = BeenHereApiClient(
          baseUrl: 'http://localhost:3000',
          client: MockClient((_) async => http.Response('{}', 200)),
        );
        final service = MediaApiService(
          apiClient: apiClient,
          uploadHttpClient: failingUploadClient,
        );

        await expectLater(
          service.uploadBytesToPresignedUrl(
            uploadUrl:
                'https://account.r2.cloudflarestorage.com/been-here-media/doc.jpg',
            bytes: Uint8List.fromList(<int>[9, 8, 7]),
            mimeType: 'image/jpeg',
          ),
          throwsA(
            isA<BeenHereApiException>().having(
              (e) => e.cause,
              'cause',
              isA<http.ClientException>(),
            ),
          ),
        );

        await expectLater(
          service.uploadBytesToPresignedUrl(
            uploadUrl: '   ',
            bytes: Uint8List.fromList(<int>[1]),
            mimeType: 'application/pdf',
          ),
          throwsA(isA<BeenHereApiException>()),
        );
      },
    );
  });

  group('MediaApiService.resolveDocumentMimeType', () {
    test('desteklenen evrak uzantilarini dogru MIME tiplerine esler', () {
      expect(
        MediaApiService.resolveDocumentMimeType('ucak_bileti.pdf'),
        'application/pdf',
      );
      expect(
        MediaApiService.resolveDocumentMimeType('PASAPORT.PDF'),
        'application/pdf',
      );
      expect(
        MediaApiService.resolveDocumentMimeType('otel.jpg'),
        'image/jpeg',
      );
      expect(
        MediaApiService.resolveDocumentMimeType('vize_onay.JPEG'),
        'image/jpeg',
      );
      expect(
        MediaApiService.resolveDocumentMimeType('folder/sub/sigorta.png'),
        'image/png',
      );
      expect(
        MediaApiService.resolveDocumentMimeType(r'C:\docs\boarding.WebP'),
        'image/webp',
      );
      expect(
        MediaApiService.resolveDocumentMimeType('trip.2026.final.pdf'),
        'application/pdf',
      );
    });

    test('desteklenmeyen veya gecersiz dosya adlarinda null dondurur', () {
      expect(MediaApiService.resolveDocumentMimeType('notlar.txt'), isNull);
      expect(MediaApiService.resolveDocumentMimeType('arsiv.zip'), isNull);
      expect(MediaApiService.resolveDocumentMimeType('video.mp4'), isNull);
      expect(MediaApiService.resolveDocumentMimeType('uzantisiz'), isNull);
      expect(MediaApiService.resolveDocumentMimeType('my.folder/dosya'), isNull);
      expect(MediaApiService.resolveDocumentMimeType('dosya.'), isNull);
      expect(MediaApiService.resolveDocumentMimeType(''), isNull);
      expect(MediaApiService.resolveDocumentMimeType('   '), isNull);
    });
  });
}
