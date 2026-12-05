import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as photo;
import 'package:lost_and_found/widgets/app_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lost_and_found/model/draft.dart';
import 'package:lost_and_found/model/product.dart';
import 'package:lost_and_found/pages/draft.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lost_and_found/services/user_service.dart';
import 'package:lost_and_found/services/product_service.dart';

// Prepare uploads off the UI isolate, including images restored from drafts.
({Uint8List bytes, String extension, String contentType})? _preparePostPhoto(
  Uint8List original,
) {
  const maxEdge = 1200;
  final photo.Image? decoded;
  try {
    decoded = photo.decodeImage(original);
  } catch (_) {
    // Some unsupported or malformed files cause the decoder to throw.
    return null;
  }
  if (decoded == null || decoded.numFrames > 1) return null;

  var image = photo.bakeOrientation(decoded);
  final needsResize = image.width > maxEdge || image.height > maxEdge;
  if (needsResize) {
    final scale = maxEdge / math.max(image.width, image.height);
    image = photo.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: photo.Interpolation.average,
    );
  }

  // Preserve transparency in PNGs and screenshots.
  final hasAlpha = image.hasAlpha;
  final bytes = hasAlpha
      ? photo.encodePng(image)
      : photo.encodeJpg(image, quality: 80);
  if (!needsResize && bytes.length >= original.length) return null;

  return (
    bytes: bytes,
    extension: hasAlpha ? 'png' : 'jpg',
    contentType: hasAlpha ? 'image/png' : 'image/jpeg',
  );
}

// Form screen allowing users to create posts
class Request extends StatefulWidget {
  final Product? productToEdit;

  const Request({super.key, this.productToEdit});

  @override
  State<Request> createState() => _Request();
}

class _Request extends State<Request> {
  // Supabase backend database and storage client.
  final supabase = Supabase.instance.client;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  bool _isLoading = false;
  String? _selectedCategory;
  String? _selectedSubcategory;
  String? _selectedLocation;
  File? selectedImage;
  File? selectedImage2;
  String? selectedImageUrl;
  String? selectedImageUrl2;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Categories map with item subcategories.
  final Map<String, List<String>> categories = {
    "Electronics": ["Phone", "Laptop", "Headphones", "Other"],
    "Clothing": ["Shirt", "Jacket", "Pants", "Shoes", "Other"],
    "Accessories": ["Wallet", "Keys", "Watch", "Other"],
    "Jewellery": ["Necklace", "Ring", "Bracelet", "Other"],
    "Student Essentials": [
      "Textbooks",
      "Notebooks",
      "Backpack",
      "Water Bottle",
      "Other",
    ],
    "Other": ["Other"],
  };

  // List of campus buildings and last known locations.
  final List<String> locations = [
    'Library',
    'Business Building',
    'Science Building',
    'Energy & Research Building',
    'SIRC',
    'Shawenjigewining Hall',
    'Engineering Building',
    'Recreation Centre',
  ];

  @override
  void initState() {
    super.initState();
    _loadProductForEditing();
  }

  void _loadProductForEditing() {
    final product = widget.productToEdit;
    if (product == null) return;

    _nameController.text = product.name;
    _descriptionController.text = product.description;
    _selectedCategory = categories.containsKey(product.category)
        ? product.category
        : null;
    _selectedSubcategory =
        _selectedCategory != null &&
            categories[_selectedCategory]!.contains(product.subcategory)
        ? product.subcategory
        : null;
    _selectedLocation = locations.contains(product.location)
        ? product.location
        : null;

    final imageUrls = product.imageUrls
        .where((url) => url.trim().isNotEmpty)
        .toList();
    selectedImageUrl = imageUrls.isNotEmpty ? imageUrls[0] : null;
    selectedImageUrl2 = imageUrls.length > 1 ? imageUrls[1] : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // Reset all form fields
  void _clearForm() {
    setState(() {
      _nameController.clear();
      _descriptionController.clear();
      _selectedCategory = null;
      _selectedSubcategory = null;
      _selectedLocation = null;
      selectedImage = null;
      selectedImage2 = null;
      selectedImageUrl = null;
      selectedImageUrl2 = null;
    });
    _formKey.currentState?.reset();
  }

  // Saves current unsubmitted inputs as a local draft onto local storage
  Future<void> _saveDraft() async {
    final title = _nameController.text.trim();
    final description = _descriptionController.text.trim();

    // Prevent saving an empty draft
    if (title.isEmpty &&
        description.isEmpty &&
        _selectedCategory == null &&
        _selectedSubcategory == null &&
        _selectedLocation == null &&
        selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot save an empty draft.')),
      );
      return;
    }

    final draft = RequestDraft(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      description: description,
      category: _selectedCategory,
      subcategory: _selectedSubcategory,
      location: _selectedLocation,
      imagePath: selectedImage?.path,
      imagePath2: selectedImage2?.path,
      updatedAt: DateTime.now(),
    );

    await DraftStorage.save(draft);

    // Clear form after saving draft
    _clearForm();

    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Draft saved.')));
  }

