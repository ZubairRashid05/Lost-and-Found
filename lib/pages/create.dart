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

// Function to prepare post photos in the background
({Uint8List bytes, String extension, String contentType})? _preparePostPhoto(
  Uint8List original,
) {
  // Integer variable for the longest allowed photo side in pixels
  const maxEdge = 1200;
  // Image variable for the photo read from the file
  final photo.Image? decoded;
  try {
    decoded = photo.decodeImage(original);
  } catch (_) {
    // Some unsupported or malformed files cause the decoder to throw
    return null;
  }
  // Use the original file if the image cannot be read or has multiple frames
  if (decoded == null || decoded.numFrames > 1) return null;

  // Image variable for the photo turned the right way
  var image = photo.bakeOrientation(decoded);
  // Boolean variable for whether the photo is too big
  final needsResize = image.width > maxEdge || image.height > maxEdge;
  // Resize only when one side is over the limit
  if (needsResize) {
    // Double variable for how much to shrink the photo
    final scale = maxEdge / math.max(image.width, image.height);
    image = photo.copyResize(
      image,
      width: math.max(1, (image.width * scale).round()),
      height: math.max(1, (image.height * scale).round()),
      interpolation: photo.Interpolation.average,
    );
  }

  // Boolean variable for whether the photo has transparent parts
  final hasAlpha = image.hasAlpha;
  // Uint8List variable for the PNG or JPEG file contents
  final bytes = hasAlpha
      ? photo.encodePng(image)
      : photo.encodeJpg(image, quality: 80);
  // Keep a small photo as is if compression does not help
  if (!needsResize && bytes.length >= original.length) return null;

  return (
    bytes: bytes,
    extension: hasAlpha ? 'png' : 'jpg',
    contentType: hasAlpha ? 'image/png' : 'image/jpeg',
  );
}

// Class that shows the post form
class Request extends StatefulWidget {
  // Product variable for the post being edited
  final Product? productToEdit;

  const Request({super.key, this.productToEdit});

  @override
  State<Request> createState() => _Request();
}

class _Request extends State<Request> {
  // SupabaseClient variable for the Supabase database and storage
  final supabase = Supabase.instance.client;

  // TextEditingController variable for the item title field
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  // Boolean variable for whether a save is running
  bool _isLoading = false;
  String? _loadedDraftId;
  // String variable for the selected category
  String? _selectedCategory;
  String? _selectedSubcategory;
  String? _selectedLocation;
  // File variable for the first picked photo file
  File? selectedImage;
  File? selectedImage2;
  // String variable for the first saved photo link
  String? selectedImageUrl;
  String? selectedImageUrl2;

  // GlobalKey variable for checking the form before saving
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Map variable for subcategories for each category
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

  // List variable for the list of campus locations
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

