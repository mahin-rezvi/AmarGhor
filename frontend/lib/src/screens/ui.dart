import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../api.dart';
import '../providers.dart';

const brandGreen = Color(0xff1d6a52);
const brandInk = Color(0xff183a32);
const brandCanvas = Color(0xfff7f8f5);
const brandMuted = Color(0xff66766f);
const brandLine = Color(0xffe2e8e3);
final numberFormat = NumberFormat('#,##0');

String bdt(num value) => '৳${numberFormat.format(value)}';
String humanDate(DateTime? value) => value == null
    ? 'Not specified'
    : DateFormat.yMMMd().format(value.toLocal());
AppLocalizations tr(BuildContext context) => AppLocalizations.of(context)!;

const _banglaUiText = <String, String>{
  'Browse companies': 'কোম্পানি দেখুন',
  'Companies': 'কোম্পানি',
  'Company details': 'কোম্পানির তথ্য',
  'Company details could not be loaded.': 'কোম্পানির তথ্য লোড করা যায়নি।',
  'Could not open this contact link.': 'যোগাযোগের লিংকটি খোলা যায়নি।',
  'Available homes': 'উপলভ্য বাসা',
  'Explore local agencies and their homes.':
      'স্থানীয় এজেন্সি ও তাদের বাসা দেখুন।',
  'Find a real estate company': 'রিয়েল এস্টেট কোম্পানি খুঁজুন',
  'companies': 'কোম্পানি',
  'homes': 'বাসা',
  'No companies match your search.': 'আপনার খোঁজের সঙ্গে কোনো কোম্পানি মেলেনি।',
  'Search by company, city or area': 'কোম্পানি, শহর বা এলাকা দিয়ে খুঁজুন',
  'Service areas': 'সেবার এলাকা',
  'This company has no available homes right now.':
      'এই কোম্পানির বর্তমানে কোনো উপলভ্য বাসা নেই।',
  'Website': 'ওয়েবসাইট',
  "Made for renting in Bangladesh": "বাংলাদেশে বাসা ভাড়ার জন্য তৈরি",
  "Property owner": "বাড়ির মালিক",
  "A place to call home": "আপনার নিজের ঘর",
  "Reviewed homes": "যাচাইকৃত বাসা",
  "Active listings": "সক্রিয় বিজ্ঞাপন",
  "Active role: {role}": "বর্তমান ভূমিকা: {role}",
  "Add photos ({count}/30)": "ছবি যোগ করুন ({count}/৩০)",
  "Advance payment": "অগ্রিম ভাড়া",
  "All listings • {count}": "সব বিজ্ঞাপন • {count}",
  "Available by date": "যে তারিখ থেকে পাওয়া যাবে",
  "Available by {date}": "{date} থেকে পাওয়া যাবে",
  "Available from {date}": "{date} থেকে পাওয়া যাবে",
  "Balcony": "বারান্দা",
  "Balconies": "বারান্দা",
  "Bachelor": "ব্যাচেলর",
  "Bathrooms": "বাথরুম",
  "Bedrooms*": "শোবার ঘর*",
  "City": "শহর",
  "Cylinder gas": "সিলিন্ডার গ্যাস",
  "Division": "বিভাগ",
  "District": "জেলা",
  "Electricity": "বিদ্যুৎ",
  "Electricity (optional)": "বিদ্যুৎ (ঐচ্ছিক)",
  "Family": "পরিবার",
  "Feature listing": "বিজ্ঞাপনটি বিশেষ করুন",
  "Floor {floor}": "তলা {floor}",
  "Floor area (sq ft)*": "আয়তন (বর্গফুট)*",
  "Floor not specified": "তলা উল্লেখ নেই",
  "Floor number": "তলা নম্বর",
  "Furnished": "আসবাবসহ",
  "Gas": "গ্যাস",
  "Gas (optional)": "গ্যাস (ঐচ্ছিক)",
  "Generator": "জেনারেটর",
  "Highest price": "সর্বোচ্চ ভাড়া",
  "Independent House": "স্বতন্ত্র বাড়ি",
  "Keyword": "শব্দ",
  "Latitude (optional)": "অক্ষাংশ (ঐচ্ছিক)",
  "Lift": "লিফট",
  "Listing title": "বিজ্ঞাপনের শিরোনাম",
  "Longitude (optional)": "দ্রাঘিমাংশ (ঐচ্ছিক)",
  "Lowest price": "সর্বনিম্ন ভাড়া",
  "Maximum bedrooms": "সর্বোচ্চ শোবার ঘর",
  "Max bedrooms": "সর্বোচ্চ শোবার ঘর",
  "Max rent": "সর্বোচ্চ ভাড়া",
  "Max sq ft": "সর্বোচ্চ বর্গফুট",
  "Min bedrooms": "সর্বনিম্ন শোবার ঘর",
  "Min rent": "সর্বনিম্ন ভাড়া",
  "Min rent (৳)": "সর্বনিম্ন ভাড়া (৳)",
  "Min sq ft": "সর্বনিম্ন বর্গফুট",
  "Monthly rent range: {low}–{high}": "মাসিক ভাড়ার সীমা: {low}–{high}",
  "Monthly rent*": "মাসিক ভাড়া*",
  "Monthly service charge": "মাসিক সার্ভিস চার্জ",
  "Most relevant": "সবচেয়ে প্রাসঙ্গিক",
  "Most viewed": "সবচেয়ে বেশি দেখা",
  "Neighbourhood": "পাড়া",
  "Newest first": "নতুন আগে",
  "Other charges": "অন্যান্য খরচ",
  "Parking": "গাড়ি রাখার স্থান",
  "Pending review": "পর্যালোচনাধীন",
  "Pipeline gas": "পাইপলাইনের গ্যাস",
  "Property contact": "সম্পত্তির যোগাযোগ",
  "Public area only": "শুধু এলাকার তথ্য",
  "Public address (optional)": "সবার জন্য ঠিকানা (ঐচ্ছিক)",
  "Room": "রুম",
  "Security": "নিরাপত্তা",
  "Security deposit": "জামানত",
  "Security deposit (optional)": "জামানত (ঐচ্ছিক)",
  "Semi-furnished": "আংশিক আসবাবসহ",
  "Shared Room": "শেয়ারড রুম",
  "Studio": "স্টুডিও",
  "Sublet": "সাবলেট",
  "Tell renters about your place": "ভাড়াটেদের আপনার বাসার কথা জানান",
  "Thana / Upazila": "থানা / উপজেলা",
  "Thana": "থানা",
  "Unfurnished": "আসবাব ছাড়া",
  "Water": "পানি",
  "Water (optional)": "পানি (ঐচ্ছিক)",
  "sqft": "বর্গফুট",
  "Map preview": "মানচিত্রের পূর্বরূপ",
  "Update property details": "সম্পত্তির তথ্য হালনাগাদ করুন",
  "Property information": "সম্পত্তির তথ্য",
  "Location": "ঠিকানা",
  "Rent and separate charges (BDT)": "ভাড়া ও আলাদা খরচ (টাকা)",
  "Home details": "বাসার বিস্তারিত",
  "Availability and photos": "প্রাপ্যতা ও ছবি",
  "Full description": "সম্পূর্ণ বিবরণ",
  "Title": "শিরোনাম",
  "Choose available date": "পাওয়া যাওয়ার তারিখ বাছুন",
  "Submit for review": "পর্যালোচনার জন্য জমা দিন",
  "Saving listing…": "বিজ্ঞাপন সংরক্ষণ হচ্ছে…",
  "Bathrooms*": "বাথরুম*",
  "Water availability": "পানির প্রাপ্যতা",
  "Furnishing": "আসবাবপত্র",
  "Property views": "বিজ্ঞাপন দেখা হয়েছে",
  "There are no listings waiting for moderation.":
      "পর্যালোচনার জন্য কোনো বিজ্ঞাপন অপেক্ষা করছে না।",
  "No listings have been submitted.": "কোনো বিজ্ঞাপন জমা পড়েনি।",
  "There are no reports waiting for review.":
      "পর্যালোচনার জন্য কোনো প্রতিবেদন নেই।",
  "Could not load search results.": "খোঁজার ফলাফল আনা যায়নি।",
  "Could not load listings.": "বিজ্ঞাপন আনা যায়নি।",
  "Your listings could not load.": "আপনার বিজ্ঞাপন আনা যায়নি।",
  "Messages could not load.": "বার্তা আনা যায়নি.",
  "Saved homes could not load.": "সংরক্ষিত বাসা আনা যায়নি।",
  "Visit requests could not load.": "বাসা দেখার অনুরোধ আনা যায়নি।",
  "Admin data could not load.": "অ্যাডমিন তথ্য আনা যায়নি।",
  "Start a conversation from a property page to contact its owner.":
      "মালিকের সঙ্গে যোগাযোগ করতে বাসার পাতা থেকে কথোপকথন শুরু করুন।",
  "Live updates are unavailable. You can still send messages.":
      "সরাসরি হালনাগাদ পাওয়া যাচ্ছে না। আপনি বার্তা পাঠাতে পারবেন।",
  "Live connection closed. Pull down to refresh messages.":
      "সরাসরি সংযোগ বন্ধ হয়েছে। বার্তা হালনাগাদ করতে নিচে টানুন।",
  "Live connection is unavailable. Messages still work over the API.":
      "সরাসরি সংযোগ নেই, তবে API দিয়ে বার্তা পাঠানো যাবে।",
  "Conversation could not load.": "কথোপকথন আনা যায়নি।",
  "Visit requests you make or receive will appear here.":
      "আপনার পাঠানো বা পাওয়া বাসা দেখার অনুরোধ এখানে দেখা যাবে।",
  "This home is not available right now.": "এই বাসাটি এখন পাওয়া যাচ্ছে না।",
  "Identity verified": "পরিচয় যাচাই করা হয়েছে",
  "Account ID: {id}": "অ্যাকাউন্ট আইডি: {id}",
  "Listing #{id} • {role} account": "বিজ্ঞাপন #{id} • {role} অ্যাকাউন্ট",
  "Phone verified": "ফোন নম্বর যাচাই করা হয়েছে",
  "Use a one-time code sent to your phone":
      "ফোনে পাঠানো একবার ব্যবহারযোগ্য কোড দিন",
  "Welcome back": "আবার স্বাগতম",
  "We will send a code to {phone}.": "{phone} নম্বরে একটি কোড পাঠানো হবে।",
  "Expires {date}": "মেয়াদ শেষ হবে {date}",
  "This device": "এই ডিভাইস",
  "Development OTP: {code}": "ডেভেলপমেন্ট OTP: {code}",
  "Review your listings and visit requests":
      "আপনার বিজ্ঞাপন ও বাসা দেখার অনুরোধ দেখুন",
  "Review listings, accounts and reports":
      "বিজ্ঞাপন, অ্যাকাউন্ট ও প্রতিবেদন পর্যালোচনা করুন",
  "Talk with property owners and renters":
      "বাড়ির মালিক ও ভাড়াটেদের সঙ্গে কথা বলুন",
  "Visit requests you made or received":
      "আপনার পাঠানো বা পাওয়া বাসা দেখার অনুরোধ",
  "Set the areas and rent range you prefer":
      "আপনার পছন্দের এলাকা ও ভাড়ার সীমা দিন",
  "Manage listings when an owner authorizes you":
      "মালিক অনুমতি দিলে বিজ্ঞাপন পরিচালনা করুন",
  "Ask the agent for the account ID shown in their profile.":
      "এজেন্টকে তার প্রোফাইলে দেখানো অ্যাকাউন্ট আইডি জিজ্ঞেস করুন।",
  "Remove featured": "বিশেষ বিজ্ঞাপন থেকে সরান",
  "No listings are available yet.": "এখনো কোনো বিজ্ঞাপন নেই।",
  "Could not sign in. Check your details and try again.":
      "প্রবেশ করা যায়নি। তথ্য যাচাই করে আবার চেষ্টা করুন।",
  "Avatar upload failed.": "প্রোফাইল ছবি আপলোড করা যায়নি।",
  "Not specified": "উল্লেখ নেই",
  "Floor area (sq ft)": "আয়তন (বর্গফুট)",
  "Available from a selected date": "নির্বাচিত তারিখ থেকে পাওয়া যাবে",
  "Filter": "ফিল্টার",
  "No listings are available.": "কোনো বিজ্ঞাপন পাওয়া যায়নি।",
  "Cannot reach AmarGhor. Check the API address and your connection.":
      "AmarGhor-এ সংযোগ করা যাচ্ছে না। API ঠিকানা ও ইন্টারনেট সংযোগ দেখুন।",
  "Something went wrong. Please try again.":
      "কিছু সমস্যা হয়েছে। আবার চেষ্টা করুন।",
  'A clearer way to find a home.': 'নিজের পছন্দের বাসা খুঁজুন আরও সহজে।',
  'A listing can include at most 30 images.':
      'একটি বিজ্ঞাপনে সর্বোচ্চ ৩০টি ছবি যোগ করা যাবে।',
  'Add a Google Maps API key to show the interactive map.':
      'ইন্টার‌্যাকটিভ মানচিত্র দেখাতে Google Maps API key যোগ করুন।',
  'Tap the map or drag the pin to mark the property location.':
      'সম্পত্তির অবস্থান চিহ্নিত করতে মানচিত্রে চাপ দিন অথবা পিন টানুন।',
  'No homes in these results have a map location yet.':
      'এই ফলাফলের কোনো বাসার মানচিত্রের অবস্থান এখনো নেই।',
  'Show list': 'তালিকা দেখুন',
  'Show map': 'মানচিত্র দেখুন',
  'View': 'দেখুন',
  'Google sign-in is not configured for this app.':
      'এই অ্যাপে Google সাইন-ইন সেটআপ করা হয়নি।',
  'Continue with Google': 'Google দিয়ে চালিয়ে যান',
  'Or continue with Google': 'অথবা Google দিয়ে চালিয়ে যান',
  'This is a new account. Enter a Bangladesh mobile number to continue.':
      'এটি নতুন অ্যাকাউন্ট। চালিয়ে যেতে বাংলাদেশের মোবাইল নম্বর দিন।',
  'Add landlord role': 'বাড়িওয়ালার ভূমিকা যোগ করুন',
  'Add property agent role': 'সম্পত্তির এজেন্টের ভূমিকা যোগ করুন',
  'Add a landlord or agent role to publish and manage rental listings.':
      'ভাড়ার বিজ্ঞাপন প্রকাশ ও পরিচালনার জন্য বাড়িওয়ালা বা এজেন্টের ভূমিকা যোগ করুন।',
  'Add agent': 'এজেন্ট যোগ করুন',
  'Admin dashboard': 'অ্যাডমিন ড্যাশবোর্ড',
  'Administrator access is required.':
      'এই পাতার জন্য অ্যাডমিন অনুমতি প্রয়োজন।',
  'Agent access has been granted.': 'এজেন্টকে অনুমতি দেওয়া হয়েছে।',
  'Agent account ID': 'এজেন্ট অ্যাকাউন্ট আইডি',
  'All listings': 'সব বিজ্ঞাপন',
  'Approve & verify': 'অনুমোদন ও যাচাই করুন',
  'Approve and verify': 'অনুমোদন ও যাচাই করুন',
  'Available': 'পাওয়া যাবে',
  'Authorize': 'অনুমতি দিন',
  'Authorize a property agent': 'সম্পত্তির এজেন্টকে অনুমতি দিন',
  'Available now': 'এখনই পাওয়া যাবে',
  'Browse reviewed listings, see costs separately, and contact property owners directly.':
      'যাচাই করা বিজ্ঞাপন দেখুন, খরচ আলাদাভাবে তুলনা করুন এবং সরাসরি মালিকের সঙ্গে যোগাযোগ করুন।',
  'Cancel': 'বাতিল',
  'Cancel request': 'অনুরোধ বাতিল করুন',
  'Change password': 'পাসওয়ার্ড পরিবর্তন',
  'Clear details. Separate costs. A simpler way to rent in Bangladesh.':
      'পরিষ্কার তথ্য, আলাদা খরচ—বাংলাদেশে বাসা ভাড়ার সহজ উপায়।',
  'Close': 'বন্ধ করুন',
  'Close listing': 'বিজ্ঞাপন বন্ধ করুন',
  'Close this listing?': 'এই বিজ্ঞাপনটি বন্ধ করবেন?',
  'Confirm': 'নিশ্চিত করুন',
  'Decline': 'প্রত্যাখ্যান করুন',
  'Disable account': 'অ্যাকাউন্ট বন্ধ করুন',
  'Dismiss': 'বাদ দিন',
  'Done': 'সম্পন্ন',
  'Edit': 'সম্পাদনা',
  'Edit profile': 'প্রোফাইল সম্পাদনা',
  'Email': 'ইমেইল',
  'Email (optional)': 'ইমেইল (ঐচ্ছিক)',
  'Explain what needs to change': 'কী পরিবর্তন করা দরকার তা লিখুন',
  'Fake listing': 'ভুয়া বিজ্ঞাপন',
  'Featured': 'বিশেষ বিজ্ঞাপন',
  'Find a home that fits your life.': 'আপনার জীবনের সঙ্গে মানানসই বাসা খুঁজুন।',
  'Forgot password?': 'পাসওয়ার্ড ভুলে গেছেন?',
  'Help AmarGhor recommend better matches.':
      'আরও উপযুক্ত বাসার পরামর্শ দিতে AmarGhor-কে সাহায্য করুন।',
  'Homes you saved': 'আপনার সংরক্ষিত বাসা',
  'Incorrect information': 'ভুল তথ্য',
  'It will be removed from public search, but its records will remain in your account.':
      'এটি সবার খোঁজার ফলাফল থেকে সরানো হবে, তবে আপনার অ্যাকাউন্টে রেকর্ড থাকবে।',
  'Keep listing': 'বিজ্ঞাপন চালু রাখুন',
  'Load more listings': 'আরও বিজ্ঞাপন দেখুন',
  'Listings awaiting review': 'পর্যালোচনার অপেক্ষায় থাকা বিজ্ঞাপন',
  'Manage account roles': 'অ্যাকাউন্টের ভূমিকা পরিচালনা',
  'Minimum rent (৳)': 'সর্বনিম্ন ভাড়া (৳)',
  'Maximum rent (৳)': 'সর্বোচ্চ ভাড়া (৳)',
  'Minimum bedrooms': 'শোবার ঘরের সর্বনিম্ন সংখ্যা',
  'Preferred area': 'পছন্দের এলাকা',
  'Preferred city': 'পছন্দের শহর',
  'Create a rental advertisement': 'ভাড়ার বিজ্ঞাপন তৈরি করুন',
  'Listing and account updates': 'বিজ্ঞাপন ও অ্যাকাউন্টের হালনাগাদ',
  'Name and email': 'নাম ও ইমেইল',
  'Secure your account': 'আপনার অ্যাকাউন্ট সুরক্ষিত রাখুন',
  'Review and revoke devices': 'ডিভাইস পর্যালোচনা ও লগআউট করুন',
  'Publish homes on your account': 'আপনার অ্যাকাউন্টে বাসার বিজ্ঞাপন দিন',
  'Mark all read': 'সব পড়া হয়েছে হিসেবে চিহ্নিত করুন',
  'Mark complete': 'সম্পন্ন হিসেবে চিহ্নিত করুন',
  'New and edited listings are reviewed before renters see the updated details.':
      'নতুন ও সম্পাদিত বিজ্ঞাপন ভাড়াটেদের দেখানোর আগে যাচাই করা হয়।',
  'Next': 'পরবর্তী',
  'No longer available': 'আর পাওয়া যাবে না',
  'No sessions found.': 'কোনো সেশন পাওয়া যায়নি।',
  'Notification preferences': 'নোটিফিকেশনের পছন্দ',
  'Rental category': 'ভাড়ার ধরন',
  'Property type': 'সম্পত্তির ধরন',
  'Full name': 'পুরো নাম',
  'Account type': 'অ্যাকাউন্টের ধরন',
  'Password': 'পাসওয়ার্ড',
  'Confirm password': 'পাসওয়ার্ড নিশ্চিত করুন',
  'Confirm new password': 'নতুন পাসওয়ার্ড নিশ্চিত করুন',
  'Current password': 'বর্তমান পাসওয়ার্ড',
  'New password': 'নতুন পাসওয়ার্ড',
  'New password (10+ characters)': 'নতুন পাসওয়ার্ড (কমপক্ষে ১০ অক্ষর)',
  'Bangladesh phone number': 'বাংলাদেশের ফোন নম্বর',
  'Six-digit code': 'ছয় অঙ্কের কোড',
  'Six-digit reset code': 'ছয় অঙ্কের রিসেট কোড',
  'Details (optional)': 'বিস্তারিত (ঐচ্ছিক)',
  'Write a message…': 'বার্তা লিখুন…',
  'Save home': 'বাসাটি সংরক্ষণ করুন',
  'Remove saved home': 'সংরক্ষিত বাসা থেকে সরান',
  'month': 'মাস',
  'Reported listings': 'প্রতিবেদিত বিজ্ঞাপন',
  'Accounts': 'অ্যাকাউন্ট',
  'Saved homes': 'সংরক্ষিত বাসা',
  'Page {page} of {pages}': 'পৃষ্ঠা {page} / {pages}',
  'Available {date}': '{date} থেকে পাওয়া যাবে',
  'Submitted by {name}': 'জমা দিয়েছেন {name}',
  'Listing #{id} • {reason}': 'বিজ্ঞাপন #{id} • {reason}',
  '{count} saved homes': '{count}টি সংরক্ষিত বাসা',
  'Open account': 'অ্যাকাউন্ট খুলুন',
  'Open listing': 'বিজ্ঞাপন খুলুন',
  'Open map': 'মানচিত্র খুলুন',
  'Other': 'অন্যান্য',
  'Password must contain at least 10 characters.':
      'পাসওয়ার্ডে কমপক্ষে ১০টি অক্ষর থাকতে হবে।',
  'Password reset. Sign in with your new password.':
      'পাসওয়ার্ড বদলানো হয়েছে। নতুন পাসওয়ার্ড দিয়ে প্রবেশ করুন।',
  'Password updated. Other signed-in sessions were revoked.':
      'পাসওয়ার্ড বদলানো হয়েছে। অন্য সব সেশন থেকে লগআউট করা হয়েছে।',
  'Pending': 'পর্যালোচনাধীন',
  'Previous': 'আগের',
  'Property conversation': 'সম্পত্তি নিয়ে কথোপকথন',
  'Re-enable account': 'অ্যাকাউন্ট আবার চালু করুন',
  'Reason for rejection': 'প্রত্যাখ্যানের কারণ',
  'Recommendations use these preferences and available listing details.':
      'আপনার পছন্দ ও বিজ্ঞাপনের তথ্য অনুযায়ী পরামর্শ দেখানো হবে।',
  'Reconnect': 'আবার সংযোগ করুন',
  'Reject': 'প্রত্যাখ্যান',
  'Reject listing': 'বিজ্ঞাপন প্রত্যাখ্যান করুন',
  'Report listing': 'বিজ্ঞাপনের প্রতিবেদন করুন',
  'Report this listing': 'এই বিজ্ঞাপনের প্রতিবেদন করুন',
  'Reports': 'প্রতিবেদন',
  'Reset password': 'পাসওয়ার্ড রিসেট',
  'Review details': 'তথ্য পর্যালোচনা',
  'Save': 'সংরক্ষণ',
  'Save homes you like and compare them here.':
      'পছন্দের বাসা সংরক্ষণ করুন এবং এখানে তুলনা করুন।',
  'Save search preferences': 'খোঁজার পছন্দ সংরক্ষণ করুন',
  'Send / resend code': 'কোড পাঠান / আবার পাঠান',
  'Send report': 'প্রতিবেদন পাঠান',
  'Send reset code': 'রিসেট কোড পাঠান',
  'Sign out on all devices': 'সব ডিভাইস থেকে লগআউট করুন',
  'Signed-in sessions': 'চালু সেশনসমূহ',
  'Suspicious or scam': 'সন্দেহজনক বা প্রতারণা',
  'Take action': 'ব্যবস্থা নিন',
  'Thank you. The report was sent to our review team.':
      'ধন্যবাদ। প্রতিবেদনটি আমাদের পর্যালোচনা দলের কাছে পাঠানো হয়েছে।',
  'The exact address is shared by the property owner.':
      'সঠিক ঠিকানা বাড়ির মালিক সরাসরি জানাবেন।',
  'The owner has not added any facilities.':
      'মালিক এখনো কোনো সুবিধার তথ্য যোগ করেননি।',
  'Unavailable': 'পাওয়া যাচ্ছে না',
  'Update': 'হালনাগাদ',
  'Update password': 'পাসওয়ার্ড পরিবর্তন',
  'Use at least 10 characters and make sure both new passwords match.':
      'কমপক্ষে ১০টি অক্ষর ব্যবহার করুন এবং নতুন দুই পাসওয়ার্ড একই রাখুন।',
  'Users': 'ব্যবহারকারী',
  'Verify': 'যাচাই করুন',
  'Verify identity': 'পরিচয় যাচাই করুন',
  'Verify phone number': 'ফোন নম্বর যাচাই করুন',
  'Watch walkthrough': 'ভিডিও দেখুন',
  'You have not published a rental yet.':
      'আপনি এখনো কোনো ভাড়ার বিজ্ঞাপন দেননি।',
  'Your account stays signed in securely on this device.':
      'এই ডিভাইসে আপনার অ্যাকাউন্ট নিরাপদে লগইন থাকবে।',
  'Your properties': 'আপনার সম্পত্তি',
  'Your recommendations have been updated.':
      'আপনার জন্য বাসার পরামর্শ হালনাগাদ হয়েছে।',
  'Your visit request has been sent.': 'বাসা দেখার অনুরোধ পাঠানো হয়েছে।',
};