  // Opens the saved drafts page and restores selected draft fields
  Future<void> _openDrafts() async {
    final draft = await Navigator.push<RequestDraft>(
      context,
      MaterialPageRoute(builder: (_) => const DraftPage()),
    );
    if (draft == null || !mounted) return;

    setState(() {
      _nameController.text = draft.title;
      _descriptionController.text = draft.description;
      _selectedCategory = draft.category;
      _selectedSubcategory = draft.subcategory;
      _selectedLocation = draft.location;
      selectedImage =
          draft.imagePath != null && File(draft.imagePath!).existsSync()
          ? File(draft.imagePath!)
          : null;
      selectedImage2 =
          draft.imagePath2 != null && File(draft.imagePath2!).existsSync()
          ? File(draft.imagePath2!)
          : null;
    });
  }

  // Launches gallery picker to select a photo file.
  Future<void> pickImage({bool isSecond = false}) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      setState(() {
        if (isSecond) {
          selectedImage2 = File(image.path);
          selectedImageUrl2 = null;
        } else {
          selectedImage = File(image.path);
          selectedImageUrl = null;
        }
      });
    }
  }

  // Upload selected image to Supabase and returns its public URL.
  Future<String> uploadImage(File image) async {
    final optimized = await compute(
      _preparePostPhoto,
      await image.readAsBytes(),
    );
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final originalName = image.uri.pathSegments.last;
    final storage = supabase.storage.from('post_images');
    const cacheControl = '604800';
    final String path;

    if (optimized == null) {
      path = 'posts/${stamp}_$originalName';
      await storage.upload(
        path,
        image,
        fileOptions: const FileOptions(cacheControl: cacheControl),
      );
    } else {
      final extensionStart = originalName.lastIndexOf('.');
      final baseName = extensionStart > 0
          ? originalName.substring(0, extensionStart)
          : originalName;
      path = 'posts/${stamp}_$baseName.${optimized.extension}';
      await storage.uploadBinary(
        path,
        optimized.bytes,
        fileOptions: FileOptions(
          cacheControl: cacheControl,
          contentType: optimized.contentType,
        ),
      );
    }

    return storage.getPublicUrl(path);
  }

  // Saves post to database
  Future<void> savePost() async {
    // Upload images if they exist
    String? image1Url;
    String? image2Url;

    if (selectedImage != null) {
      image1Url = await uploadImage(selectedImage!);
    } else {
      image1Url = selectedImageUrl;
    }

    if (selectedImage2 != null) {
      image2Url = await uploadImage(selectedImage2!);
    } else {
      image2Url = selectedImageUrl2;
    }

    // Insert all post details into Supabase
    final userId = UserService.currentUser?.id;
    final Map<String, dynamic> postData = {
      'name': _nameController.text.trim(),
      'description': _descriptionController.text.trim(),
      'category': _selectedCategory,
      'subcategory': _selectedSubcategory,
      'last_location': _selectedLocation,
      'image1_url': image1Url,
      'image2_url': image2Url,
    };
    if (widget.productToEdit == null && userId != null) {
      postData['user_id'] = userId;
    }

    if (widget.productToEdit != null && widget.productToEdit!.id != null) {
      await ProductService.updateProduct(widget.productToEdit!.id!, postData);
    } else {
      await ProductService.createProduct(postData);
    }
  }

  // Validates form inputs, uploads photos, publishes post, and clears inputs.
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    _formKey.currentState!.save();

    setState(() {
      _isLoading = true;
    });

    try {
      await savePost();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.productToEdit == null
                ? 'Post created successfully!'
                : 'Post updated successfully!',
          ),
        ),
      );

      if (widget.productToEdit == null) {
        _clearForm();
      } else {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error saving post: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deletePost() async {
    final product = widget.productToEdit;
    if (product?.id == null) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text(
          'This will permanently delete your post. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;

    setState(() => _isLoading = true);
    try {
      await ProductService.deleteProduct(product!.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post deleted successfully.')),
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete post: $error')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.productToEdit == null ? "Create" : "Edit"),
        actions: [
          if (widget.productToEdit != null)
            IconButton(
              onPressed: _isLoading ? null : _deletePost,
              tooltip: 'Delete post',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
            ),
          if (widget.productToEdit == null) ...[
            TextButton.icon(
              onPressed: _saveDraft,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save draft'),
            ),
            TextButton.icon(
              onPressed: _openDrafts,
              icon: const Icon(Icons.drafts_sharp),
              label: const Text('Open drafts'),
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(left: 20, right: 20, top: 12),
        child: Form(
          key: _formKey,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title Field
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text("Title", style: TextStyle(fontSize: 18)),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: "What would you like to call this post?",
                      prefixIcon: Icon(Icons.title),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty || value.length < 3) {
                        return 'Please enter a title of at least 3 characters';
                      }
                      return null;
                    },
                    maxLength: 30,
                  ),
                ),

                // Description Field
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text("Description", style: TextStyle(fontSize: 18)),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: _descriptionController,
                    keyboardType: TextInputType.multiline,
                    decoration: const InputDecoration(
                      hintText: "Describe what you're looking for...",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                    ),
                    maxLines: 3,
                    maxLength: 500,
                    validator: (value) {
                      if (value == null || value.isEmpty || value.length < 5) {
                        return 'Please be more descriptive';
                      }
                      return null;
                    },
                  ),
                ),

                // Category & Subcategory
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    "Category & Subcategory",
                    style: TextStyle(fontSize: 18),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('category-${_selectedCategory ?? ''}'),
                          isExpanded: true,
                          initialValue: _selectedCategory,
                          decoration: const InputDecoration(
                            hintText: "Select a category",
                            prefixIcon: Icon(Icons.category),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(10),
                              ),
                            ),
                          ),
                          items: categories.keys.map((category) {
                            return DropdownMenuItem<String>(
                              value: category,
                              child: Text(category),
                            );
                          }).toList(),
                          validator: (value) {
                            if (value == null) {
                              return 'Please select a category';
                            }
                            return null;
                          },
                          onChanged: (String? value) {
                            setState(() {
                              _selectedCategory = value;
                              _selectedSubcategory = null;
                            });
                            _formKey.currentState?.validate();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(_selectedCategory),
                          isExpanded: true,
                          decoration: const InputDecoration(
                            hintText: "Select a subcategory",
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(10),
                              ),
                            ),
                          ),
                          initialValue: _selectedSubcategory,
                          items: (categories[_selectedCategory] ?? []).map((
                            subcategory,
                          ) {
                            return DropdownMenuItem<String>(
                              value: subcategory,
                              child: Text(
                                subcategory,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          validator: (value) {
                            if (value == null) {
                              return 'Please select a subcategory';
                            }
                            return null;
                          },
                          onChanged: _selectedCategory == null
                              ? null
                              : (value) {
                                  setState(() {
                                    _selectedSubcategory = value;
                                  });
                                },
                        ),
                      ),
                    ],
                  ),
                ),

                // Location Selection
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    "Last Known Location",
                    style: TextStyle(fontSize: 18),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('location-${_selectedLocation ?? ''}'),
                    initialValue: _selectedLocation ?? '',
                    decoration: const InputDecoration(
                      hintText: "Location",
                      prefixIcon: Icon(Icons.location_on_rounded),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text('No location'),
                      ),
                      ...locations.map((location) {
                        return DropdownMenuItem<String>(
                          value: location,
                          child: Text(location),
                        );
                      }),
                    ],
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedLocation = newValue == null || newValue.isEmpty
                            ? null
                            : newValue;
                      });
                    },
                  ),
                ),

                // Photos row
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text("Upload Image", style: TextStyle(fontSize: 18)),
                ),
                Row(
                  children: [
                    // First Image
                    Expanded(
                      child: selectedImage == null && selectedImageUrl == null
                          ? InkWell(
                              onTap: () => pickImage(isSecond: false),
                              child: Container(
                                height: 150,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.cloud_upload_outlined,
                                      size: 35,
                                      color: Colors.grey,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      "Upload an image",
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Stack(
                              children: [
                                Container(
                                  height: 150,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: AppImage(
                                      source:
                                          selectedImage?.path ??
                                          selectedImageUrl!,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: CircleAvatar(
                                    backgroundColor: Colors.black54,
                                    radius: 16,
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          selectedImage = null;
                                          selectedImageUrl = null;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 10),

                    // Second Image
                    Expanded(
                      child: selectedImage2 != null || selectedImageUrl2 != null
                          ? Stack(
                              children: [
                                Container(
                                  height: 150,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: AppImage(
                                      source:
                                          selectedImage2?.path ??
                                          selectedImageUrl2!,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: CircleAvatar(
                                    backgroundColor: Colors.black54,
                                    radius: 16,
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          selectedImage2 = null;
                                          selectedImageUrl2 = null;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : InkWell(
                              onTap:
                                  selectedImage != null ||
                                      selectedImageUrl != null
                                  ? () => pickImage(isSecond: true)
                                  : null,
                              child: Opacity(
                                opacity:
                                    selectedImage != null ||
                                        selectedImageUrl != null
                                    ? 1.0
                                    : 0.4,
                                child: Container(
                                  height: 150,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.cloud_upload_outlined,
                                        size: 35,
                                        color: Colors.grey,
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        "Upload another image",
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),

                // Post Submit Button
                Padding(
                  padding: const EdgeInsets.only(bottom: 10, top: 19),
                  child: Container(
                    alignment: Alignment.center,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "Publish",
                              style: TextStyle(color: Colors.white),
                            ),
                    ),
                  ),
                ),
                // const SizedBox(height: 150),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
