import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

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

  final String dashboardUrl = "https://upegov.in/syndocplus/DocPlusDashboard.aspx";
  WebViewController? _controller;
  bool isLoading = true;
  final String baseUrl = "https://upegov.in/syndocplus/";
  final String dashboardKeyword = "dashboard"; // change if needed
  bool isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _loadLoginState();
  }

  /// LOAD LOGIN STATE FROM LOCAL

  Future<void> _loadLoginState() async {

    final prefs = await SharedPreferences.getInstance();
    isLoggedIn = prefs.getBool("isLoggedIn") ?? false;
    _initializeWebView();
  }

  /// SAVE LOGIN STATE
  ///
  Future<void> _saveLoginState(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("isLoggedIn", value);
  }
  Future<void> _saveLastUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("lastUrl", url);
  }

  Future<String?> _getLastUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("lastUrl");
  }

  /// COOKIE INIT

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

  Future<void> _initializeWebView() async {
    await _initCookies();

    String? lastUrl = await _getLastUrl();

    String startUrl = baseUrl;

    /// RECOVERY LOGIC ⭐⭐⭐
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
          onWebResourceError: (error) async {
            /// IF WEBVIEW CRASH / LOAD FAIL → RECOVER DASHBOARD
            if (isLoggedIn) {
              await Future.delayed(const Duration(seconds: 1));
              _controller?.loadRequest(Uri.parse(dashboardUrl));
            }
          },
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() => isLoading = true);
          },
          onPageFinished: (url) async {
            if (!mounted) return;

            setState(() => isLoading = false);

            final lowerUrl = url.toLowerCase();

            /// SAVE LAST URL
            await _saveLastUrl(url);

            /// LOGIN SUCCESS
            if (lowerUrl.contains("docplusdashboard")) {
              isLoggedIn = true;
              await _saveLoginState(true);
            }

            /// LOGOUT DETECT
            if (lowerUrl.contains("login")) {
              if (isLoggedIn) {
                isLoggedIn = false;
                await _saveLoginState(false);
                await _controller?.clearCache();
                final cookieManager = WebViewCookieManager();
                await cookieManager.clearCookies();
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

  Future<bool?> showExitDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 10,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [

                /// Top Image
                Container(
                  height: 90,
                  width: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blue.shade50,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Image.asset(
                      "assets/images/doctor_exit.png",
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                /// Title
                const Text(
                  "Exit Application",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                /// Message
                Text(
                  "Are you sure you want to close the app?\nYour health dashboard will be available anytime.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 25),

                /// Buttons Row
                Row(
                  children: [

                    /// Cancel Button
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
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
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text(
                          "Exit",
                          style: TextStyle(fontSize: 16),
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

  /// BACK BUTTON
  Future<bool> _onBackPressed() async {
    if (_controller != null && await _controller!.canGoBack()) {
      _controller!.goBack();
      return false;
    } else {
      bool? exit = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            elevation: 10,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [

                  /// Top Medical Image
                  Container(
                    height: 90,
                    width: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.blue.shade50,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Image.asset(
                        "assets/images/doc.jpeg",
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  /// Title
                  const Text(
                    "Exit Application",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  /// Message
                  Text(
                    "Are you sure you want to close the app?\nYour health dashboard will be available anytime.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 25),

                  /// Buttons
                  Row(
                    children: [

                      /// Stay Button
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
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
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text(
                            "Exit",
                            style: TextStyle(fontSize: 16,color: Colors.white),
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

      return exit ?? false;
    }
  }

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
            if (_controller != null)
              WebViewWidget(
                  controller: _controller!,
                 key: const ValueKey("webview"),
              )
            else
              const SizedBox(),
            if (isLoading)
              const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}