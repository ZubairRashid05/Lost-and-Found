import 'package:flutter/material.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/model/user.dart';
import 'package:lost_and_found/services/product_service.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/widgets/product_card.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/product_page.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _supabase = Supabase.instance.client;
  List<Product> _products = [];
  List<UserProfile> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<void> _loadAdminData() async {
    setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        ProductService.getAllProducts(),
        UserService.getAllUsers(),
      ]);

      if (!mounted) return;
      setState(() {
        _products = results[0] as List<Product>;
        _users = (results[1] as List<UserProfile>)
            .where(
              (user) =>
                  !(user.email.trim().toLowerCase() == 'admin@gmail.com' &&
                      user.username.trim().toLowerCase() == 'admin'),
            )
            .toList();
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not load admin data: $error');
    }
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete post?'),
        content: Text('Delete "${product.name}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || product.id == null) return;

    try {
      await ProductService.deleteProductAsAdmin(product.id!);
      if (!mounted) return;
      setState(() => _products.removeWhere((item) => item.id == product.id));
      _showMessage('Post deleted.');
    } catch (error) {
      _showMessage('Could not delete post: $error');
    }
  }

  Future<void> _setProductFoundStatus(Product product, bool isFound) async {
    if (product.id == null || product.isFound == isFound) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isFound ? 'Mark item as found?' : 'Mark item as lost?'),
        content: Text(
          isFound
              ? 'Are you sure you want to mark "${product.name}" as found? The owner will receive an automatic message.'
              : 'Are you sure you want to mark "${product.name}" as lost?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Yes'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ProductService.updateProductAsAdmin(product.id!, {
        'is_found': isFound,
      });
      if (isFound) await _sendFoundMessage(product);

      if (!mounted) return;
      setState(() {
        final index = _products.indexWhere((item) => item.id == product.id);
        if (index != -1) {
          _products[index] = Product(
            id: product.id,
            name: product.name,
            description: product.description,
            category: product.category,
            subcategory: product.subcategory,
            username: product.username,
            location: product.location,
            imageUrl: product.imageUrl,
            imageUrls: product.imageUrls,
            userId: product.userId,
            isFound: isFound,
          );
        }
      });
      _showMessage(
        isFound
            ? 'Item marked as found and the owner was notified.'
            : 'Item changed back to lost.',
      );
    } catch (error) {
      _showMessage(
        'Could not mark item as ${isFound ? 'found' : 'lost'}: $error',
      );
    }
  }

  Future<void> _sendFoundMessage(Product product) async {
    final admin = UserService.currentUser;
    final ownerId = product.userId;
    final productId = product.id;
    if (admin == null || ownerId == null || productId == null) return;

    final participantIds = [admin.id, ownerId]..sort();
    final existing = await _supabase
        .from('conversations')
        .select('id')
        .eq('product_id', productId)
        .eq('user_one', participantIds[0])
        .eq('user_two', participantIds[1])
        .maybeSingle();

    final conversationId =
        existing?['id'] as String? ??
        ((await _supabase
                .from('conversations')
                .insert({
                  'product_id': productId,
                  'user_one': participantIds[0],
                  'user_two': participantIds[1],
                })
                .select('id')
                .single())['id']
            as String);

    await _supabase.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': admin.id,
      'body':
          'Good news! Your item, "${product.name}", has been found. Please message what preferred time you would like to pick it up.',
    });

    await _supabase
        .from('conversations')
        .update({'updated_at': DateTime.now().toIso8601String()})
        .eq('id', conversationId);
  }

  Future<void> _setSuspended(UserProfile user, bool suspended) async {
    if (user.id == UserService.currentUser?.id) return;

    try {
      await UserService.setUserSuspended(user.id, suspended);
      if (!mounted) return;
      setState(() {
        final index = _users.indexWhere((item) => item.id == user.id);
        if (index != -1) {
          _users[index] = UserProfile(
            id: user.id,
            username: user.username,
            email: user.email,
            isSuspended: suspended,
          );
        }
      });
      _showMessage(suspended ? 'User suspended.' : 'User unsuspended.');
    } catch (error) {
      _showMessage('Could not update user: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!UserService.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const Center(child: Text('Admin access required.')),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Panel'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Posts', icon: Icon(Icons.inventory_2_outlined)),
              Tab(text: 'Users', icon: Icon(Icons.people_outline)),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [_buildPosts(), _buildUsers()]),
      ),
    );
  }

  Widget _buildPosts() {
    if (_products.isEmpty) {
      return const Center(child: Text('No posts found.'));
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadAdminData,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _products.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final product = _products[index];
            return Column(
              children: [
                GestureDetector(
                  onTap: () => showProductDetails(product),
                  child: ProductCard(product: product),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: () => _deleteProduct(product),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                      ElevatedButton.icon(
                        onPressed: () =>
                            _setProductFoundStatus(product, !product.isFound),
                        label: Text(
                          product.isFound ? 'Mark as Lost' : 'Mark as Found',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: product.isFound
                              ? Colors.deepOrangeAccent
                              : Colors.green,
                          foregroundColor: Colors.white,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.fromLTRB(10, 10, 15, 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        icon: Icon(
                          product.isFound
                              ? Icons.not_interested_sharp
                              : Icons.check_circle_outline,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildUsers() {
    if (_users.isEmpty) {
      return const Center(child: Text('No users found.'));
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadAdminData,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _users.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final user = _users[index];
            final isCurrentUser = user.id == UserService.currentUser?.id;
            return Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: CircleAvatar(
                  backgroundColor: user.isSuspended
                      ? Colors.redAccent.withValues(alpha: 0.15)
                      : Colors.lightBlueAccent.withValues(alpha: 0.18),
                  child: Icon(
                    user.isSuspended ? Icons.block : Icons.person,
                    color: user.isSuspended
                        ? Colors.redAccent
                        : Colors.lightBlueAccent.shade700,
                  ),
                ),
                title: Text(
                  user.username,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${user.email}\n${user.isSuspended ? 'Suspended' : 'Active'}',
                ),
                isThreeLine: true,
                trailing: Switch(
                  value: user.isSuspended,
                  activeThumbColor: Colors.redAccent,
                  onChanged: isCurrentUser
                      ? null
                      : (value) => _setSuspended(user, value),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void showProductDetails(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => ProductPage(product: product),
      ),
    );
  }
}
