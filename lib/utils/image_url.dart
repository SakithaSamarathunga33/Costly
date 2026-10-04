import 'package:flutter/painting.dart';

/// Inserts a Cloudinary transformation right after `/upload/`. Only
/// res.cloudinary.com URLs change; anything else (or an already-transformed
/// call with no `/upload/`) comes back untouched. The stored URL is never
/// rewritten, only the one handed to the image widget.
String cloudinaryTransformed(String url, String transform) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host != 'res.cloudinary.com') return url;
  const marker = '/upload/';
  final i = url.indexOf(marker);
  if (i < 0) return url;
  return url.replaceRange(i + marker.length, i + marker.length, '$transform/');
}

/// Avatar source: 160px square crop, decoded at 160px.
ImageProvider avatarImage(String url) => ResizeImage(
    NetworkImage(
        cloudinaryTransformed(url, 'w_160,h_160,c_fill,f_auto,q_auto')),
    width: 160);

/// Receipt viewer source: 1200px wide.
ImageProvider receiptImage(String url) => ResizeImage(
    NetworkImage(cloudinaryTransformed(url, 'w_1200,f_auto,q_auto')),
    width: 1200);
