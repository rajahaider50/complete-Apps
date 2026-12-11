/// Single delivery URL helper for Cloudinary assets (§4.2).
abstract final class CloudinaryUrl {
  static String avatar256(String source, {String? cloudName}) {
    if (source.startsWith('http://') || source.startsWith('https://')) {
      return source;
    }
    return deliveryUrl(
      cloudName: cloudName ?? '',
      publicId: source,
      width: 256,
      height: 256,
    );
  }

  static String deliveryUrl({
    required String cloudName,
    required String publicId,
    int width = 400,
    int height = 400,
    bool faceCrop = true,
  }) {
    if (cloudName.isEmpty || publicId.isEmpty) return '';
    final String gravity = faceCrop ? ',c_fill,g_face' : ',c_limit';
    return 'https://res.cloudinary.com/$cloudName/image/upload/'
        'f_auto,q_auto$gravity,w_$width,h_$height/$publicId';
  }
}
