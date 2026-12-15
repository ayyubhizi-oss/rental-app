// ─── app_strings.dart ─────────────────────────────────────────────────────────
// Single source of truth for ALL text in the app.
// English is the default. TranslationService will translate these at app start.
// To add new strings: add a key here + use AppStrings.get('key') in your widget.

class AppStrings {
  AppStrings._();

  // IMPORTANT — placeholder convention: any string that needs a dynamic
  // value inserted uses numeric tokens like {0} / {1}, never a dictionary
  // word like {city} or {n}. When these strings get machine-translated,
  // the translator doesn't know a word inside braces is a token — it
  // translates the word too (e.g. {city} → {مدينة} in Arabic), which
  // breaks `.replaceAll('{city}', value)` in the widget code and leaves
  // the raw placeholder visible on screen. Plain digits inside braces are
  // reliably left alone by translation, so every templated key below uses
  // {0}, {1}, etc. — match this convention for any new templated string.

  // ── Raw English strings (source for translation) ──────────────────────────
  static const Map<String, String> defaults = {
    // ── Location Setup Screen ────────────────────────────────────────────
    'set_your_location': 'Set Your Location',
    'find_properties_near_you': 'Find the best properties near you',
    'choose_country_region_city': 'Choose your country, region & city',
    'quick_setup': 'Quick Setup',
    'manual_selection': 'Manual Selection',
    'use_current_location': 'Use Current Location',
    'auto_detect_via_gps': 'Auto-detect via GPS — fastest setup',
    'detecting': 'Detecting…',
    'getting_gps_position': 'Getting your GPS position',
    'enter_manually': 'Enter Manually',
    'pick_country_region_city': 'Pick country, region & city yourself',
    'your_location': 'Your Location',
    'country': 'Country',
    'state_region': 'State / Region',
    'city': 'City',
    'listing': 'Listing',
    'browse_listings_in': 'Browse listings in',
    'search_or_select_country': 'Search or select country',
    'search_or_select_state': 'Search or select state',
    'search_or_select_city': 'Search or select city',
    'continue_to_home': 'Continue to Home',
    'your_privacy_matters': 'Your Privacy Matters',
    'privacy_description':
        'We only use your location to show relevant properties nearby.',
    'press_back_to_exit': 'Press back again to exit',
    'location_detected': 'Location detected! Please verify.',
    'location_services_disabled': 'Location services are disabled',
    'location_permission_denied': 'Location permission denied',
    'location_permission_permanent': 'Location permission permanently denied',
    'could_not_detect_location':
        'Could not detect location. Please select manually.',
    'failed_load_location_data':
        'Failed to load location data. Check your connection.',
    'failed_load_states': 'Failed to load states',
    'failed_load_cities': 'Failed to load cities',
    'setting_up_location': 'Setting up your location…',
    'this_will_take_a_moment': 'This will only take a moment',
    'loading_location_data': 'Loading location data…',
    'this_may_take_a_moment': 'This may take a moment',
    'no_results_found': 'No results found',
    'select': 'Select',
    'search': 'Search',
    'or': 'OR',
    'detect': 'Detect',
    'confirm': 'Confirm',

    // ── Home Screen ───────────────────────────────────────────────────────
    'home': 'Home',
    'messages': 'Messages',
    'discover': 'Discover',
    'search_properties': 'Search properties…',
    'featured': 'Featured',
    'nearby': 'Nearby',
    'popular': 'Popular',
    'all_properties': 'All Properties',
    'see_all': 'See All',
    'for_sale': 'For Sale',
    'for_rent': 'For Rent',
    'price': 'Price',
    'bedrooms': 'Bedrooms',
    'bathrooms': 'Bathrooms',
    'area': 'Area',
    'location': 'Location',
    'description': 'Description',
    'contact_agent': 'Contact Agent',
    'save': 'Save',
    'share': 'Share',
    'filter': 'Filter',
    'sort_by': 'Sort By',
    'apply': 'Apply',
    'reset': 'Reset',
    'loading': 'Loading…',
    'no_properties_found': 'No properties found',
    'try_different_filters': 'Try different filters or a new location',

    // ── Profile / Settings ────────────────────────────────────────────────
    'profile': 'Profile',
    'settings': 'Settings',
    'language': 'Language',
    'change_location': 'Change Location',
    'notifications': 'Notifications',
    'logout': 'Logout',
    'saved_properties': 'Saved Properties',
    'my_listings': 'My Listings',
    'help': 'Help',
    'about': 'About',
    'version': 'Version',
    'terms_of_service': 'Terms of Service',
    'privacy_policy': 'Privacy Policy',

    // ── General / Errors ──────────────────────────────────────────────────
    'error': 'Error',
    'success': 'Success',
    'cancel': 'Cancel',
    'ok': 'OK',
    'yes': 'Yes',
    'no': 'No',
    'retry': 'Retry',
    'close': 'Close',
    'back': 'Back',
    'next': 'Next',
    'done': 'Done',
    'no_internet': 'No internet connection',
    'check_connection': 'Please check your connection and try again',
    'something_went_wrong': 'Something went wrong. Please try again.',

    'welcome_back': 'Welcome Back!',
    'sign_in_subtitle': 'Sign in to continue exploring rental opportunities',
    'signing_in': 'Signing you in...',
    'terms_agreement': 'By signing in, you agree to our Terms & Privacy Policy',
    'continue_with_google': 'Continue with Google',

    // Chat page
    'type_a_message': 'Type a message...',
    'start_conversation': 'Start the conversation',
    'say_hi_to': 'Say hi to',
    'chatting_about': 'Chatting about:',
    'replying_to_message': 'Replying to message',
    'uploading_image': 'Uploading image...',
    'failed_send_message': 'Failed to send message',
    'failed_load_messages': 'Failed to load messages',
    'message_unavailable': 'Message unavailable',
    'failed_open_chat': 'Failed to open chat',
    'invalid_chat_recipient': 'Choose another user to start a conversation',
    'failed_upload_image': 'Failed to upload image',
    'message_deleted': 'Message deleted',
    'failed_delete_message': 'Failed to delete message',
    'reply': 'Reply',
    'delete_message': 'Delete Message',
    'report_message': 'Report Message',
    'active_now': 'Active now',
    'typing': 'typing...',

    // Conversations list
    'messages_title': 'Messages',
    'search_conversations': 'Search conversations...',
    'no_conversations': 'No Conversations Yet',
    'start_from_listing': 'Start a conversation from a listing',
    'please_login': 'Please Login',
    'login_to_view_messages': 'You need to login to view messages',
    'something_went_wrong_load': 'Failed to load conversations',
    'yesterday': 'Yesterday',
    'just_now': 'Just now',

    // Favorites page
    'favorites': 'Favorites',
    'loading_favorites': 'Loading favorites...',
    'no_favorites_yet': 'No Favorites Yet',
    'no_favorites_desc': 'Start exploring and save your favorite listings here',
    'start_exploring': 'Start Exploring',
    'added_to_favorites': 'Added to favorites',
    'removed_from_favorites': 'Removed from favorites',
    'failed_load_favorites': 'Failed to load favorites',
    'failed_update_favorites': 'Failed to update favorites',

    // ═══════════════════════════════════════════════════════════════════
    // Everything below is new — added while wiring AppStrings.s() through
    // login, chat, conversations, favorites, the filter sheet, the home
    // header/nav/page and ListingCard. Grouped by the screen that uses
    // them. None of these duplicate a key above — where a screen needed
    // something already covered (error, terms_agreement, your_location,
    // cancel, ok, home, messages, profile, favorites, location_services_
    // disabled, location_permission_denied, etc.) the widget code reuses
    // the existing key instead of adding a new one.
    // ═══════════════════════════════════════════════════════════════════

    // ── Login page — error dialog ────────────────────────────────────────
    'authentication_error': 'Authentication Error',
    'welcome_user': 'Welcome',
    'guest_user': 'User',
    'failed_to_sign_in': 'Failed to sign in',
    'popup_blocked_message':
        'Popup was blocked. Please allow popups for this site and try again.',
    'network_error_message':
        'Network error. Please check your connection and try again.',
    'too_many_requests_message':
        'Too many attempts. Please wait a moment and try again.',
    'unauthorized_domain_message':
        'This domain is not authorized. Please add it to Firebase Console:\n\nAuthentication > Settings > Authorized domains',
    'operation_not_allowed_message':
        'Google sign-in is not enabled. Please enable it in Firebase Console.',
    'unexpected_error_message':
        'An unexpected error occurred. Please try again.',

    // ── Chat page ─────────────────────────────────────────────────────────
    'photo': 'Photo',

    // ── Conversations list ───────────────────────────────────────────────
    'block': 'Block',
    'report': 'Report',
    'block_feature_coming_soon': 'Block feature coming soon!',
    'report_feature_coming_soon': 'Report feature coming soon!',
    'delete_conversation': 'Delete Conversation',
    'delete_conversation_confirm':
        'Delete this conversation and its messages for both participants?',
    'conversation_deleted': 'Conversation deleted',
    'failed_delete_conversation': 'Failed to delete conversation',
    'deletion_incomplete':
        'Could not finish deleting. Retry deleting this conversation.',
    'new_conversation_feature_coming_soon':
        'New conversation feature coming soon!',
    'unknown_user': 'Unknown User',

    // ── Favorites page ───────────────────────────────────────────────────
    'no_title': 'No Title',
    'unknown_city': 'Unknown',
    'per_day_short': 'day',
    'per_month_short': 'mo',

    // ── Listing type labels — shared by FavoritesPage, ListingCard and
    //    HomePage's empty state (singular: "House" / "Car" / "Garage") ────
    'type_house': 'House',
    'type_car': 'Car',
    'type_garage': 'Garage',

    // ── Filter sheet — section headers ───────────────────────────────────
    'section_rental_period': 'Rental period',
    'section_price_range': 'Price range',
    'section_search_radius': 'Search radius',
    'section_bedrooms_min': 'Bedrooms (min)',
    'section_bathrooms_min': 'Bathrooms (min)',
    'section_property_type': 'Property type',
    'section_furnished': 'Furnished',
    'section_amenities': 'Amenities',
    'section_fuel_type': 'Fuel type',
    'section_transmission': 'Transmission',
    'section_category': 'Category',
    'section_minimum_year': 'Minimum year',
    'section_max_mileage': 'Max mileage (km)',
    'section_access_type': 'Access type',
    'section_features': 'Features',

    // ── Filter sheet — rental period + price ─────────────────────────────
    'period_all': 'All',
    'period_per_day': 'Per day',
    'period_per_month': 'Per month',
    'min_price': 'Min price',
    'max_price': 'Max price',
    'any': 'Any',

    // ── Filter sheet — house options ─────────────────────────────────────
    'property_apartment': 'Apartment',
    'property_house': 'House',
    'property_villa': 'Villa',
    'property_studio': 'Studio',
    'property_townhouse': 'Townhouse',
    'furnished_full': 'Fully Furnished',
    'furnished_partial': 'Partially Furnished',
    'furnished_none': 'Unfurnished',
    'amenity_ac': 'AC',
    'amenity_wifi': 'WiFi',
    'amenity_parking': 'Parking',
    'amenity_pool': 'Pool',
    'amenity_garden': 'Garden',
    'amenity_balcony': 'Balcony',
    'amenity_elevator': 'Elevator',
    'amenity_laundry': 'Laundry',
    'amenity_pet_friendly': 'Pet Friendly',

    // ── Filter sheet — car options ────────────────────────────────────────
    'fuel_petrol': 'Petrol',
    'fuel_diesel': 'Diesel',
    'fuel_electric': 'Electric',
    'fuel_hybrid': 'Hybrid',
    'transmission_manual': 'Manual',
    'transmission_automatic': 'Automatic',
    'car_sedan': 'Sedan',
    'car_suv': 'SUV',
    'car_compact': 'Compact',
    'car_luxury': 'Luxury',
    'car_sports': 'Sports',
    'car_van': 'Van',
    'car_truck': 'Truck',

    // ── Filter sheet — garage options ────────────────────────────────────
    'access_remote_control': 'Remote Control',
    'access_key': 'Key',
    'access_code': 'Code',
    'access_manual': 'Manual',
    'feature_covered': 'Covered',
    'feature_security_camera': 'Security Camera',
    'feature_electric_gate': 'Electric Gate',
    'feature_247_access': '24/7 Access',
    'feature_lighting': 'Lighting',
    'feature_ev_charging': 'EV Charging',

    // ── Filter sheet — radius filter ─────────────────────────────────────
    'could_not_get_location': 'Could not get location',
    'radius_filter_title': 'Radius filter',
    'radius_filter_subtitle_active': '{0} km around selected point',
    'radius_filter_subtitle_inactive': 'Filter listings by distance',
    'tap_map_hint': 'Tap map to move center  •  Pinch to zoom',
    'radius_min_label': '1 km',
    'radius_max_label': '200 km',

    // ── Filter sheet — header / footer ───────────────────────────────────
    'filters_title': 'Filters',
    'reset_all': 'Reset all',
    'show_all_results': 'Show all results',
    'apply_filters_label': 'Apply {0} filter',
    'apply_filters_label_plural': 'Apply {0} filters',

    // ── Bottom nav ────────────────────────────────────────────────────────
    'map': 'Map',

    // ── Home header (location pill + search) ─────────────────────────────
    'set_location': 'Set location',
    'where_to': 'WHERE TO?',
    'city_state_country_hint': 'City, state or country',
    'searching_ellipsis': 'Searching…',
    'no_locations_found': 'No locations found',
    'location_found_singular': '1 location found',
    'locations_found_plural': '{0} locations found',
    'try_city_name_or_region': 'Try a city name or region',
    'change_location_question': 'Change location?',
    'listings_will_refresh': 'Listings will refresh for the new area.',
    'change': 'Change',

    // ── ListingCard ───────────────────────────────────────────────────────
    'unknown_location': 'Unknown location',
    'time_just_now': 'Just now',
    'time_minutes_ago': '{0}m ago',
    'time_hours_ago': '{0}h ago',
    'time_days_ago': '{0}d ago',
    'time_weeks_ago': '{0}w ago',
    'time_months_ago': '{0}mo ago',
    'time_years_ago': '{0}y ago',
    'discount_extended_stay': 'Extended stay discount',
    'free_cancellation': 'Free cancellation',
    'new_label': 'New',

    // ── Home page ─────────────────────────────────────────────────────────
    'listings_updated': 'Listings updated',
    'failed_load_listings': 'Failed to load listings',
    'tab_houses': 'Houses',
    'tab_cars': 'Cars',
    'tab_garages': 'Garages',
    'map_button_label': 'Map',
    'results_for_query': 'Results for "{0}"',
    'listings_in_city': 'In {0}',
    'no_results_for_query': 'No results for "{0}"',
    'no_listings_in_city': 'No {0} in {1}',
    'try_different_location': 'Try a different city, state or country',
    'be_first_to_list': 'Be the first to list a {0}\nor explore nearby cities',
    'add_listing': 'Add Listing',
    'change_city': 'Change City',
    'roommate_wanted': 'Roommate Wanted',
    'online_payments_not_available':
        'Online payments are not available yet. Choose cash on arrival.',
    'booking_request_sent': 'Booking request sent!',
    'reauthentication_provider_not_supported':
        'Please sign in with your original account provider before deleting this account.',
    'wrong_password_try_again': 'Wrong password. Please try again.',
    'reauthentication_failed':
        'Could not verify your identity. Please try again.',
    'how_would_you_like_to_pay': 'How would you like to pay?',
    'cash_on_arrival': 'Cash on Arrival',
    'credit_debit_card': 'Credit / Debit Card',
    'paypal': 'PayPal',
    'apple_pay': 'Apple Pay',
    'google_pay': 'Google Pay',
    'cash': 'Cash',
    'card': 'Card',
    'pay_directly_to_owner': 'Pay directly to the owner on arrival',
    'cards_secured_by_stripe': 'Visa, Mastercard, Amex — secured by Stripe',
    'fast_paypal_checkout': 'Fast checkout with your PayPal account',
    'one_tap_apple_pay': 'One-tap payment with Face ID or Touch ID',
    'one_tap_google_pay': 'One-tap payment with Google Pay',
    'cash_payment_note':
        'No online payment required. Coordinate with the owner directly and pay on arrival.',
    'card_payment_note':
        'You will be redirected to a secure Stripe checkout page. All major cards accepted. Returns here automatically.',
    'paypal_payment_note':
        'You will be redirected to PayPal to approve the payment. Returns to the app once confirmed.',
    'apple_pay_note':
        'You will complete the payment using Face ID or Touch ID without leaving the app.',
    'google_pay_note':
        'You will complete the payment via Google Pay without leaving the app.',
    'payment_pending': 'Pending',
    'payment_completed': 'Completed',
    'payment_failed': 'Failed',
    'payment_refunded': 'Refunded',
    'ui_dashboard_renter': 'RENTER DASHBOARD',
    'ui_dashboard_owner': 'OWNER CONTROL',
    'ui_my_bookings': 'My Bookings',
    'ui_monthly': 'Monthly',
    'ui_daily': 'Daily',
    'ui_less': 'Less',
    'ui_details': 'Details',
    'ui_no_tab_bookings': 'No {0} bookings',
    'ui_booking_requests_will_appear': 'Booking requests will appear here.',
    'ui_no_tab_bookings_at_moment': 'No {0} bookings at the moment.',
    'ui_cover': 'Cover',
    'ui_photo_number': 'Photo {0}',
    'ui_step_of': 'Step {0} of {1}',
    'ui_photo_uploading': '1 photo uploading',
    'ui_photos_uploading': '{0} photos uploading',
    'ui_location_confirmed': 'Location confirmed',
    'ui_unknown_city': 'Unknown city',
    'ui_listed_ago': 'Listed {0}',
    'ui_payment_method_not_configured':
        'Online payments are temporarily unavailable.',
    'ui_issued_on': 'Issued: {0}',
    'ui_generated_on': 'Generated on {0}',
    'ui_page_of': 'Page {0} of {1}',
    'ui_signature_date': 'Signature / Date: {0}',
    'ui_booking_request_heading': 'Request sent',
    'ui_one_booking': '1 booking',
    'ui_bookings_count': '{0} bookings',

    // ── Centralized UI text migrated from widgets ─────────────────────────
    "0": "{0}",
    "loading_listings": "Loading listings…",
    "cartodb": "© CartoDB",
    "filtered": "Filtered",
    "0_1": "{0}{1}",
    "view_full_details": "View Full Details",
    "search_city_state_or_country": "Search city, state or country…",
    "report_listing": "Report Listing",
    "rental_price": "Rental price",
    "available_now": "Available now",
    "from_0": "From {0}",
    "open_maps": "Open Maps",
    "tap_to_open_in_google_maps": "Tap to open in Google Maps",
    "delete_listing": "Delete listing?",
    "this_action_cannot_be_undone": "This action cannot be undone.",
    "delete": "Delete",
    "statistics": "Statistics",
    "engagement_rate": "Engagement rate",
    "additional_details_optional": "Additional details (optional)",
    "updating_listing": "Updating listing…",
    "discard_changes": "Discard changes?",
    "your_changes_will_not_be_saved": "Your changes will not be saved.",
    "keep_editing": "Keep editing",
    "discard": "Discard",
    "edit_0": "Edit {0}",
    "looking_for_a_roommate": "Looking for a roommate?",
    "fixed": "Fixed",
    "location_cannot_be_changed_after_creation":
        "Location cannot be changed after creation.",
    "first_photo_is_the_cover_hold_drag_to_reor":
        "First photo is the cover. Hold & drag to reorder.",
    "saving_your_changes": "Saving your changes…",
    "please_wait_a_moment": "Please wait a moment.",
    "optional": "Optional",
    "uploading_photos": "Uploading photos…",
    "discard_listing": "Discard listing?",
    "you_have_unsaved_changes_leave_without_sav":
        "You have unsaved changes. Leave without saving?",
    "add_0": "Add {0}",
    "creating_your_listing": "Creating your listing…",
    "publishing_to_0": "Publishing to {0}",
    "tell_renters_who_already_lives_there_and_w":
        "Tell renters who already lives there and who you're looking for.",
    "current_occupants": "Current occupants",
    "photos": "Photos",
    "first_photo_will_be_the_cover_hold_drag_to":
        "First photo will be the cover. Hold & drag to reorder.",
    "tap_to_open_map_your_gps_is_detected_autom":
        "Tap to open map — your GPS is detected automatically.",
    "tap_to_pick_location_on_map": "Tap to pick location on map",
    "your_gps_is_detected_automatically": "Your GPS is detected automatically",
    "tap_to_adjust_location": "Tap to adjust location",
    "pick_your_location": "Pick your location",
    "finding_your_location": "Finding your location…",
    "this_only_takes_a_moment": "This only takes a moment",
    "looking_up_address": "Looking up address…",
    "selected_address": "Selected address",
    "confirm_this_location": "Confirm this location",
    "your_city": "Your city",
    "city_is_set_from_your_profile_and_cannot_b":
        "City is set from your profile and cannot be changed here.",
    "20_123_456": "20 123 456",
    "search_currency": "Search currency…",
    "0_1aa6c6c": "{0}:",
    "error_0": "Error: {0}",
    "bookings": "Bookings",
    "see_all_2941c5c": "See all",
    "no_bookings_yet": "No bookings yet",
    "booking_requests_will_appear_here": "Booking requests will appear here",
    "booking_confirmed": "Booking confirmed!",
    "your_request_was_sent_nthe_owner_will_revi":
        "Your request was sent!\\nThe owner will review it and you'll ",
    "tap_a_month_to_select_it": "Tap a month to select it",
    "taken": "Taken",
    "book_this_listing": "Book this listing",
    "you_ll_choose_your_payment_method_card_pay":
        "You'll choose your payment method (card, PayPal, Apple Pay, ",
    "your_request_is_pending_until_the_owner_ap":
        "Your request is pending until the owner approves it. ",
    "e_g_i_ll_arrive_around_3_pm_any_parking_ne":
        "e.g. I'll arrive around 3 pm, any parking nearby?",
    "failed_0": "Failed: {0}",
    "roommate_wanted_e00137f": "Roommate wanted",
    "looking_for": "Looking for: ",
    "no_photos": "No photos",
    "swipe_to_browse_pinch_to_zoom": "Swipe to browse  •  Pinch to zoom",
    "similar_in_0": "Similar in {0}",
    "0_bb78e19": "/{0}",
    "help_support": "Help & Support",
    "we_re_here_to_help_you_24_7": "We're here to help you 24/7",
    "try_different_keywords_or_contact_us_direc":
        "Try different keywords or contact us directly.",
    "send_feedback": "Send Feedback",
    "report_a_bug_or_suggest_an_improvement":
        "Report a bug or suggest an improvement",
    "submit_feedback": "Submit Feedback",
    "bug_report": "Bug Report",
    "suggestion": "Suggestion",
    "other": "Other",
    "feedback_sign_in_required": "Sign in to send feedback.",
    "feedback_submitted": "Feedback submitted. Thank you!",
    "feedback_message_required": "Please describe your issue or suggestion.",
    "feedback_submit_failed": "Could not submit feedback. Please try again.",
    "push_permission_update_failed":
        "Could not update notification permission. Check your device settings.",
    "password_reset_email_sent": "Password reset link sent to your email.",
    "password_reset_email_missing":
        "This account does not have an email address.",
    "password_reset_failed":
        "Could not send the password reset email. Please try again.",
    "settings_load_failed": "Could not load your settings.",
    "settings_save_failed": "Could not save your settings.",
    "search_faqs": "Search FAQs…",
    "describe_your_issue_or_suggestion": "Describe your issue or suggestion…",
    "sign_out": "Sign Out?",
    "you_ll_need_to_sign_in_again_to_access_you":
        "You ll need to sign in again to access your account.",
    "rental_app": "Rental App",
    "version_1_0_0": "Version 1.0.0",
    "your_trusted_platform_for_finding_nand_lis":
        "Your trusted platform for finding\\nand listing rentals.",
    "got_it": "Got it",
    "no_listings_yet": "No listings yet",
    "create_your_first_listing_to_start_renting":
        "Create your first listing to start renting",
    "my_profile": "My Profile",
    "0_new": "{0} new",
    "loading_your_profile": "Loading your profile…",
    "quick_actions": "Quick Actions",
    "view_all": "View all",
    "confirm_identity": "Confirm Identity",
    "for_security_please_enter_your_password_to":
        "For security, please enter your password to delete your account.",
    "app_display_language": "App display language",
    "danger_zone": "Danger Zone",
    "select_language": "Select Language",
    "translated_once_then_cached_on_device":
        "Translated once, then cached on device",
    "no_language_found": "No language found",
    "select_0": "Select {0}",
    "delete_account": "Delete Account?",
    "this_will_permanently_delete_your_account_":
        "Your account and listings will be deleted. Bookings and signed contracts will be kept as rental records for the other party.",
    "customize_your_experience": "Customize your experience",
    "password": "Password",
    "search_language": "Search language…",
    "text": "✓  ",
    "this_contract_was_digitally_accepted_by_bo":
        "This contract was digitally accepted by both parties ",
    "rental_agreement": "RENTAL AGREEMENT",
    "contract_0": "Contract #{0}",
    "rental_platform_confidential": "Rental Platform — Confidential",
    "text_056d08f": ":  ",
    "payment_method": "Payment Method",
    "complete_the_payment_in_the_browser_or_app":
        "Complete the payment in the browser or app.\\n",
    "cancel_payment": "Cancel payment",
    "total_to_pay": "Total to pay",
    "0_0731765": "{0}: ",
    "hizi": "HIZI",
    "splash_rentals_reimagined": "Rentals, reimagined",
    "splash_unlock_next_move": "Unlock your next move.",
    "properties_and_vehicles_near_you": "Properties and vehicles near you",
    "language_detected": "Language Detected",
    "keep_english": "Keep English",
    "you_can_always_change_this_in_settings":
        "You can always change this in Settings",

    // ── Complete phrases from adjacent Dart string literals ───────────────
    "your_request_was_sent_nthe_owner_will_revi_6e38415":
        "Your request was sent!\\nThe owner will review it and you'll be notified when it's accepted.",
    "you_ll_choose_your_payment_method_card_pay_4af18a2":
        "You'll choose your payment method (card, PayPal, Apple Pay, Google Pay, or cash on arrival) on the next step.",
    "your_request_is_pending_until_the_owner_ap_cb7bab8":
        "Your request is pending until the owner approves it. You'll get a push notification when they respond.",
    "this_contract_was_digitally_accepted_by_bo_a28757c":
        "This contract was digitally accepted by both parties through the rental platform on {0}.",
    "complete_the_payment_in_the_browser_or_app_36f90d8":
        "Complete the payment in the browser or app.\\nThis screen will update automatically.",

    // ── Additional widget text and named labels ───────────────────────────
    "0_2774362": " /{0}",
    "total_views": "Total views",
    "times_saved": "Times saved",
    "listing_title": "Listing Title",
    "e_g_cozy_2br_apartment_in_city_center":
        "e.g., Cozy 2BR Apartment in City Center",
    "describe_what_makes_your_listing_special":
        "Describe what makes your listing special…",
    "e_g_rue_ibn_khaldoun": "e.g. Rue Ibn Khaldoun",
    "pricing": "Pricing",
    "0_b6589fc": "0",
    "contact": "Contact",
    "property_type": "Property Type",
    "e_g_2": "e.g. 2",
    "e_g_1": "e.g. 1",
    "area_m": "Area (m²)",
    "e_g_90": "e.g. 90",
    "floor": "Floor",
    "e_g_3": "e.g. 3",
    "furnished_status": "Furnished Status",
    "utilities_included": "Utilities Included",
    "males": "Males",
    "females": "Females",
    "preferred_roommate": "Preferred Roommate",
    "make_model": "Make & Model",
    "e_g_toyota_camry": "e.g., Toyota Camry",
    "year": "Year",
    "2024": "2024",
    "mileage_km": "Mileage (km)",
    "color": "Color",
    "seats": "Seats",
    "5": "5",
    "fuel_type": "Fuel Type",
    "size": "Size",
    "e_g_20x10_ft": "e.g. 20x10 ft",
    "capacity_cars": "Capacity (cars)",
    "1": "1",
    "access_type": "Access Type",
    "available_utilities": "Available Utilities",
    "available_now_4888f75": "Available Now",
    "from_date": "From Date",
    "total": "TOTAL",
    "pending": "PENDING",
    "confirmed": "CONFIRMED",
    "quick_contact": "Quick contact",
    "cancel_request": "Cancel Request",
    "confirm_pay": "Confirm & Pay",
    "view_contract": "View Contract",
    "owner": "Owner",
    "email": "Email",
    "phone": "Phone",
    "message": "Message",
    "payment": "Payment",
    "booking_id": "Booking ID",
    "submitted": "Submitted",
    "call": "Call",
    "decline": "Decline",
    "new_booking_request": "📅 New Booking Request",
    "request_sent": "✅ Request Sent",
    "your_contract_is_ready": "📄 Your contract is ready",
    "contract_generated": "📄 Contract generated",
    "selected": "Selected",
    "in_range": "In range",
    "unavailable": "Unavailable",
    "edit": "Edit",
    "stats": "Stats",
    "whatsapp": "WhatsApp",
    "street": "Street",
    "make_model_3178d9b": "Make & model",
    "mileage": "Mileage",
    "fuel": "Fuel",
    "pickup_address": "Pickup address",
    "capacity": "Capacity",
    "access": "Access",
    "total_b25928c": "Total",
    "contact_us": "Contact Us",
    "live_chat": "Live Chat",
    "website": "Website",
    "frequently_asked": "Frequently Asked",
    "feedback": "Feedback",
    "edit_profile": "Edit Profile",
    "update_your_personal_information": "Update your personal information",
    "full_name": "Full Name",
    "enter_your_name": "Enter your name",
    "phone_number": "Phone Number",
    "1_555_000_0000": "+1 (555) 000-0000",
    "listing_requests": "Listing Requests",
    "tap_a_listing_to_manage_its_bookings":
        "Tap a listing to manage its bookings",
    "my_bookings": "My Bookings",
    "bookings_you_made_on_other_listings":
        "Bookings you made on other listings",
    "get_help_and_contact_support": "Get help and contact support",
    "app_version_and_information": "App version and information",
    "sign_out_61fd08f": "Sign Out",
    "sign_out_of_your_account": "Sign out of your account",
    "listings": "Listings",
    "total_views_d7f83b7": "Total Views",
    "translating_your_app_one_moment": "Translating your app, one moment…",
    "this_may_take_a_few_seconds": "This may take a few seconds.",
    "push_notifications": "Push Notifications",
    "alerts_on_your_device": "Manage push permission on this device",
    "email_notifications": "Email Notifications",
    "updates_to_your_inbox": "Updates to your inbox",
    "new_listing_alerts": "New Listing Alerts",
    "when_a_new_listing_matches": "When a new listing matches",
    "message_alerts": "Message Alerts",
    "when_someone_messages_you": "When someone messages you",
    "appearance": "Appearance",
    "privacy": "Privacy",
    "show_phone_number": "Show Phone Number",
    "visible_on_your_listings": "Visible on your listings",
    "show_email": "Show Email",
    "visible_on_your_profile": "Visible on your profile",
    "save_search_history": "Save Search History",
    "for_faster_future_searches": "For faster future searches",
    "preferences": "Preferences",
    "currency": "Currency",
    "distance_unit": "Distance Unit",
    "account": "Account",
    "change_password": "Change Password",
    "send_a_reset_link_to_your_email": "Send a reset link to your email",
    "export_my_data": "Export My Data",
    "copy_your_data_to_clipboard": "Copy your data to clipboard",
    "delete_account_ee1b9a9": "Delete Account",
    "permanently_removes_all_your_data":
        "Deletes your account and listings; keeps rental records",
    "search_0": "Search {0}…",
    "0_e397a3d": "{0}  ",
    "payment_confirmed": "💰 Payment Confirmed",
    "payment_successful": "✅ Payment Successful",
    "payment_received": "💳 Payment Received",
    "you_appear_to_be_in": "You appear to be in ",
    "nwould_you_like_to_switch_the_app_to":
        ".\nWould you like to switch the app to ",
    "text_5bab61e": "?",
    "original_message_placeholder": "Original message",
  };

  // ── Runtime translated strings (populated by TranslationService) ──────────
  static Map<String, String> _translated = {};

  /// Call this once after TranslationService loads translations.
  static void setTranslations(Map<String, String> translations) {
    _translated = Map.unmodifiable(translations);
  }

  /// Get a translated string by key. Falls back to English default.
  static String get(String key) => _translated[key] ?? defaults[key] ?? key;

  /// Shorthand — use like: AppStrings.s('home')
  static String s(String key) => get(key);
}

