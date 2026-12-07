# Lost & Found - Campus Application

A modern, full-featured Flutter mobile application designed for Ontario Tech University students to report, track, and recover lost items across campus.

---

## Key Features

### Home Feed & Campus Search
* **Dynamic Grid Layout**: Toggle between list views, 2-column grid, and compact grids.
* **Instant Search & Filters**: Live keyword search across item titles/descriptions and campus building filters (*Library, SIRC, Business Building, Science Building, Engineering Building, Recreation Centre, Shaw Hall*).
* **Status Badge**: Clear visual indicators for item statuses (`FOUND`, etc.).

### Interactive Product Details & Fullscreen Media
* **Multi-Image Carousel Slider**: Swipe through multiple photos per item with active page indicators.
* **Pinch-to-Zoom Fullscreen Viewer**: Tap any photo to launch an interactive full-screen viewer using `PhotoViewGallery`.
* **Finder & Location Info**: View post details, location tags, category, subcategories, and full descriptions.

### Create Posts & Draft Management
* **Post Form Validation**: Input fields for Title, Description, Category/Subcategory, and Campus Location.
* **Multi-Photo Attachments**: Attach and preview images before publishing to Supabase Storage.
* **Offline Drafts**: Save draft posts locally using `SharedPreferencesAsync` via `DraftStorage`.

### Admin Dashboard & Moderation
* **Admin Role Support**: Dedicated tabs for administrators (`Posts`, `Users`, `Inbox`).
* **Content & User Moderation**: Manage user posts and user accounts (including account suspension tracking via Supabase Realtime).

### Messaging Inbox & Realtime Chat
* **Chat & Realtime Streams**: Live messaging supporting text and photos between users.
* **Unread Status & Read Tracking**: Track unread conversation states with `ConversationReadState`.
* **Local System Notifications**: Device notifications for incoming chat messages and admin updates powered by `flutter_local_notifications` and Supabase Realtime listeners.

### Dark Mode & Navigation
* **Global Dark Mode**: Dynamic dark/light mode toggle powered by `ValueNotifier<ThemeMode>`.
* **Bottom Navigation (`GNav`)**: Tailored navigation for regular users (Home, Create, Inbox, Profile) and admins (Posts, Users, Inbox).

### Profile & Account Settings
* **User Profile & Posts**: View account info and list of user-created posts.
* **Account Settings**: Edit and sync username and email with Supabase authentication.

---

## Demo Video
* This video demonstrates the functionaliy of the application:\
https://drive.google.com/file/d/1tn3Ogmd0_loWeSnMFmnJAcxZbSGurf1Q/view?usp=sharing

---

## Tech Stack & Dependencies

