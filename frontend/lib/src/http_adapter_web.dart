import 'package:dio/browser.dart';
import 'package:dio/dio.dart';

void configure(Dio dio) {
  dio.httpClientAdapter = BrowserHttpClientAdapter(withCredentials: true);
}
