import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:lost_and_found/services/user_service.dart';

// Class that holds an unfinished post
class RequestDraft {
  // RequestDraft constructor
  const RequestDraft({
    required this.id,
    required this.title,
    required this.description,
    this.category,
    this.subcategory,
    this.location,
    this.imagePath,
    this.imagePath2,
    required this.updatedAt,
  });

  // String variable for the draft Id
  final String id;
  // String variable for the draft title
  final String title;
  // String variable for the description
  final String description;
  // String variable for the category
  final String? category;
  // String variable for the subcategory
  final String? subcategory;
  // String variable for the location
  final String? location;
  // String variable for the first photo's file path
  final String? imagePath;
  // String variable for the second photo's file path
  final String? imagePath2;
  // DateTime variable for when the draft was last saved
  final DateTime updatedAt;

  // Function to turn a draft into JSON
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'subcategory': subcategory,
    'location': location,
    'imagePath': imagePath,
    'imagePath2': imagePath2,
    'updatedAt': updatedAt.toIso8601String(),
  };

  // Function to rebuild the draft from the saved JSON values
  factory RequestDraft.fromJson(Map<String, dynamic> json) => RequestDraft(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    category: json['category'] as String?,
    subcategory: json['subcategory'] as String?,
    location: json['location'] as String?,
    imagePath: json['imagePath'] as String?,
    imagePath2: json['imagePath2'] as String?,
    updatedAt:
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

// Class that saves unfinished posts on this device
class DraftStorage {
  // Function to get the storage key for the user's drafts
  static String get _userStorageKey {
    // String variable for the user Id or guest label
    final userId = UserService.currentUser?.id ?? 'guest';
    // Return the key for the user's drafts
    return 'request_drafts_$userId';
  }

  // String variable for the key for guest drafts
  static const _guestStorageKey = 'request_drafts_guest';

  // Function to load saved drafts from the device
  static Future<List<RequestDraft>> load() async {
    // SharedPreferencesAsync variable for reading drafts from the device
    final prefs = SharedPreferencesAsync();
    // String variable for the saved draft JSON
    var raw = await prefs.getString(_userStorageKey);

    // If there are no drafts for the user, try the guest key
    if ((raw == null || raw.isEmpty) && _userStorageKey != _guestStorageKey) {
      raw = await prefs.getString(_guestStorageKey);
    }

    // If there are no drafts, return an empty list
    if (raw == null || raw.isEmpty) return [];

    // List variable for the list read from JSON
    final decoded = jsonDecode(raw) as List<dynamic>;
    // List variable for the draft objects
    final drafts = decoded
        .map((item) => RequestDraft.fromJson(item as Map<String, dynamic>))
        .toList();
    // Sort the drafts by last update time
    drafts.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return drafts;
  }

  // Function to add or update a draft
  static Future<void> save(RequestDraft draft) async {
    // List variable for the drafts
    final drafts = await load();
    // Integer variable for the draft's list position, or -1 if missing
    final index = drafts.indexWhere((item) => item.id == draft.id);
    // Add the draft if it is new
    if (index == -1) {
      drafts.insert(0, draft);
    } else {
      // Replace the draft if the Id already exists
      drafts[index] = draft;
    }

    // SharedPreferencesAsync variable for saving drafts on the device
    final prefs = SharedPreferencesAsync();
    // Save the drafts as JSON
    await prefs.setString(
      _userStorageKey,
      jsonEncode(drafts.map((item) => item.toJson()).toList()),
    );
  }

  // Function to delete a draft by Id
  static Future<void> delete(String id) async {
    // List variable for the drafts
    final drafts = await load();
    // Remove the draft if it exists
    drafts.removeWhere((draft) => draft.id == id);
    // SharedPreferencesAsync variable for saving drafts on the device
    final prefs = SharedPreferencesAsync();
    // Save the drafts as JSON
    await prefs.setString(
      _userStorageKey,
      jsonEncode(drafts.map((item) => item.toJson()).toList()),
    );
  }
}
