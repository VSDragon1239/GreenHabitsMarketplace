import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Импортируем пакет для работы с продвинутым WebView
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

// Точка входа в приложение
void main() {
  // Обязательная строка для flutter_inappwebview.
  // Она гарантирует, что привязки (bindings) Flutter инициализированы до того,
  // как плагин начнет работать с нативными слоями Android/iOS.
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const MyApp());
}

// Главный виджет приложения (без состояния, так как он просто стартовый экран)
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Django Flutter App',
      debugShowCheckedModeBanner: false,
      // Отключаем водяной знак "Debug" в правом верхнем углу
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const WebViewScreen(), // Запускаем экран с WebView
    );
  }
}

// Виджет экрана с WebView (с состоянием, так как нам нужно отслеживать прогресс загрузки)
class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  // Контроллер для управления WebView (навигация назад, вперед, перезагрузка)
  InAppWebViewController? webViewController;

  // Переменная для хранения прогресса загрузки (от 0.0 до 1.0)
  double loadingProgress = 0;

  // URL адрес вашего локального сервера.
  // 10.0.2.2 — это специальный алиас в эмуляторе Android, который указывает на localhost вашего ПК.
  // Если будете запускать на реальном телефоне в одной Wi-Fi сети, замените на локальный IP ПК (например, 192.168.1.100)
  final String initialUrl = 'https://192.168.100.196';

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // canPop: false означает, что мы запрещаем системе автоматически закрывать приложение при нажатии "Назад".
      // Мы хотим перехватить это нажатие и решить, что делать сами.
      canPop: false,
      // onPopInvokedWithResult срабатывает каждый раз, когда пользователь жмет системную кнопку "Назад".
      // didPop будет false, так как мы запретили автоматический выход (canPop: false).
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop)
          return; // Если система всё же закрыла экран, выходим из функции

        // Проверяем, есть ли в истории WebView страницы, куда можно вернуться
        if (webViewController != null && await webViewController!.canGoBack()) {
          // Если есть история — возвращаемся на предыдущую страницу сайта
          webViewController!.goBack();
        } else {
          // Если истории нет (мы на главной странице сайта) — закрываем/сворачиваем приложение.
          // SystemNavigator.pop() полностью убирает приложение из фона.
          SystemNavigator.pop();
        }
      },
      // Само тело экрана
      child: Scaffold(
        // SafeArea обрезает отступы сверху и снизу, чтобы контент не залезал под "челку",
        // вырез камеры и системную панель навигации (кнопки внизу экрана).
        body: SafeArea(
          // Stack позволяет накладывать элементы друг на друга.
          // Нам нужно наложить индикатор загрузки поверх WebView.
          child: Stack(
            children: [
              // Сам веб-браузер
              InAppWebView(
                // Инициализация контроллера при создании WebView
                onWebViewCreated: (controller) {
                  webViewController = controller;
                },
                // Начальный URL. Обязательно оборачиваем в WebUri для совместимости с новыми версиями плагина.
                initialUrlRequest: URLRequest(url: WebUri(initialUrl)),

                // Настройки WebView
                initialSettings: InAppWebViewSettings(
                  // Подменяем User-Agent, чтобы бэкенд на Django понимал,
                  // что запрос идет именно из нашего мобильного приложения.
                  userAgent: 'DjangoFlutterAppClient',

                  // Включаем поддержку JavaScript (обычно включено по умолчанию, но лучше явно указать)
                  javaScriptEnabled: true,

                  // Разрешаем смешанный контент (если вдруг на HTTPS странице загрузится HTTP ресурс)
                  mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
                ),

                // Обработка самоподписанного SSL сертификата.
                // Этот коллбэк срабатывает, когда браузер видит небезопасный (self-signed) сертификат.
                onReceivedServerTrustAuthRequest: (controller, challenge) async {
                  // Возвращаем ответ "ПРОДОЛЖИТЬ", игнорируя ошибки безопасности.
                  // ВНИМАНИЕ: Для продакшена с нормальным SSL (Let's Encrypt и т.д.) этот код лучше удалить или ограничить флагом dev/debug.
                  return ServerTrustAuthResponse(
                    action: ServerTrustAuthResponseAction.PROCEED,
                  );
                },

                // Слушатель изменения прогресса загрузки страницы
                onProgressChanged: (controller, progress) {
                  // Прогресс приходит в виде целого числа от 0 до 100.
                  // Переводим его в дробное число от 0.0 до 1.0 для CircularProgressIndicator.
                  setState(() {
                    loadingProgress = progress / 100.0;
                  });
                },
              ),

              // Полноэкранный индикатор загрузки (Splash Screen / Loader)
              // Он будет отображаться только пока loadingProgress меньше 1.0 (страница не загружена на 100%)
              if (loadingProgress < 1.0)
                Container(
                  // Красивый полупрозрачный фон (белый с небольшой прозрачностью)
                  color: Colors.white.withOpacity(0.9),
                  // Center размещает индикатор ровно по центру экрана
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      // Выравнивание по центру по вертикали
                      children: [
                        // Круговой индикатор прогресса.
                        // Он заполняется плавно благодаря переданному значению loadingProgress (от 0.0 до 1.0)
                        CircularProgressIndicator(
                          value: loadingProgress,
                          strokeWidth: 6,
                          // Толщина линии индикатора
                          backgroundColor: Colors.grey.shade300,
                          // Цвет фона круга (не заполненная часть)
                          color: Theme.of(context)
                              .colorScheme
                              .primary, // Цвет заполненной части (синий из темы)
                        ),

                        // Отступ между индикатором и текстом
                        const SizedBox(height: 24),

                        // Текст со счетчиком процентов
                        Text(
                          // Переводим прогресс обратно в проценты (0-100), отбрасывая дробную часть
                          "Загрузка ${(loadingProgress * 100).toInt()}%",
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600, // Полужирный шрифт
                            color: Colors.black87, // Темно-серый цвет текста
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
