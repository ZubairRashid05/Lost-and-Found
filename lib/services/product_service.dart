import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProductService {
  static final _supabase = Supabase.instance.client;

  static const _columns =
      'id, name, description, category, subcategory, last_location, '
      'user_id, image1_url, image2_url, user_name, is_found, updated_at';

  static Future<List<Product>> getLostProducts() async {
    final rows = await _supabase
        .from('products')
        .select(_columns)
        .eq('is_found', false)
        .order('updated_at', ascending: false);

    return rows
        .map<Product>((row) => Product.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Future<List<Product>> getAllProducts() async {
    final rows = await _supabase
        .from('products')
        .select(_columns)
        .order('is_found', ascending: true)
        .order('updated_at', ascending: false);

    return rows
        .map<Product>((row) => Product.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Future<List<Product>> getCurrentUserProducts() async {
    final user = UserService.currentUser;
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

  static Future<void> createProduct(Map<String, dynamic> product) async {
    await _supabase.from('products').insert(product);
  }

  static Future<void> updateProduct(
    String productId,
    Map<String, dynamic> product,
  ) async {
    final user = UserService.currentUser;
    if (user == null) {
      throw StateError('You must be signed in to update a product.');
    }

    final updatedRows = await _supabase
        .from('products')
        .update({
          ...product,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', productId)
        .eq('user_id', user.id)
        .select('id');

    if (updatedRows.isEmpty) {
      throw StateError(
        'The product was not updated. Check the products update policy.',
      );
    }
  }

  static Future<void> deleteProduct(String productId) async {
    final user = UserService.currentUser;
    if (user == null) {
      throw StateError('You must be signed in to delete a product.');
    }

    final deletedRows = await _supabase
        .from('products')
        .delete()
        .eq('id', productId)
        .eq('user_id', user.id)
        .select('id');

    if (deletedRows.isEmpty) {
      throw StateError(
        'The product was not deleted. Check that it belongs to your account.',
      );
    }
  }

  static Future<void> updateProductAsAdmin(
    String productId,
    Map<String, dynamic> product,
  ) async {
    final updatedRows = await _supabase
        .from('products')
        .update({
          ...product,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', productId)
        .select('id');

    if (updatedRows.isEmpty) {
      throw StateError('The product could not be updated.');
    }
  }

  static Future<void> deleteProductAsAdmin(String productId) async {
    await _supabase.from('products').delete().eq('id', productId);
  }
}
