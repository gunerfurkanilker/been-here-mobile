import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/models/json_parsing_utils.dart';
import 'been_here_api_client.dart';

/// Backend `POST /media/presigned-url` yanıt modeli (`PresignedUploadResult`).
class PresignedUploadResponse {
  const PresignedUploadResponse({
    required this.uploadUrl,
    required this.publicUrl,
    required this.objectKey,
    required this.mimeType,
    required this.expiresInSeconds,
    required this.provider,
    this.isPrivate = false,
  });

  final String uploadUrl;
  final String? publicUrl;
  final String objectKey;
  final String mimeType;
  final int expiresInSeconds;
  final String provider;
  final bool isPrivate;

  factory PresignedUploadResponse.fromJson(Map<String, dynamic> json) {
    final rawPublicUrl = json['public_url']?.toString().trim();
    return PresignedUploadResponse(
      uploadUrl: (json['upload_url'] ?? '').toString().trim(),
      publicUrl:
          (rawPublicUrl != null && rawPublicUrl.isNotEmpty) ? rawPublicUrl : null,
      objectKey: (json['object_key'] ?? '').toString().trim(),
      mimeType: (json['mime_type'] ?? '').toString().trim(),
      expiresInSeconds: parseJsonInt(json['expires_in_seconds']),
      provider: (json['provider'] ?? '').toString().trim(),
      isPrivate: parseJsonBool(json['is_private']),
    );
  }
}

/// Backend `MediaController` (`/media/*`) ile presigned URL alma ve
/// Cloudflare R2 / S3 uyumlu doğrudan dosya yükleme servisi.
class MediaApiService {
  const MediaApiService({
    required this.apiClient,
    this.uploadHttpClient,
  });

  static const String _mockR2HostMarker = 'mock-r2-upload.beenhere.app';
  static const String _routeDocumentTargetType = 'ROUTE_DOCUMENT';

  final BeenHereApiClient apiClient;
  final http.Client? uploadHttpClient;

  /// `POST /media/presigned-url` (`target_type: ROUTE_DOCUMENT`)
  ///
  /// Seyahat evrakları (bilet, vize, rezervasyon PDF/görsel) için özel
  /// (private) presigned PUT yükleme URL'i talep eder.
  Future<PresignedUploadResponse> requestRouteDocumentUploadUrl({
    required String fileName,
    required String mimeType,
    String? routeId,
  }) async {
    final trimmedRouteId = routeId?.trim();
    final payload = await apiClient.post(
      '/media/presigned-url',
      body: <String, dynamic>{
        'file_name': fileName.trim(),
        'mime_type': mimeType.trim(),
        'target_type': _routeDocumentTargetType,
        if (trimmedRouteId != null && trimmedRouteId.isNotEmpty)
          'route_id': trimmedRouteId,
      },
    );

    final map = _requireMap(payload, '/media/presigned-url');
    return PresignedUploadResponse.fromJson(map);
  }

  /// Verilen ham dosya byte'larını presigned PUT adresine doğrudan yükler.
  ///
  /// Yerel geliştirme mock ortamı (`mock-r2-upload.beenhere.app`) algılanırsa
  /// gerçek ağ isteği atılmadan başarıyla tamamlanır.
  Future<void> uploadBytesToPresignedUrl({
    required String uploadUrl,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final trimmedUrl = uploadUrl.trim();
    if (trimmedUrl.toLowerCase().contains(_mockR2HostMarker)) {
      return;
    }

    final uri = Uri.tryParse(trimmedUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw BeenHereApiException(
        message: 'Geçersiz dosya yükleme adresi.',
        path: trimmedUrl,
      );
    }

    final client = uploadHttpClient ?? http.Client();
    final ownsClient = uploadHttpClient == null;
    try {
      final response = await client
          .put(
            uri,
            headers: <String, String>{'Content-Type': mimeType.trim()},
            body: bytes,
          )
          .timeout(apiClient.timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw BeenHereApiException.fromResponse(
          response,
          requestPath: uri.path,
        );
      }
    } on TimeoutException catch (error) {
      throw BeenHereApiException(
        message:
            'Dosya yükleme isteği zaman aşımına uğradı (${apiClient.timeout.inSeconds} sn).',
        path: uri.path,
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw BeenHereApiException(
        message: 'Dosya yükleme sunucusuna bağlanılamadı: ${error.message}',
        path: uri.path,
        cause: error,
      );
    } on Exception catch (error) {
      if (error is BeenHereApiException) {
        rethrow;
      }
      throw BeenHereApiException(
        message: 'Dosya yüklenirken beklenmeyen bir hata oluştu.',
        path: uri.path,
        cause: error,
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  /// Seyahat evrakları için desteklenen dosya uzantılarından MIME tipini çözer.
  ///
  /// Desteklenen formatlar: `.pdf`, `.jpg`, `.jpeg`, `.png`, `.webp`.
  /// Desteklenmeyen veya uzantısız dosya adlarında `null` döndürür.
  static String? resolveDocumentMimeType(String fileName) {
    final trimmed = fileName.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final lastSlash = trimmed.lastIndexOf('/');
    final lastBackslash = trimmed.lastIndexOf('\\');
    final separatorIndex = lastSlash > lastBackslash ? lastSlash : lastBackslash;
    final baseName =
        separatorIndex >= 0 ? trimmed.substring(separatorIndex + 1) : trimmed;
    final dotIndex = baseName.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == baseName.length - 1) {
      return null;
    }

    switch (baseName.substring(dotIndex).toLowerCase()) {
      case '.pdf':
        return 'application/pdf';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      default:
        return null;
    }
  }

  Map<String, dynamic> _requireMap(dynamic payload, String path) {
    if (payload is Map<String, dynamic>) {
      return payload;
    }
    if (payload is Map) {
      return Map<String, dynamic>.from(payload);
    }
    throw BeenHereApiException(
      statusCode: 500,
      message: 'Sunucudan beklenmeyen veri formatı alındı.',
      path: path,
    );
  }
}
