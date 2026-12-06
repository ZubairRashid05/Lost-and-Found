import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Class that handles Supabase requests for lost and found posts
class ProductService {
  static final _supabase = Supabase.instance.client;

  // String variable for the post fields to fetch
  static const _columns =
      'id, name, description, category, subcategory, last_location, '
      'user_id, image1_url, image2_url, user_name, is_found, updated_at';

  // Function to load posts for items that are still missing
  static Future<List<Product>> getLostProducts() async {
    // List variable for lost post rows
    final rows = await _supabase
        .from('products')
        .select(_columns)
        .eq('is_found', false)
        .order('updated_at', ascending: false);

    return rows
        .map<Product>((row) => Product.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Future<bool?> getFoundStatus(String productId) async {
    final row = await _supabase
        .from('products')
        .select('is_found')
        .eq('id', productId)
        .maybeSingle()
        .timeout(const Duration(seconds: 10));
    return row == null ? null : (row['is_found'] as bool? ?? false);
  }

  // Function to load all posts for the admin
  static Future<List<Product>> getAllProducts() async {
    // List variable for all post rows for the admin
    final rows = await _supabase
        .from('products')
        .select(_columns)
        .order('is_found', ascending: true)
        .order('updated_at', ascending: false);

    return rows
        .map<Product>((row) => Product.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  // Function to load the signed-in user's posts
  static Future<List<Product>> getCurrentUserProducts() async {
    final user = UserService.currentUser;
    // Return an empty list if nobody is signed in
    if (user == null) return [];

    final rows = await _supabase
        .from('products')
        .select(_columns)
        .eq('user_id', user.id)
        .order('is_found', ascending: true)
        .order('updated_at', ascending: false);

    return rows
        .map<Product>((row) => Product.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  // Function to add a new post to Supabase
  static Future<void> createProduct(Map<String, dynamic> product) async {
    await _supabase.from('products').insert(product);
  }

  // Function to update a post owned by the signed-in user
  static Future<void> updateProduct(
    String productId,
    Map<String, dynamic> product,
  ) async {
    final user = UserService.currentUser;
    // Stop the edit if the user is signed out
    if (user == null) {
      throw StateError('You must be signed in to update a product.');
    }

    // List variable for rows changed by the edit
    final updatedRows = await _supabase
        .from('products')
        .update({
          ...product,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', productId)
        .eq('user_id', user.id)
        .select('id');

    // Check that Supabase returned a row after the update
    if (updatedRows.isEmpty) {
      throw StateError(
        'The product was not updated. Check the products update policy.',
      );
    }
  }

  // Function to delete a post owned by the signed-in user
  static Future<void> deleteProduct(String productId) async {
    final user = UserService.currentUser;
    // Stop the delete if the user is signed out
    if (user == null) {
      throw StateError('You must be signed in to delete a product.');
    }

    // List variable for rows removed by the delete
    final deletedRows = await _supabase
        .from('products')
        .delete()
        .eq('id', productId)
        .eq('user_id', user.id)
        .select('id');

    // Report an error when Supabase returns no deleted row
    if (deletedRows.isEmpty) {
      throw StateError(
        'The product was not deleted. Check that it belongs to your account.',
      );
    }
  }

  // Function to update a post through the admin tools
  static Future<void> updateProductAsAdmin(
    String productId,
    Map<String, dynamic> product,
  ) async {
    // List variable for rows changed by the admin
    final updatedRows = await _supabase
        .from('products')
        .update({
          ...product,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', productId)
        .select('id');

    // Show an error if no post was updated
    if (updatedRows.isEmpty) {
      throw StateError('The product could not be updated.');
    }
  }

  // Function to delete a post through the admin tools
  static Future<void> deleteProductAsAdmin(String productId) async {
    await _supabase.from('products').delete().eq('id', productId);
  }
}