String uiText(BuildContext context, String value,
    [Map<String, Object?> values = const {}]) {
  var result = Localizations.localeOf(context).languageCode == 'bn'
      ? (_banglaUiText[value] ?? value)
      : value;
  for (final entry in values.entries) {
    result = result.replaceAll('{${entry.key}}', '${entry.value}');
  }
  return result;
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: brandGreen,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x261d6a52),
                      blurRadius: 12,
                      offset: Offset(0, 4))
                ]),
            child: const Icon(Icons.roofing_rounded,
                color: Colors.white, size: 23)),
        const SizedBox(width: 11),
        if (!compact)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('AmarGhor',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: brandInk,
                    letterSpacing: -.5,
                    height: 1.1)),
            Text('আমারঘর',
                style: TextStyle(fontSize: 11, color: brandMuted, height: 1.1)),
          ]),
      ]);
}

class BrandActions extends ConsumerWidget {
  const BrandActions({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authProvider);
    final path = GoRouterState.of(context).uri.path;
    final width = MediaQuery.sizeOf(context).width;
    final canManage = session?.user.roles
            .any((role) => role == 'landlord' || role == 'agent') ??
        false;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (width > 850) ...[
        _HeaderLink(
            label: tr(context).explore,
            selected: path == '/search',
            onPressed: () => context.go('/search')),
        _HeaderLink(
            label: uiText(context, 'Companies'),
            selected: path.startsWith('/companies'),
            onPressed: () => context.go('/companies')),
        if (canManage)
          _HeaderLink(
              label: tr(context).manage,
              selected: path == '/manage',
              onPressed: () => context.go('/manage')),
        const SizedBox(width: 6),
      ],
      IconButton(
          tooltip: tr(context).notifications,
          onPressed: () => context.push('/notifications'),
          icon: const Icon(Icons.notifications_none_rounded)),
      IconButton(
          tooltip: tr(context).profile,
          onPressed: () => context.push('/account'),
          icon: CircleAvatar(
              radius: 16,
              backgroundImage: session?.user.picture == null
                  ? null
                  : NetworkImage(session!.user.picture!),
              child: session?.user.picture == null
                  ? const Icon(Icons.person_outline, size: 18)
                  : null)),
      const SizedBox(width: 8),
    ]);
  }
}

