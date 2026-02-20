import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  /// Hide system UI (optional)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const WebViewApp());
}

class WebViewApp extends StatelessWidget {
  const WebViewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: WebPage(),
    );
  }
}

class WebPage extends StatefulWidget {
  const WebPage({super.key});

  @override
  State<WebPage> createState() => _WebPageState();
}

class _WebPageState extends State<WebPage> {

  /// ================= URL CONFIG =================

  final String baseUrl = "https://upegov.in/syndocplus/";
  final String dashboardUrl =
      "https://upegov.in/syndocplus/DocPlusDashboard.aspx";

  WebViewController? _controller;

  bool isLoading = true;
  bool isLoggedIn = false;
  bool isOnLoginPage = false;   // ⭐ important for back logic

  /// ================= INIT =================

  @override
  void initState() {
    super.initState();
    _loadLoginState();
  }

  /// ================= LOAD LOGIN STATE =================

  Future<void> _loadLoginState() async {
    final prefs = await SharedPreferences.getInstance();
    isLoggedIn = prefs.getBool("isLoggedIn") ?? false;
    _initializeWebView();
  }

  /// ================= SAVE LOGIN STATE =================

  Future<void> _saveLoginState(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("isLoggedIn", value);
  }

  /// ================= SAVE LAST URL =================

  Future<void> _saveLastUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("lastUrl", url);
  }

  Future<String?> _getLastUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("lastUrl");
  }

  /// ================= COOKIE INIT =================

  Future<void> _initCookies() async {
    final cookieManager = WebViewCookieManager();

    await cookieManager.setCookie(
      WebViewCookie(
        name: 'app_init',
        value: '1',
        domain: 'upegov.in',
      ),
    );
  }

  /// ================= WEBVIEW INIT =================

  Future<void> _initializeWebView() async {

    await _initCookies();

    String? lastUrl = await _getLastUrl();

    String startUrl = baseUrl;

    /// ⭐ Recovery Logic
    if (lastUrl != null && lastUrl.isNotEmpty) {
      startUrl = lastUrl;
    } else if (isLoggedIn) {
      startUrl = dashboardUrl;
    }

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(false)

      ..setNavigationDelegate(
        NavigationDelegate(

          /// ===== ERROR RECOVERY =====
          onWebResourceError: (error) async {
            if (isLoggedIn) {
              await Future.delayed(const Duration(seconds: 1));
              _controller?.loadRequest(Uri.parse(dashboardUrl));
            }
          },

          /// ===== PAGE START =====
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() => isLoading = true);
          },

          /// ===== PAGE FINISH =====
          onPageFinished: (url) async {
            if (!mounted) return;

            setState(() => isLoading = false);

            final lowerUrl = url.toLowerCase();

            /// Save last visited URL
            await _saveLastUrl(url);

            /// ⭐ Detect Login Page
            isOnLoginPage = lowerUrl.contains("login");

            /// ===== LOGIN SUCCESS =====
            if (lowerUrl.contains("docplusdashboard")) {
              isLoggedIn = true;
              await _saveLoginState(true);
            }

            /// ===== LOGOUT DETECT =====
            if (isOnLoginPage) {
              if (isLoggedIn) {

                isLoggedIn = false;
                await _saveLoginState(false);
                /// Clear cache
                await _controller?.clearCache();
                /// Clear cookies
                final cookieManager = WebViewCookieManager();
                await cookieManager.clearCookies();
                /// Reset last URL
                await _saveLastUrl(baseUrl);
              }
            }
          },
        ),
      )

      ..loadRequest(Uri.parse(startUrl));

    if (!mounted) return;

    setState(() {
      _controller = controller;
    });
  }

  /// ================= EXIT DIALOG =================

  Future<bool?> showExitDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 12,
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [

                /// ===== Medical Image Circle =====
                Container(
                  height: 90,
                  width: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blue.shade50,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.15),
                        blurRadius: 12,
                        spreadRadius: 2,
                      )
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Image.asset(
                      "assets/images/doc.jpeg", // your image
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                /// ===== Title =====
                const Text(
                  "Exit Application",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                  ),
                ),

                const SizedBox(height: 12),

                /// ===== Message =====
                Text(
                  "Are you sure you want to close the app?\n"
                      "Your health dashboard will remain safe and accessible anytime.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade600,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 26),

                /// ===== Buttons =====
                Row(
                  children: [

                    /// Stay Button
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: Colors.blue.shade300),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text(
                          "Stay",
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    /// Exit Button
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text(
                          "Exit",
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }


  // Future<bool?> showExitDialog(BuildContext context) {
  //   return showDialog<bool>(
  //     context: context,
  //     barrierDismissible: false,
  //     builder: (context) {
  //       return AlertDialog(
  //         title: const Text("Exit Application"),
  //         content: const Text("Are you sure you want to close the app?"),
  //         actions: [
  //           TextButton(
  //             onPressed: () => Navigator.pop(context, false),
  //             child: const Text("Stay"),
  //           ),
  //           ElevatedButton(
  //             onPressed: () => Navigator.pop(context, true),
  //             child: const Text("Exit"),
  //           ),
  //         ],
  //       );
  //     },
  //   );
  // }

  /// ================= BACK BUTTON LOGIC =================

  Future<bool> _onBackPressed() async {

    /// ⭐ If user is on Login page → exit directly
    if (isOnLoginPage) {
      bool? exit = await showExitDialog(context);
      return exit ?? false;
    }

    /// Normal webview back
    if (_controller != null && await _controller!.canGoBack()) {
      _controller!.goBack();
      return false;
    }

    /// No history → exit
    bool? exit = await showExitDialog(context);
    return exit ?? false;
  }

  /// ================= UI =================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {

        if (didPop) return;

        bool shouldExit = await _onBackPressed();

        if (shouldExit) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: Stack(
          children: [

            /// WebView
            if (_controller != null)
              WebViewWidget(
                controller: _controller!,
                key: const ValueKey("webview"),
              )
            else
              const SizedBox(),

            /// Loader
            if (isLoading)
              const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}