| Category | Technology |
| :--- | :--- |
| **Framework** | [Flutter](https://flutter.dev) (Dart) |
| **Backend & Database** | [Supabase](https://supabase.com) (`supabase_flutter`) |
| **Local Storage** | `shared_preferences` (`SharedPreferencesAsync`) |
| **Media Handling** | `image_picker`, `photo_view`, `cached_network_image` |
| **Notifications** | `flutter_local_notifications` |
| **UI Components** | Material 3 Design, Google Nav Bar (`google_nav_bar`) |

---

## Project Structure

```
lib/
├── app_routes.dart            # Named routes definition
├── main.dart                  # Application entry point, ThemeNotifier, AuthGate, & routes
├── model/                     # Data Models
│   ├── conversation.dart      # Chat conversation model
│   ├── draft.dart             # RequestDraft model & DraftStorage manager
│   ├── message.dart           # Chat message model
│   ├── product.dart           # Product data model
│   └── user.dart              # User profile model
├── pages/                     # Screens & Views
│   ├── chat_page.dart         # Direct messaging & photo chat view
│   ├── create.dart            # Post creation form & draft actions
│   ├── draft.dart             # Saved drafts list screen
│   ├── forgot_password.dart   # Password recovery screen
│   ├── home.dart              # Main feed, search, location filters, & details trigger
│   ├── inbox.dart             # Chat conversations & notifications screen
│   ├── login.dart             # Supabase authentication screen
│   ├── manage_posts.dart      # Admin post moderation screen
│   ├── manage_users.dart      # Admin user moderation screen
│   ├── profile.dart           # User profile & user posts screen
│   ├── settings.dart          # Username & account settings screen
│   └── signup.dart            # User registration screen
├── services/                  # Business Logic & API Services
│   ├── chat_service.dart      # Messaging operations
│   ├── conversation_read_state.dart # Read status persistence
│   ├── conversation_service.dart    # Conversation loading & queries
│   ├── product_service.dart   # Product CRUD operations
│   └── user_service.dart      # User profiles & admin checks
└── widgets/                   # Reusable Widgets
    ├── app_image.dart         # Cached image loading
    ├── common_widgets.dart    # Reusable UI components
    ├── draft_product_card.dart# Card layout for saved draft items
    ├── navbar.dart            # Floating bottom navigation bar (GNav) & role routing
    ├── notifications.dart     # Notification handlers & helpers
    ├── product_card.dart      # Feed item card layout
    ├── product_page.dart      # Product details modal & full-screen viewer
    └── text_message.dart      # Chat message bubble widget
```

---

## Getting Started

### Supabase configuration

The app supports email verification for signup, password resets, and email changes. Username sign-in requires unique usernames and the deployed Supabase Edge Function.

### Prerequisites
* [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.0.0`)
* Android Studio or VS Code with Flutter extension
* Android Emulator or physical Android device

### Installation

1. **Clone the Repository:**
   ```bash
   git clone https://github.com/your-username/Lost-and-Found.git
   cd Lost-and-Found
   ```

2. **Install Pub Dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run Static Analysis:**
   ```bash
   flutter analyze
   ```

4. **Launch the Application:**
   ```bash
   flutter run
   ```

---

## Login information
### Admin: 
* **Email:** `admin@gmail.com`
* **Password:** `123456`

### Guest:
* `Continue as guest` to use the app as a guest user.

### New User:
* Create a new account.

### Existing regular accounts:
* **Email:** omar.abdalla1@ontariotechu.net
* **Password:** @Bc12345!

* **Email:** nimdula48@gmail.com
* **Password:** @Bc12345

* **Email:** sithil.perera@ontariotechu.net
* **Password:** @bC12345

---

## Generative AI Usage and Acknowledgement

| AI Tool Used | Prompt(s) Used                                                                                                                                | Purpose/How It Was Used                                                                                                                                                                                                                    |
|:-------------|:----------------------------------------------------------------------------------------------------------------------------------------------|:-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **Gemini**   | “How do I implement the use of shared_preferences for local storage draft saving and keeping a user logged in after a re-run of the program?” | Assisted in implementing `shared_preferences` to store post drafts in local storage and maintain active user sessions across app restarts.                                                                                                 |
| **Gemini**   | “How do I handle Supabase authentication (sign in, sign up) and sync updated user metadata (username/email) with database tables in Flutter?” | Generated starter code and error-handling patterns for Supabase Auth in `login.dart`, `signup.dart`, and profile data synchronization in `settings.dart`.                                                                                  |
| **Gemini**   | “How to implement dynamic grid column toggling (1, 2, 3 columns) and filters for campus location search in Flutter?”                          | Assisted in generating the `RequestDraft` model (`toJson`/`fromJson`) and static `DraftStorage` helper methods (`load`, `save`, `delete`) in `draft.dart` for local draft management.                                                      |
| **ChatGPT**  | “What are some good UI features/settings that we can implement in our project to enhance user experience?”                                    | Provided feature recommendations implemented in the project, including dark mode, product cards, keyword search functionality, and a homepage navigation drawer.                                                                           |
| **ChatGPT**  | “How to handle row level security for a table within supabase? What are the recommended policies for each table"                              | Guided the design of Supabase Row Level Security (RLS) policies. Established public read access for guest browsing, enforced creator-only permissions (`auth.uid() = user_id`) for post mutations, and secured user profile modifications. |
| **ChatGPT**  | “What are some methods that can be used to verify whether an email used for an account is valid or not”                                       | Assisted in exploring email validation and verification methods to improve the reliability of account registration and authentication. Provided guidance on verifying email addresses through Supabase authentication services.            |
| **ChatGPT**  | “What are some workarounds or methods to avoid hitting the caching quota limit”                                                               | Provided guidance on managing Supabase resource consumption and reducing unnecessary data transfers. Assisted in identifying potential optimization strategies to minimize egress usage and remain within the limitations of the Supabase free-tier plan. |
| **Gemini**   | “How can I automatically update associated database records when a user changes their username?”                                                | Provided guidance on maintaining data consistency between user profiles and existing post records in Supabase.                                                                                                                             |
