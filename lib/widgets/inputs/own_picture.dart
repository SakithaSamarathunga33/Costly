import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../services/local_photos.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/top_toast.dart';
import '../feedback/tappable.dart';

/// Lets the user choose a picture of their own (a category icon, a bank's
/// logo) and keeps a small copy in the app's private folder. The stored name,
/// or null when they chose nothing or it could not be kept. A copy that no
/// record ends up using goes in the next start-up sweep.
Future<String?> pickOwnPicture(BuildContext context) async {
  try {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512);
    if (file == null) return null;
    return await LocalPhotos.save(file, folder: kPicturesFolder);
  } catch (e) {
    debugPrint('Own picture: $e');
    if (context.mounted) {
      showTopToast(context, "Couldn't use that picture", isError: true);
    }
    return null;
  }
}

/// The "use your own picture" tile that starts an icon grid.
class OwnPictureTile extends StatelessWidget {
  const OwnPictureTile({super.key, required this.onPicked, this.size});

  final ValueChanged<String> onPicked;

  /// Null fills the grid cell.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tappable(
      label: 'Use your own picture',
      radius: AppRadius.sm,
      onTap: () async {
        final name = await pickOwnPicture(context);
        if (name != null && context.mounted) onPicked(name);
      },
      child: Container(
        width: size ?? double.infinity,
        height: size ?? double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: colors.borderStrong, width: 1.5),
        ),
        child: Icon(Symbols.add_photo_alternate_rounded,
            size: 22, color: colors.lavender),
      ),
    );
  }
}
