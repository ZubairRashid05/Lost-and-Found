// Class that holds an item post
class Product {
  final String? id;
  // String variable for the item name
  final String name;
  // String variable for the description
  final String description;
  // String variables for the category
  final String category;
  // String variables for the subcategory
  final String subcategory;
  // String variables for the username
  final String username;
  // String variable for where the item was last seen
  final String location;
  // String variable for the main photo link
  final String imageUrl;
  // List variable for the available photo links
  final List<String> imageUrls;
  // String variable for the post owner's Id
  final String? userId;
  // Boolean variable for whether the item was found
  final bool isFound;
  // DateTime variable for when the post was last updated
  final DateTime? updatedAt;

  // Product constructor
  Product({
    this.id,
    required this.name,
    required this.description,
    this.category = "n/a",
    this.subcategory = "n/a",
    this.username = "n/a",
    this.location = "n/a",
    this.imageUrl = "",
    List<String>? imageUrls,
    this.userId,
    this.isFound = false,
    this.updatedAt,
  }) : imageUrls = (imageUrls != null && imageUrls.isNotEmpty)
           ? imageUrls
           : [imageUrl];

  // Function to build an item post from a Supabase row
  factory Product.fromMap(Map<String, dynamic> row) {
    // List variable for the available photo links
    final imageUrls = [
      // Skip missing or blank photo links
      if ((row['image1_url'] as String?)?.trim().isNotEmpty == true)
        row['image1_url'] as String,
      if ((row['image2_url'] as String?)?.trim().isNotEmpty == true)
        row['image2_url'] as String,
    ];

    // Use the first available photo as the main image
    return Product(
      id: row['id'] as String?,
      name: row['name'] as String? ?? 'Unnamed item',
      description: row['description'] as String? ?? '',
      category: row['category'] as String? ?? 'n/a',
      subcategory: row['subcategory'] as String? ?? 'n/a',
      username: row['user_name'] as String? ?? 'n/a',
      location: row['last_location'] as String? ?? 'n/a',
      imageUrl: imageUrls.isEmpty ? '' : imageUrls.first,
      imageUrls: imageUrls,
      userId: row['user_id'] as String?,
      isFound: row['is_found'] as bool? ?? false,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
    );
  }

  // Function to copy a post with a new status or time
  Product copyWith({bool? isFound, DateTime? updatedAt}) {
    return Product(
      id: id,
      name: name,
      description: description,
      category: category,
      subcategory: subcategory,
      username: username,
      location: location,
      imageUrl: imageUrl,
      imageUrls: imageUrls,
      userId: userId,
      isFound: isFound ?? this.isFound,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
