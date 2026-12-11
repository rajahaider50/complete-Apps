import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException({
    required this.code,
    required this.message,
    this.status = 400,
  });

  final String code;
  final String message;
  final int status;

  @override
  String toString() => 'ApiException($code, $status): $message';
}

class OtpSendResult {
  const OtpSendResult({
    required this.demo,
    this.hint,
    required this.expiresInSec,
  });

  final bool demo;
  final String? hint;
  final int expiresInSec;

  bool get demoMode => demo;
}

typedef OtpSendResponse = OtpSendResult;

class OtpVerifyResult {
  const OtpVerifyResult({
    required this.customToken,
    required this.uid,
    required this.role,
    required this.isNewUser,
    required this.status,
  });

  final String customToken;
  final String uid;
  final String role;
  final bool isNewUser;
  final String status;
}

typedef OtpVerifyResponse = OtpVerifyResult;

class SignedUploadParams {
  const SignedUploadParams({
    required this.timestamp,
    required this.signature,
    required this.apiKey,
    required this.cloudName,
    required this.folder,
    required this.publicId,
    required this.type,
  });

  final int timestamp;
  final String signature;
  final String apiKey;
  final String cloudName;
  final String folder;
  final String publicId;
  final String type;
}

class CloudinaryUploadResult {
  const CloudinaryUploadResult({
    required this.secureUrl,
    required this.publicId,
  });

  final String secureUrl;
  final String publicId;
}

/// Client for HOMIGO CARE's Vercel Serverless API (§4.5).
class HomigoApiClient {
  HomigoApiClient({
    required String baseUrl,
    http.Client? client,
  })  : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<OtpSendResult> sendOtp({
    required String phone,
    required String role,
  }) async {
    final Map<String, dynamic> json = await _postJson(
      '/otp/send',
      <String, dynamic>{'phone': phone, 'role': role},
    );
    return OtpSendResult(
      demo: json['demo'] == true,
      hint: json['hint'] as String?,
      expiresInSec: (json['expiresInSec'] as num?)?.toInt() ?? 300,
    );
  }

  Future<OtpVerifyResult> verifyOtp({
    required String phone,
    required String code,
    required String role,
  }) async {
    final Map<String, dynamic> json = await _postJson(
      '/otp/verify',
      <String, dynamic>{'phone': phone, 'code': code, 'role': role},
    );
    return OtpVerifyResult(
      customToken: (json['customToken'] as String?) ?? '',
      uid: (json['uid'] as String?) ?? '',
      role: (json['role'] as String?) ?? role,
      isNewUser: json['isNewUser'] == true,
      status: (json['status'] as String?) ?? 'DRAFT',
    );
  }

  Future<SignedUploadParams> signUpload({
    required String idToken,
    String? purpose, // 'photo' | 'avatar' | 'doc'
    String? kind, // legacy alias for purpose
    String? docType, // 'CNIC' | 'LICENSE' | 'DEGREE'
  }) async {
    final String uploadPurpose = purpose ?? kind ?? 'photo';
    final Map<String, dynamic> json = await _postJson(
      '/upload/sign',
      <String, dynamic>{
        'purpose': uploadPurpose,
        if (docType != null) 'docType': docType,
      },
      idToken: idToken,
    );
    return SignedUploadParams(
      timestamp: (json['timestamp'] as num).toInt(),
      signature: json['signature'] as String,
      apiKey: json['apiKey'] as String,
      cloudName: json['cloudName'] as String,
      folder: json['folder'] as String,
      publicId: json['publicId'] as String,
      type: (json['type'] as String?) ?? 'upload',
    );
  }

  /// Uploads a compressed file straight to Cloudinary using signed params.
  Future<CloudinaryUploadResult> uploadToCloudinary({
    required File file,
    required SignedUploadParams params,
  }) async {
    final Uri uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${params.cloudName}/auto/upload',
    );
    final http.MultipartRequest req = http.MultipartRequest('POST', uri)
      ..fields['api_key'] = params.apiKey
      ..fields['timestamp'] = params.timestamp.toString()
      ..fields['signature'] = params.signature
      ..fields['folder'] = params.folder
      ..fields['public_id'] = params.publicId
      ..fields['overwrite'] = 'true'
      ..fields['type'] = params.type
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final http.StreamedResponse streamed =
        await req.send().timeout(const Duration(seconds: 30));
    final String bodyText = await streamed.stream.bytesToString();
    final Map<String, dynamic> parsed =
        jsonDecode(bodyText) as Map<String, dynamic>;

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final String msg = ((parsed['error'] as Map<String, dynamic>?)?['message']
              as String?) ??
          'Cloudinary upload failed';
      throw ApiException(
        code: 'UPLOAD_FAILED',
        message: msg,
        status: streamed.statusCode,
      );
    }

    return CloudinaryUploadResult(
      secureUrl: (parsed['secure_url'] as String?) ?? '',
      publicId: (parsed['public_id'] as String?) ??
          '${params.folder}/${params.publicId}',
    );
  }

  /// Legacy alias retained for older app call sites.
  Future<CloudinaryUploadResult> uploadFileToCloudinary({
    required File file,
    required String cloudName,
    required SignedUploadParams signed,
  }) => uploadToCloudinary(file: file, params: signed);

  /// Triggers server-side EmailJS + WhatsApp notification (`POST /api/notify`).
  Future<void> notifyEvent({
    required String idToken,
    String? event,
    String? refId,
    String? type, // legacy alias for event
    String? appointmentId, // legacy alias for refId
    String? toUid, // accepted for legacy callers; server resolves recipients
  }) async {
    final String resolvedEvent = event ?? type ?? 'UNKNOWN';
    final String resolvedRefId = refId ?? appointmentId ?? '';
    await _postJson(
      '/notify',
      <String, dynamic>{'event': resolvedEvent, 'refId': resolvedRefId},
      idToken: idToken,
    );
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> payload, {
    String? idToken,
  }) async {
    final http.Response res = await _client
        .post(
          _uri(path),
          headers: <String, String>{
            'Content-Type': 'application/json',
            if (idToken != null && idToken.isNotEmpty)
              'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 15));

    final Map<String, dynamic> parsed = res.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(res.body) as Map<String, dynamic>;

    if (res.statusCode < 200 || res.statusCode >= 300 || parsed['ok'] == false) {
      final Map<String, dynamic>? err =
          parsed['error'] as Map<String, dynamic>?;
      throw ApiException(
        code: (err?['code'] as String?) ?? 'API_ERROR',
        message: (err?['message'] as String?) ??
            'Request failed (${res.statusCode})',
        status: res.statusCode,
      );
    }
    return parsed;
  }
}
