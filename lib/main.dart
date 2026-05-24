import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

// =====================================================================
// ГЛОБАЛЬНОЕ СОСТОЯНИЕ НАСТРОЕК
// =====================================================================
class AppSettings extends ChangeNotifier {
  String _serverUrl = 'https://10.0.2.2';
  double _zoomLevel = 1.0;
  String _hiddenElementsCss = '';
  bool _isDarkTheme = false;
  bool _isDevMode = false;

  String get serverUrl => _serverUrl;

  double get zoomLevel => _zoomLevel;

  String get hiddenElementsCss => _hiddenElementsCss;

  bool get isDarkTheme => _isDarkTheme;

  bool get isDevMode => _isDevMode;

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _serverUrl = prefs.getString('server_url') ?? 'https://10.0.2.2';
    _zoomLevel = prefs.getDouble('zoom_level') ?? 1.0;
    _hiddenElementsCss = prefs.getString('hidden_elements') ?? '';
    _isDarkTheme = prefs.getBool('is_dark_theme') ?? false;
    _isDevMode = prefs.getBool('is_dev_mode') ?? false;
    notifyListeners();
  }

  Future<void> setServerUrl(String url) async {
    _serverUrl = url;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', url);
    notifyListeners(); // Это уведомление теперь заставит WebView перезагрузиться
  }

  Future<void> setZoomLevel(double zoom) async {
    _zoomLevel = zoom;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('zoom_level', zoom);
    notifyListeners();
  }

  Future<void> setHiddenElements(String css) async {
    _hiddenElementsCss = css;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('hidden_elements', css);
    notifyListeners();
  }

  Future<void> toggleTheme(bool isDark) async {
    _isDarkTheme = isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_theme', isDark);
    notifyListeners();
  }

  Future<void> toggleDevMode(bool isDev) async {
    _isDevMode = isDev;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dev_mode', isDev);
    notifyListeners();
  }

  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await loadSettings();
  }
}

// =====================================================================
// ТОЧКА ВХОДА
// =====================================================================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appSettings = AppSettings();
  await appSettings.loadSettings();
  runApp(MyApp(appSettings: appSettings));
}

class MyApp extends StatelessWidget {
  final AppSettings appSettings;

  const MyApp({super.key, required this.appSettings});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appSettings,
      builder: (context, child) {
        return MaterialApp(
          title: 'Green Habits Wrapper',
          debugShowCheckedModeBanner: false,
          themeMode: appSettings.isDarkTheme ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.green,
              brightness: Brightness.light,
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.green,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          home: MainScreen(appSettings: appSettings),
        );
      },
    );
  }
}

// =====================================================================
// ОСНОВНОЙ ЭКРАН
// =====================================================================
class MainScreen extends StatefulWidget {
  final AppSettings appSettings;

  const MainScreen({super.key, required this.appSettings});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          WebViewContainer(appSettings: widget.appSettings),
          SettingsScreen(appSettings: widget.appSettings),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.public), label: 'Сайт'),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Настройки',
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// КОНТЕЙНЕР WEBVIEW (ИСПРАВЛЕННЫЙ)
// =====================================================================
class WebViewContainer extends StatefulWidget {
  final AppSettings appSettings;

  const WebViewContainer({super.key, required this.appSettings});

  @override
  State<WebViewContainer> createState() => _WebViewContainerState();
}

class _WebViewContainerState extends State<WebViewContainer> {
  InAppWebViewController? webViewController;
  String _lastLoadedUrl = ''; // Переменная для отслеживания изменений URL

  void applyVisualSettings() {
    if (webViewController == null) return;
    double zoom = widget.appSettings.zoomLevel;
    String cssSelectors = widget.appSettings.hiddenElementsCss;

    String jsCode =
        '''
      document.body.style.zoom = '$zoom';
      if ('$cssSelectors'.trim() !== '') {
        var selectors = '$cssSelectors'.split(',');
        selectors.forEach(function(sel) {
          var elements = document.querySelectorAll(sel.trim());
          elements.forEach(function(el) { el.style.display = 'none'; });
        });
      }
    ''';
    webViewController!.evaluateJavascript(source: jsCode);
  }

  @override
  void initState() {
    super.initState();
    _lastLoadedUrl = widget.appSettings.serverUrl;
  }

