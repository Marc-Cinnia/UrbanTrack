class GalleryImage {
  final String image;
  final int itemId;
  final String itemName;

  GalleryImage({
    required this.image,
    required this.itemId,
    required this.itemName,
  });

  factory GalleryImage.fromJson(Map<String, dynamic> json) {
    return GalleryImage(
      image: json['image'],
      itemId: json['item']['id'],
      itemName: json['item']['name'],
    );
  }
}