import 'package:flutter/painting.dart';

import '../services/local_photos.dart';

/// Avatar source: a saved photo decoded at 160px.
ImageProvider avatarImage(String name) =>
    ResizeImage(FileImage(LocalPhotos.fileOf(name)), width: 160);

/// Receipt viewer source: a saved photo decoded at 1200px wide.
ImageProvider receiptImage(String name) =>
    ResizeImage(FileImage(LocalPhotos.fileOf(name)), width: 1200);
