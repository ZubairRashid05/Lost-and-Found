import 'package:flutter/material.dart';
import 'package:lost_and_found/pages/settings.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/widgets/product_card.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/services/product_service.dart';
import 'package:lost_and_found/pages/create.dart';

// User profile screen showing current user details and user-created posts.
class Profile extends StatefulWidget {
  const Profile({super.key});

  @override
  State<Profile> createState() => _Profile();
}

class _Profile extends State<Profile> {
  List<Product> products = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    try {
      final loadedProducts = await ProductService.getCurrentUserProducts();
      loadedProducts.sort((a, b) {
        if (a.isFound != b.isFound) {
          return a.isFound ? 1 : -1;
        }

        final aUpdated = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bUpdated = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bUpdated.compareTo(aUpdated);
      });

      if (mounted) {
        setState(() {
          products = loadedProducts;
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading data: $e");
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = UserService.currentUser;
    final userEmail = currentUser?.contact ?? 'No contact found';
    final userUsername = currentUser?.username.isNotEmpty == true
        ? currentUser!.username
        : 'No username found';

    return Scaffold(
      appBar: AppBar(title: const Text("Your Profile")),
      body: RefreshIndicator(
        onRefresh: loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          children: [
            // Profile User Info Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.lightBlueAccent.shade700,
                    child: Icon(Icons.person, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userUsername,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        Text(
                          userEmail,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings),
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const Settings(),
                        ),
                      );
                      if (mounted) {
                        setState(() {});
                        await loadData();
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: isDark ? Colors.grey.shade800 : null),
            const SizedBox(height: 16),
            Text(
              "Your posts",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 16),
            isLoading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : products.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        "You haven't posted any items yet.",
                        style: TextStyle(
                          color: isDark ? Colors.white60 : Colors.black54,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  )
                : SafeArea(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: Column(
                        spacing: 15,
                        children: [
                          for (var x in products)
                            Stack(
                              children: [
                                ProductCard(product: x),
                                if (!x.isFound)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        final didUpdate =
                                            await Navigator.push<bool>(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    Request(productToEdit: x),
                                              ),
                                            );

                                        if (didUpdate == true && mounted) {
                                          await loadData();
                                        }
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                      ),
                                      child: const Text(
                                        "Edit",
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
