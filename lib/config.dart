class AppConfig {
  /// Emulador Android: 10.0.2.2 | Simulador iOS: localhost | Telemóvel real: IP do PC na rede (ex.: http://192.168.1.10:8000/api)
  /// Também podes passar em runtime: flutter run --dart-define=API_URL=https://teu-dominio/api
  static const String baseUrl =
      String.fromEnvironment('API_URL', defaultValue: 'https://mirian-enterologic-darla.ngrok-free.dev/api');
}