  // Function to fill the form for editing
  void _loadProductForEditing() {
    final product = widget.productToEdit;
    // Start with an empty form for a new post
    if (product == null) return;

    _nameController.text = product.name;
    _descriptionController.text = product.description;
    // Restore selections that still exist in the form's dropdowns
    _selectedCategory = categories.containsKey(product.category)
        ? product.category
        : null;
    // Keep the subcategory if it matches the category
    _selectedSubcategory =
        _selectedCategory != null &&
            categories[_selectedCategory]!.contains(product.subcategory)
        ? product.subcategory
        : null;
    _selectedLocation = locations.contains(product.location)
        ? product.location
        : null;

    // List variable for the saved photo links
    final imageUrls = product.imageUrls
        .where((url) => url.trim().isNotEmpty)
        .toList();
    // Fill the photo slots from saved links
    selectedImageUrl = imageUrls.isNotEmpty ? imageUrls[0] : null;
    selectedImageUrl2 = imageUrls.length > 1 ? imageUrls[1] : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // Function to clear the form
  void _clearForm() {
    setState(() {
      _loadedDraftId = null;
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

  // Function to save the form as a draft
  Future<void> _saveDraft() async {
    // String variable for the title with spaces trimmed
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

    // RequestDraft variable for the draft made from the form
    final draft = RequestDraft(
      id: _loadedDraftId ?? DateTime.now().microsecondsSinceEpoch.toString(),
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

    // Show the saved message if the form is open
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Draft saved.')));
  }

  // Function to open and load a draft
  Future<void> _openDrafts() async {
    final draft = await Navigator.push<RequestDraft>(
      context,
      MaterialPageRoute(builder: (_) => const DraftPage()),
    );
    // Stop if no draft was picked or the form closed
    if (draft == null || !mounted) return;

    setState(() {
      _loadedDraftId = draft.id;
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

  // Function to pick a gallery photo
  Future<void> pickImage({bool isSecond = false}) async {
    // ImagePicker variable for picking a gallery photo
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    // Keep the current photos if the user cancels the picker
    if (image != null) {
      setState(() {
        // Replace the second slot when its upload button was used
        if (isSecond) {
          selectedImage2 = File(image.path);
          selectedImageUrl2 = null;
        } else {
          // Otherwise replace the photo in the first slot
          selectedImage = File(image.path);
          selectedImageUrl = null;
        }
      });
    }
  }

  // Function to upload a post photo and get its link
  Future<String> uploadImage(File image) async {
    // Record variable for the smaller photo, if one was made
    final optimized = await compute(
      _preparePostPhoto,
      await image.readAsBytes(),
    );
    // Integer variable for the timestamp in the upload name
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final originalName = image.uri.pathSegments.last;
    // StorageFileApi variable for the photo storage bucket
    final storage = supabase.storage.from('post_images');
    const cacheControl = '604800';
    // String variable for the photo's upload path
    final String path;

    // Upload the original if there is no smaller file
    if (optimized == null) {
      path = 'posts/${stamp}_$originalName';
      await storage.upload(
        path,
        image,
        fileOptions: const FileOptions(cacheControl: cacheControl),
      );
    } else {
      // Integer variable for where the file extension starts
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

  // Function to save a new post or update the post being edited
  Future<void> savePost() async {
    // String variable for the first photo link
    String? image1Url;
    // String variable for the second photo link
    String? image2Url;

    // Upload the new photo for the first slot
    if (selectedImage != null) {
      image1Url = await uploadImage(selectedImage!);
    } else {
      // Otherwise keep the existing URL for the first photo
      image1Url = selectedImageUrl;
    }

    // Check the second slot for a new file as well
    if (selectedImage2 != null) {
      image2Url = await uploadImage(selectedImage2!);
    } else {
      // Otherwise keep the existing URL for the second photo
      image2Url = selectedImageUrl2;
    }

    // String variable for the signed-in user's Id
    final userId = UserService.currentUser?.id;
    // Map variable for the post fields sent to Supabase
    final Map<String, dynamic> postData = {
      'name': _nameController.text.trim(),
      'description': _descriptionController.text.trim(),
      'category': _selectedCategory,
      'subcategory': _selectedSubcategory,
      'last_location': _selectedLocation,
      'image1_url': image1Url,
      'image2_url': image2Url,
    };
    // Set the owner when creating a new post
    if (widget.productToEdit == null && userId != null) {
      postData['user_id'] = userId;
    }

    // Update the existing row if its ID is available
    if (widget.productToEdit != null && widget.productToEdit!.id != null) {
      await ProductService.updateProduct(widget.productToEdit!.id!, postData);
    } else {
      // Otherwise insert a new post using the form values
      await ProductService.createProduct(postData);
    }
  }

  // Function to check and save the form
  Future<void> _submit() async {
    // Fix missing or short fields before uploading
    if (!_formKey.currentState!.validate()) {
      return;
    }
    _formKey.currentState!.save();
    final draftId = _loadedDraftId;

    setState(() {
      _isLoading = true;
    });

    try {
      await savePost();

      var draftCleanupFailed = false;
      if (widget.productToEdit == null && draftId != null) {
        try {
          await DraftStorage.delete(draftId);
        } catch (error) {
          debugPrint('Could not remove published draft: $error');
          draftCleanupFailed = true;
        }
      }

      // Stop if the form closed during saving
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.productToEdit == null
                ? (draftCleanupFailed
                      ? 'Post published, but the draft could not be removed.'
                      : 'Post created successfully!')
                : 'Post updated successfully!',
          ),
        ),
      );

      // Clear the form after publishing a new post
      if (widget.productToEdit == null) {
        _clearForm();
      } else {
        // Go back and tell the last page to reload
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error saving post: $error')));
    } finally {
      // Turn the buttons back on if the form is open
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _markAsFound() async {
    final product = widget.productToEdit;
    final productId = product?.id;
    if (_isLoading || productId == null || product?.isFound == true) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark item as found?'),
        content: const Text(
          'This will remove the post from the lost items feed and return you '
          'to your profile. Any unsaved edits will be discarded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Mark as found'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _isLoading) return;

    setState(() => _isLoading = true);
    try {
      await ProductService.updateProduct(productId, {'is_found': true});
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item marked as found.')),
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not mark item as found: $error')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Function to show the post form and photos
  @override
  Widget build(BuildContext context) {
    // Scaffold widget for the create or edit screen
    return Scaffold(
      // AppBar widget for the page title and post actions
      appBar: AppBar(
        title: Text(widget.productToEdit == null ? "Create" : "Edit"),
        actions: [
          if (widget.productToEdit?.id != null &&
              widget.productToEdit?.isFound == false)
            TextButton.icon(
              onPressed: _isLoading ? null : _markAsFound,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Mark as found'),
            ),
          if (widget.productToEdit == null) ...[
            TextButton.icon(
              // Save what is entered without publishing
              onPressed: _isLoading ? null : _saveDraft,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save draft'),
            ),
            TextButton.icon(
              // Open the list of saved drafts
              onPressed: _isLoading ? null : _openDrafts,
              icon: const Icon(Icons.drafts_sharp),
              label: const Text('Open drafts'),
            ),
          ],
        ],
      ),
      // Scroll view so the whole form fits on a small screen
      body: SingleChildScrollView(
        // Space above the form and along both sides
        padding: const EdgeInsets.only(left: 20, right: 20, top: 12),
        // Form widget to check the fields before saving
        child: Form(
          key: _formKey,
          // SafeArea widget to keep the form clear of system bars
          child: SafeArea(
            // Column widget to stack the form fields
            child: Column(
              // Line up the fields along the left edge
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title Field
                const Padding(
                  // Space between the title label and field
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text("Title", style: TextStyle(fontSize: 18)),
                ),
                Padding(
                  // Space below the title field
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: _nameController,
                    // Show a title hint, an icon, and a rounded outline
                    decoration: const InputDecoration(
                      hintText: "What would you like to call this post?",
                      prefixIcon: Icon(Icons.title),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                    ),
                    validator: (value) {
                      // Require a title with at least three characters
                      if (value == null || value.isEmpty || value.length < 3) {
                        return 'Please enter a title of at least 3 characters';
                      }
                      return null;
                    },
                    // Stop the title at 30 characters
                    maxLength: 30,
                  ),
                ),

                // Description Field
                const Padding(
                  // Space between the description label and field
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text("Description", style: TextStyle(fontSize: 18)),
                ),
                Padding(
                  // Space below the description field
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: _descriptionController,
                    // Let the description take more than one line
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
                      // Require a description with at least five characters
                      if (value == null || value.isEmpty || value.length < 5) {
                        return 'Please be more descriptive';
                      }
                      return null;
                    },
                  ),
                ),

                // Category & Subcategory
                const Padding(
                  // Space below the category label
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    "Category & Subcategory",
                    style: TextStyle(fontSize: 18),
                  ),
                ),
                Padding(
                  // Space below the dropdowns
                  padding: const EdgeInsets.only(bottom: 10),
                  // Row widget to put the category dropdowns side by side
                  child: Row(
                    children: [
                      // Expanded widget to give the first dropdown its share of the row
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('category-${_selectedCategory ?? ''}'),
                          isExpanded: true,
                          initialValue: _selectedCategory,
                          // Show a rounded dropdown with a category icon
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
                            // Ask the user to choose a category before saving
                            if (value == null) {
                              return 'Please select a category';
                            }
                            return null;
                          },
                          // Save the category and reset the subcategory
                          onChanged: (String? value) {
                            setState(() {
                              _selectedCategory = value;
                              // Clear the old subcategory when the main category changes
                              _selectedSubcategory = null;
                            });
                            _formKey.currentState?.validate();
                          },
                        ),
                      ),
                      // Space between the category dropdowns
                      const SizedBox(width: 10),
                      // Expanded widget to give the second dropdown the same room
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(_selectedCategory),
                          isExpanded: true,
                          // Give the subcategory its own hint and outline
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
                            // Require a subcategory for the selected category
                            if (value == null) {
                              return 'Please select a subcategory';
                            }
                            return null;
                          },
                          // Keep this dropdown disabled until a main category is selected
                          // Enable the subcategory dropdown only after choosing a category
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
                  // Space below the location label
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    "Last Known Location",
                    style: TextStyle(fontSize: 18),
                  ),
                ),
                Padding(
                  // Space below the location dropdown
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('location-${_selectedLocation ?? ''}'),
                    initialValue: _selectedLocation ?? '',
                    // Add a location pin inside the location dropdown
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
                    // Save no location if the user clears the choice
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
                  // Space between the upload label and the photo boxes
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text("Upload Image", style: TextStyle(fontSize: 18)),
                ),
                // Row widget to put both photo slots side by side
                Row(
                  children: [
                    // First Image
                    Expanded(
                      // Show the upload button if there is no first photo
                      child: selectedImage == null && selectedImageUrl == null
                          ? InkWell(
                              // Open the gallery to choose the first photo
                              onTap: () => pickImage(isSecond: false),
                              // Container widget for the first photo upload box
                              child: Container(
                                height: 150,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                // Column widget to put the upload icon above its label
                                child: const Column(
                                  // Center the upload icon and text in the box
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
                                  // ClipRRect widget to round the first photo's corners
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
                                // Positioned widget to put the remove button over the first photo
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: CircleAvatar(
                                    backgroundColor: Colors.black54,
                                    radius: 16,
                                    child: IconButton(
                                      // Remove the extra space inside the first photo's remove button
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      // Clear both the local file and saved link for the first photo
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
                    // Space between the two photo slots
                    const SizedBox(width: 10),

                    // Second Image
                    Expanded(
                      // Show the new or saved second photo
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
                                  // ClipRRect widget to round the second photo's corners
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
                                // Positioned widget to put the remove button over the second photo
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: CircleAvatar(
                                    backgroundColor: Colors.black54,
                                    radius: 16,
                                    child: IconButton(
                                      // Remove the extra space inside the second photo's remove button
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                      // Clear both the local file and saved link for the second photo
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
                              // Only let the user pick a second photo after adding the first
                              onTap:
                                  selectedImage != null ||
                                      selectedImageUrl != null
                                  ? () => pickImage(isSecond: true)
                                  : null,
                              // Fade the second upload box until the first photo is picked
                              child: Opacity(
                                opacity:
                                    selectedImage != null ||
                                        selectedImageUrl != null
                                    ? 1.0
                                    : 0.4,
                                // Container widget for the second photo upload box
                                child: Container(
                                  height: 150,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Column(
                                    // Center the upload prompt in the second photo box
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
                  // Space above and below the publish button
                  padding: const EdgeInsets.only(bottom: 10, top: 19),
                  // Container widget to center the publish button
                  child: Container(
                    alignment: Alignment.center,
                    child: ElevatedButton(
                      // Disable the submit button while a request is running
                      onPressed: _isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                      ),
                      child: _isLoading
                          // SizedBox widget for a small spinner inside the button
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