  @override
  Widget build(BuildContext context) {
    // Слушаем изменения настроек
    widget.appSettings.addListener(_onSettingsChanged);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (webViewController != null && await webViewController!.canGoBack()) {
          webViewController!.goBack();
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              await webViewController?.reload();
            },
            child: Stack(
              children: [
                InAppWebView(
                  onWebViewCreated: (controller) {
                    webViewController = controller;
                  },
                  initialUrlRequest: URLRequest(url: WebUri(_lastLoadedUrl)),
                  initialSettings: InAppWebViewSettings(
                    userAgent: 'DjangoFlutterAppClient',
                    javaScriptEnabled: true,
                    mixedContentMode:
                        MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
                    allowFileAccess: true,

                    // МАГИЧЕСКАЯ СТРОКА ДЛЯ ЗАГРУЗКИ ФАЙЛОВ (Задача 1)
                    // Она передает обработку <input type="file"> прямо нативному Android
                    useHybridComposition: true,

                    // (Задача 3) Отключаем зум pinch-жестами, чтобы не ломать ваш JS зум
                    supportZoom: false,
                    disableHorizontalScroll:
                        true, // Опционально: убирает горизонтальный скролл
                  ),
                  onReceivedServerTrustAuthRequest:
                      (controller, challenge) async {
                        return ServerTrustAuthResponse(
                          action: ServerTrustAuthResponseAction.PROCEED,
                        );
                      },

                  // Я УДАЛИЛ СЮДА onFileChooserRequested, так как он здесь не нужен из-за useHybridComposition
                  onLoadStop: (controller, url) {
                    applyVisualSettings();
                  },
                  onConsoleMessage: (controller, consoleMessage) {
                    if (widget.appSettings.isDevMode) {
                      print("🟢 [Django Web]: ${consoleMessage.message}");
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Метод, который срабатывает при любом изменении в AppSettings
  void _onSettingsChanged() {
    if (widget.appSettings.serverUrl != _lastLoadedUrl) {
      _lastLoadedUrl = widget.appSettings.serverUrl;
      webViewController?.loadUrl(
        urlRequest: URLRequest(url: WebUri(_lastLoadedUrl)),
      );
    } else {
      applyVisualSettings();
    }
  }

  @override
  void dispose() {
    widget.appSettings.removeListener(_onSettingsChanged);
    super.dispose();
  }
}

// =====================================================================
// ЭКРАН НАСТРОЕК (ИСПРАВЛЕННЫЙ UI)
// =====================================================================
class SettingsScreen extends StatefulWidget {
  final AppSettings appSettings;

  const SettingsScreen({super.key, required this.appSettings});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _urlController;
  late TextEditingController _cssController;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.appSettings.serverUrl);
    _cssController = TextEditingController(
      text: widget.appSettings.hiddenElementsCss,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    _cssController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки'), centerTitle: true),
      body: AnimatedBuilder(
        animation: widget.appSettings,
        builder: (context, child) {
          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // БЛОК 1: Дебаг режим
              SwitchListTile(
                title: const Text(
                  'Режим разработчика',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Открывает продвинутые настройки'),
                value: widget.appSettings.isDevMode,
                onChanged: (val) => widget.appSettings.toggleDevMode(val),
              ),

              if (widget.appSettings.isDevMode) ...[
                const SizedBox(height: 20),
                // ДОБАВЛЕН ОТСТУП, ЧТОБЫ НЕ ПЕРЕСЕКАЛОСЬ
                const Divider(thickness: 2),
                const Text(
                  '⚙️ НАСТРОЙКИ СЕРВЕРА',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                // ДОБАВЛЕН ОТСТУП

                // Поле ввода URL
                TextField(
                  controller: _urlController,
                  decoration: const InputDecoration(
                    labelText: 'Адрес сервера (URL)',
                    hintText: 'https://10.0.2.2',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.link),
                  ),
                  keyboardType: TextInputType.url,
                ),

                const SizedBox(height: 15),
                // ДОБАВЛЕН ОТСТУП МЕЖДУ ПОЛЕМ И КНОПКОЙ

                // ИСПРАВЛЕННАЯ КНОПКА СОХРАНЕНИЯ
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text('Сохранить URL и перезагрузить сайт'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: () {
                    String newUrl = _urlController.text.trim();
                    // Простая валидация
                    if (newUrl.isNotEmpty && newUrl.startsWith('http')) {
                      // Вызываем этот метод - он сохранит в память И автоматически перезагрузит WebView
                      // благодаря слушателю _onSettingsChanged в WebViewContainer
                      widget.appSettings.setServerUrl(newUrl);

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('✅ URL обновлен. Идет перезагрузка...'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            '❌ Ошибка: URL должен начинаться с http:// или https://',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 20),

                // БЛОК 2: Визуальные настройки
                const Text(
                  '🎨 ВИЗУАЛЬНЫЕ НАСТРОЙКИ',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),

                Text(
                  'Масштаб страницы: ${widget.appSettings.zoomLevel.toStringAsFixed(2)}x',
                ),
                Slider(
                  value: widget.appSettings.zoomLevel,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  label: '${widget.appSettings.zoomLevel.toStringAsFixed(2)}x',
                  onChanged: (value) => widget.appSettings.setZoomLevel(value),
                ),
                const SizedBox(height: 10),

                TextField(
                  controller: _cssController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Скрыть элементы (CSS селекторы)',
                    hintText: 'header, footer, .desktop-nav',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.visibility_off),
                    helperText: 'Перечислите через запятую классы или теги',
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.visibility_off),
                  label: const Text('Применить скрытие элементов'),
                  onPressed: () {
                    widget.appSettings.setHiddenElements(_cssController.text);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Элементы скрыты/показаны')),
                    );
                  },
                ),
                const SizedBox(height: 20),

                // БЛОК 3: Очистка данных
                const Text(
                  '🗑️ УПРАВЛЕНИЕ ДАННЫМИ',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_forever, color: Colors.red),
                  label: const Text(
                    'Сбросить все настройки обертки',
                    style: TextStyle(color: Colors.red),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Точно сбросить?'),
                        content: const Text(
                          'Это вернет адрес, масштаб и тему по умолчанию.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Отмена'),
                          ),
                          TextButton(
                            onPressed: () {
                              widget.appSettings.clearCache();
                              _urlController.text =
                                  widget.appSettings.serverUrl;
                              _cssController.text =
                                  widget.appSettings.hiddenElementsCss;
                              Navigator.pop(ctx);
                            },
                            child: const Text(
                              'Да, сбросить',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],

              const Divider(thickness: 2, height: 40),

              // БЛОК 4: Общие настройки
              SwitchListTile(
                title: const Text('Темная тема'),
                subtitle: const Text(
                  'Переключает оформление самого приложения',
                ),
                value: widget.appSettings.isDarkTheme,
                onChanged: (val) => widget.appSettings.toggleTheme(val),
              ),
              const AboutListTile(
                applicationName: 'Green Habits Wrapper',
                applicationVersion: '1.0.0',
                applicationIcon: Icon(Icons.eco, color: Colors.green, size: 40),
                child: Text('О приложении'),
              ),
            ],
          );
        },
      ),
    );
  }
}
