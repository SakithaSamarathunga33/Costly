import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

/// Service for uploading images to Cloudinary with an **unsigned upload preset**.
///
/// No API secret ships in the app: anything compiled into an APK can be extracted.
/// Create the preset in Cloudinary (Settings → Upload → Upload presets → Signing mode:
/// Unsigned) and restrict it there: allowed formats (jpg/png/webp), max file size,
/// a fixed folder. Then pass, at build/run time:
/// `--dart-define=CLOUDINARY_CLOUD_NAME=... --dart-define=CLOUDINARY_UPLOAD_PRESET=...`
/// GitHub Actions: set repository secrets with the same names.
class CloudinaryService {
  static const String _cloudName =
      String.fromEnvironment('CLOUDINARY_CLOUD_NAME');
  static const String _uploadPreset =
      String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET');

  /// True when both compile-time defines are non-empty.
  static bool get isConfigured =>
      _cloudName.isNotEmpty && _uploadPreset.isNotEmpty;

  static const Duration _timeout = Duration(seconds: 30);

  static final CloudinaryService _instance = CloudinaryService._internal();
  factory CloudinaryService() => _instance;
  CloudinaryService._internal();

  void _ensureConfigured() {
    if (!isConfigured) {
      throw Exception(
        'Cloudinary is not configured. Build or run with '
        '--dart-define=CLOUDINARY_CLOUD_NAME=... '
        '--dart-define=CLOUDINARY_UPLOAD_PRESET=...',
      );
    }
  }

  /// Pick an image from gallery or camera
  Future<XFile?> pickImage({ImageSource source = ImageSource.gallery}) async {
    final picker = ImagePicker();
    return await picker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 75,
    );
  }

  /// Upload an image file to Cloudinary and return the secure URL
  Future<String?> uploadImage(XFile imageFile, {String? folder}) async {
    _ensureConfigured();
    try {
      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
      );

      final request = http.MultipartRequest('POST', uri);
      request.fields['upload_preset'] = _uploadPreset;
      if (folder != null) {
        request.fields['folder'] = folder;
      }

      // Determine content type from file extension
      final mimeType = _getMimeType(imageFile.name);

      // Read file bytes and attach
      final bytes = await imageFile.readAsBytes();
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: imageFile.name,
          contentType: MediaType(mimeType.$1, mimeType.$2),
        ),
      );

      // Send request
      // A stalled connection must not leave the upload dialog up forever.
      final streamedResponse = await request.send().timeout(_timeout);
      final response =
          await http.Response.fromStream(streamedResponse).timeout(_timeout);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        return responseData['secure_url'] as String;
      } else {
        final errorData = json.decode(response.body);
        final errorMsg = errorData['error']?['message'] ??
            'Upload failed (${response.statusCode})';
        debugPrint('Cloudinary upload error: $errorMsg');
        throw Exception(errorMsg);
      }
    } catch (e) {
      debugPrint('Cloudinary upload exception: $e');
      rethrow;
    }
  }

  /// Get MIME type tuple from filename
  (String, String) _getMimeType(String filename) {
    final ext = filename.split('.').last.toLowerCase();
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return ('image', 'jpeg');
      case 'png':
        return ('image', 'png');
      case 'gif':
        return ('image', 'gif');
      case 'webp':
        return ('image', 'webp');
      default:
        return ('image', 'jpeg');
    }
  }
}
