import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/utils/image_url.dart';

void main() {
  test('Cloudinary URLs get the transform after /upload/', () {
    expect(
      cloudinaryTransformed(
          'https://res.cloudinary.com/demo/image/upload/v1/a/b.jpg', 'w_160'),
      'https://res.cloudinary.com/demo/image/upload/w_160/v1/a/b.jpg',
    );
  });

  test('other hosts and malformed URLs are untouched', () {
    for (final u in [
      'https://lh3.googleusercontent.com/a/upload/x.jpg',
      'https://res.cloudinary.com/demo/image/fetch/x.jpg',
      'not a url',
    ]) {
      expect(cloudinaryTransformed(u, 'w_160'), u);
    }
  });
}