class _HeaderLink extends StatelessWidget {
  const _HeaderLink(
      {required this.label, required this.selected, required this.onPressed});
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
              foregroundColor: selected ? brandGreen : brandMuted,
              backgroundColor:
                  selected ? const Color(0xffeaf2ec) : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 14)),
          child: Text(label)));
}

class MainNavigation extends StatelessWidget {
  const MainNavigation({super.key, required this.selectedIndex});
  final int selectedIndex;
  static const _paths = ['/', '/search', '/favorites', '/messages', '/account'];
  @override
  Widget build(BuildContext context) => NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => context.go(_paths[index]),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: tr(context).home),
          NavigationDestination(
              icon: const Icon(Icons.explore_outlined),
              label: tr(context).explore),
          NavigationDestination(
              icon: const Icon(Icons.favorite_border),
              selectedIcon: const Icon(Icons.favorite),
              label: tr(context).saved),
          NavigationDestination(
              icon: const Icon(Icons.chat_bubble_outline),
              label: tr(context).messages),
          NavigationDestination(
              icon: const Icon(Icons.person_outline),
              label: tr(context).profile),
        ],
      );
}

class ConstrainedPage extends StatelessWidget {
  const ConstrainedPage(
      {super.key,
      required this.child,
      this.maxWidth = 1180,
      this.padding = const EdgeInsets.symmetric(horizontal: 20)});
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Center(
      child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(padding: padding, child: child)));
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(
      {super.key, required this.title, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        Expanded(
            child: Text(uiText(context, title),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: brandInk,
                    letterSpacing: -.35))),
        if (action != null)
          TextButton(onPressed: onTap, child: Text(uiText(context, action!))),
      ]));
}

