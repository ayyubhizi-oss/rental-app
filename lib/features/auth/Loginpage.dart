import 'package:final_rental_app2/app_Token.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../../translation/App Strings.dart';
import '../../translation/Translation Provider.dart';
import '../listings/booking/booking_service.dart';

class LoginPage extends StatefulWidget {
  final String? redirectRoute;
  final Map<String, dynamic>? redirectArguments;

  const LoginPage({Key? key, this.redirectRoute, this.redirectArguments})
    : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  bool _isLoading = false;

  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeIn));

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
        );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    _fadeController.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _slideController.forward();
    });
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _scaleController.forward();
    });

    // Check if user is already signed in
    _checkCurrentUser();
  }

  Future<void> _checkCurrentUser() async {
    // Wait a bit for Firebase to initialize
    await Future.delayed(const Duration(milliseconds: 100));

    final currentUser = _auth.currentUser;
    if (currentUser != null && mounted) {
      // User is already signed in, navigate away
      _handleSuccessfulSignIn(currentUser);
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      UserCredential? userCredential;

      if (kIsWeb) {
        GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        googleProvider.setCustomParameters({'prompt': 'select_account'});
        userCredential = await _auth.signInWithPopup(googleProvider);
      } else {
        // Sign out from GoogleSignIn first to clear cached account
        await _googleSignIn.signOut();

        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

        if (googleUser == null) {
          setState(() => _isLoading = false);
          return;
        }

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        userCredential = await _auth.signInWithCredential(credential);
      }

      if (userCredential != null && userCredential.user != null) {
        await _saveUserToFirestore(userCredential.user!);
        if (mounted) _handleSuccessfulSignIn(userCredential.user!);
      } else {
        setState(() => _isLoading = false);
      }
    } on FirebaseAuthException catch (e) {
      print('FirebaseAuthException: ${e.code} - ${e.message}');

      if (!mounted) return;
      setState(() => _isLoading = false);

      // Don't show error for user cancellation
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled') {
        return;
      }

      String errorMessage = e.message ?? AppStrings.s('failed_to_sign_in');

      // Handle specific error codes
      switch (e.code) {
        case 'popup-blocked':
          errorMessage = AppStrings.s('popup_blocked_message');
          break;
        case 'network-request-failed':
          errorMessage = AppStrings.s('network_error_message');
          break;
        case 'too-many-requests':
          errorMessage = AppStrings.s('too_many_requests_message');
          break;
        case 'unauthorized-domain':
          errorMessage = AppStrings.s('unauthorized_domain_message');
          break;
        case 'operation-not-allowed':
          errorMessage = AppStrings.s('operation_not_allowed_message');
          break;
      }

      _showErrorDialog(AppStrings.s('authentication_error'), errorMessage);
    } catch (e) {
      print('General Error: $e');

      if (!mounted) return;
      setState(() => _isLoading = false);

      String errorMessage = AppStrings.s('unexpected_error_message');

      // Check if it's a popup blocker issue
      if (e.toString().contains('popup')) {
        errorMessage = AppStrings.s('popup_blocked_message');
      }

      _showErrorDialog(AppStrings.s('error'), errorMessage);
    }
  }

  void _handleSuccessfulSignIn(User user) async {
    await PushNotificationService.setUser(user.uid);
    if (!mounted) return;

    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: kWhite),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${AppStrings.s('welcome_user')}, ${user.displayName ?? AppStrings.s('guest_user')}!',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: kSuccess,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );

    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;

      if (widget.redirectRoute != null) {
        // Called from add-listing or explicit named route redirect
        Navigator.pushReplacementNamed(
          context,
          widget.redirectRoute!,
          arguments: widget.redirectArguments,
        );
      } else {
        // Called from nav tap (Messages/Profile) — just pop back
        // so the .then() in _handleNavItemTap can push the right screen
        Navigator.pop(context);
      }
    });
  }

  Future<void> _saveUserToFirestore(User user) async {
    try {
      final userDoc = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      final docSnapshot = await userDoc.get();

      if (!docSnapshot.exists) {
        // New user - create document
        await userDoc.set({
          'email': user.email,
          'name': user.displayName,
          'photoUrl': user.photoURL,
          'favorites': [],
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        // Existing user - update info
        await userDoc.update({
          'name': user.displayName,
          'photoUrl': user.photoURL,
          'lastLogin': FieldValue.serverTimestamp(),
        });
      }

      // Expose only public profile fields. Contact details and account data
      // remain in the private users/{uid} document.
      await FirebaseFirestore.instance
          .collection('publicProfiles')
          .doc(user.uid)
          .set({
            'name': user.displayName ?? docSnapshot.data()?['name'],
            'photoUrl': user.photoURL ?? docSnapshot.data()?['photoUrl'],
            'avatar': docSnapshot.data()?['avatar'],
          }, SetOptions(merge: true));
    } catch (e) {
      print('Error saving user to Firestore: $e');
      // Don't throw - allow sign-in to complete even if Firestore fails
    }
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: kErrorBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline, color: kError),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(color: kInkLight, fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppStrings.s('ok'),
              style: const TextStyle(
                color: kPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<TranslationProvider>();
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Stack(
            children: [
              // Background gradient circles
              Positioned(
                top: -100,
                right: -100,
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: kAccentGradient,
                  ),
                ),
              ),
              Positioned(
                bottom: -150,
                left: -100,
                child: Container(
                  width: 400,
                  height: 400,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        kTeal.withOpacity(0.2),
                        kPrimary.withOpacity(0.1),
                      ],
                    ),
                  ),
                ),
              ),

              // Main content
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Logo/Icon
                      ScaleTransition(
                        scale: _scaleAnimation,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            gradient: kAccentGradient,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: kPrimary.withOpacity(0.4),
                                blurRadius: 30,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.home_work_rounded,
                            size: 60,
                            color: kWhite,
                          ),
                        ),
                      ),

                      const SizedBox(height: 40),

                      // Title
                      SlideTransition(
                        position: _slideAnimation,
                        child: Column(
                          children: [
                            Text(
                              AppStrings.s('welcome_back'),
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: kInk,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppStrings.s('sign_in_subtitle'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                color: kInkLight,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 60),

                      // Google Sign In Button
                      SlideTransition(
                        position: _slideAnimation,
                        child: _buildGoogleSignInButton(),
                      ),

                      const SizedBox(height: 24),

                      // Terms text
                      // NOTE: this reused 'sign_in_subtitle' in the original file, which
                      // duplicated the subtitle above. Swapped to the existing
                      // 'terms_agreement' key (already in AppStrings — "By signing in,
                      // you agree to our Terms & Privacy Policy").
                      SlideTransition(
                        position: _slideAnimation,
                        child: Text(
                          AppStrings.s('terms_agreement'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: kLight,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Loading overlay
              if (_isLoading)
                Container(
                  color: kOverlayDark,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: kSurface,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: kBlack.withOpacity(0.2),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(kPrimary),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppStrings.s('signing_in'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: kInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleSignInButton() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: kBlack.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: kSurface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: _isLoading ? null : _signInWithGoogle,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  "assets/images/Google__G__logo.png",
                  width: 24,
                  height: 24,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.g_mobiledata,
                      size: 24,
                      color: kInfo,
                    );
                  },
                ),
                const SizedBox(width: 16),
                Text(
                  AppStrings.s('continue_with_google'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: kInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
