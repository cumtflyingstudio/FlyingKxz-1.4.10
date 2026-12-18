// Modified by changan0617. See docs/campus-flow.md.
import 'package:dio/dio.dart';

class Network {
  static Dio? _dio;

  static Dio get dio {
    if(_dio == null){
      _dio = Dio(BaseOptions(
      connectTimeout: Duration(seconds: 5), receiveTimeout: Duration(seconds: 5), sendTimeout: Duration(seconds: 5)));
    }
    return _dio!;
  }

  static Future<Response?> get(url, {Map<String, dynamic>? params}) async {
    try {
      Response response = await dio.get(url, queryParameters: params);
      return response;
    } on DioException {
      return null;
    }
  }
  static Future<Response?> post(url, {Map<String, dynamic>? params}) async {
    try {
      Response response = await dio.post(url, data: params);
      return response;
    } on DioException {
      return null;
    }
  }
}