class InlineNotice extends StatelessWidget {
  const InlineNotice(this.message,
      {super.key, this.icon = Icons.home_work_outlined, this.onRetry});
  final String message;
  final IconData icon;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: brandLine)),
      child: Row(children: [
        Icon(icon, color: brandGreen),
        const SizedBox(width: 12),
        Expanded(
            child: Text(uiText(context, message),
                style: const TextStyle(color: brandMuted))),
        if (onRetry != null)
          IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh)),
      ]));
}

class LoadingPane extends StatelessWidget {
  const LoadingPane({super.key});
  @override
  Widget build(BuildContext context) => const Center(
      child: Padding(
          padding: EdgeInsets.all(36), child: CircularProgressIndicator()));
}

class PropertyImage extends StatelessWidget {
  const PropertyImage({super.key, this.url, this.fit = BoxFit.cover});
  final String? url;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    final src = url?.trim() ?? '';
    if (src.isEmpty) {
      return Container(
          color: const Color(0xffe8eee9),
          child: const Center(
              child: Icon(Icons.home_work_outlined,
                  size: 56, color: Color(0xff89a398))));
    }
    return CachedNetworkImage(
      imageUrl: src,
      fit: fit,
      placeholder: (_, __) => Container(
          color: const Color(0xffe8eee9),
          child:
              const Center(child: CircularProgressIndicator(strokeWidth: 2))),
      errorWidget: (_, __, ___) => Container(
          color: const Color(0xffe8eee9),
          child: const Center(
              child: Icon(Icons.home_work_outlined,
                  size: 48, color: Color(0xff89a398)))),
    );
  }
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => Container(
      padding: EdgeInsets.symmetric(
          horizontal: small ? 8 : 10, vertical: small ? 4 : 6),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(40)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified_rounded, size: 15, color: brandGreen),
        if (!small) const SizedBox(width: 4),
        if (!small)
          Text(tr(context).verification,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ]));
}

class PropertyCard extends ConsumerStatefulWidget {
  const PropertyCard({super.key, required this.property});
  final Property property;

  @override
  ConsumerState<PropertyCard> createState() => _PropertyCardState();
}

class _PropertyCardState extends ConsumerState<PropertyCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final property = widget.property;
    final saved = ref.watch(favoritesProvider).contains(property.id);
    return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedSlide(
            offset: Offset(0, _hovered ? -.025 : 0),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: _hovered
                        ? const [
                            BoxShadow(
                                color: Color(0x26183a32),
                                blurRadius: 28,
                                offset: Offset(0, 12))
                          ]
                        : const []),
                child: Card(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: const BorderSide(color: brandLine)),
                    child: InkWell(
                        onTap: () => context.push('/property/${property.id}'),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                  aspectRatio: 1.68,
                                  child: Stack(fit: StackFit.expand, children: [
                                    PropertyImage(
                                        url: property.images.isEmpty
                                            ? null
                                            : property.images.first),
                                    const Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        height: 74,
                                        child: DecoratedBox(
                                            decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: [
                                              Colors.transparent,
                                              Color(0x70000000)
                                            ])))),
                                    Positioned(
                                        top: 12,
                                        right: 12,
                                        child: Material(
                                            color: Colors.white
                                                .withValues(alpha: .96),
                                            shape: const CircleBorder(),
                                            child: IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                tooltip: uiText(
                                                    context,
                                                    saved
                                                        ? 'Remove saved home'
                                                        : 'Save home'),
                                                icon: Icon(
                                                    saved
                                                        ? Icons.favorite
                                                        : Icons.favorite_border,
                                                    color: saved
                                                        ? const Color(
                                                            0xffc35252)
                                                        : brandInk),
                                                onPressed: () =>
                                                    _toggleFavorite(context,
                                                        ref, property.id)))),
                                    if (property.verified)
                                      const Positioned(
                                          left: 12,
                                          top: 12,
                                          child: VerifiedBadge(small: true)),
                                    if (property.featured)
                                      Positioned(
                                          left: 12,
                                          bottom: 12,
                                          child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6),
                                              decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          20)),
                                              child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                        Icons.auto_awesome,
                                                        size: 14,
                                                        color: brandGreen),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                        uiText(context,
                                                            'Featured'),
                                                        style: const TextStyle(
                                                            color: brandInk,
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700))
                                                  ]))),
                                    Positioned(
                                        right: 14,
                                        bottom: 13,
                                        child: Text(
                                            '${property.area}, ${property.city}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                                shadows: [
                                                  Shadow(
                                                      color: Colors.black45,
                                                      blurRadius: 8,
                                                      offset: Offset(0, 1))
                                                ]))),
                                  ])),
                              Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 13, 16, 15),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                  child: Text(property.title,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleMedium
                                                          ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: brandInk,
                                                              height: 1.2))),
                                              const SizedBox(width: 8),
                                              Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.end,
                                                  children: [
                                                    Text(bdt(property.rent),
                                                        style: const TextStyle(
                                                            color: brandGreen,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            fontSize: 17)),
                                                    Text(
                                                        '/ ${uiText(context, 'month')}',
                                                        style: const TextStyle(
                                                            color: brandMuted,
                                                            fontSize: 11))
                                                  ])
                                            ]),
                                        const SizedBox(height: 12),
                                        Wrap(
                                            spacing: 10,
                                            runSpacing: 7,
                                            children: [
                                              _CardStat(Icons.bed_outlined,
                                                  '${property.beds}'),
                                              _CardStat(Icons.bathtub_outlined,
                                                  '${property.baths}'),
                                              _CardStat(Icons.square_foot,
                                                  '${numberFormat.format(property.sqft)} ${uiText(context, 'sqft')}'),
                                            ]),
                                        const SizedBox(height: 12),
                                        Row(children: [
                                          Icon(Icons.event_available_outlined,
                                              size: 16, color: brandMuted),
                                          const SizedBox(width: 5),
                                          Expanded(
                                              child: Text(
                                                  property.availableFrom == null
                                                      ? tr(context).availableNow
                                                      : uiText(context,
                                                          'Available {date}', {
                                                          'date': humanDate(
                                                              property
                                                                  .availableFrom)
                                                        }),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      color: brandMuted,
                                                      fontSize: 12))),
                                          const Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 17,
                                              color: brandGreen)
                                        ]),
                                      ])),
                            ]))))));
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: brandMuted),
        const SizedBox(width: 3),
        Text(text,
            style: const TextStyle(
                fontSize: 12, color: brandInk, fontWeight: FontWeight.w600))
      ]);
}

Future<void> _toggleFavorite(
    BuildContext context, WidgetRef ref, int id) async {
  if (ref.read(authProvider) == null) {
    context.push('/account');
    return;
  }
  try {
    await ref.read(favoritesProvider.notifier).toggle(id);
  } on DioException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.response?.data is Map
              ? (e.response!.data['detail']?.toString() ??
                  'Could not save this home.')
              : 'Could not save this home.')));
    }
  }
}

Widget propertyGrid(BuildContext context, List<Property> items,
        {EdgeInsetsGeometry padding = EdgeInsets.zero}) =>
    LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth > 1000
          ? 3
          : constraints.maxWidth > 620
              ? 2
              : 1;
      return GridView.builder(
        padding: padding,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: columns == 1 ? 1.03 : .78),
        itemBuilder: (_, i) => PropertyCard(property: items[i]),
      );
    });

String apiMessage(Object error,
    [String fallback = 'Something went wrong. Please try again.']) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['detail'] != null) return data['detail'].toString();
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError) {
      return 'Cannot reach AmarGhor. Check the API address and your connection.';
    }
  }
  return fallback;
}
