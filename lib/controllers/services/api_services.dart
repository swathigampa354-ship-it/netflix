import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:netflix/models/episode_model.dart';
import 'package:netflix/models/home_model.dart';
import 'package:netflix/models/item_model.dart';
import 'package:netflix/models/source_model.dart';
import 'package:netflix/models/subtitle_path_model.dart';
import 'package:netflix/services/config_service.dart';

class ApiServices {
  /// Backend base URL, e.g. https://netflix-backend-black.vercel.app/api
  String get baseURL => ConfigService.backendUrl;

  Map<String, String> get _headers => <String, String>{
        'X-TMDB-Key': ConfigService.tmdbKey,
      };

  Future<http.Response> _get(Uri uri) {
    return http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 35));
  }

  Never _fail(http.Response response) {
    if (response.statusCode == 401) {
      throw Exception(
          'API key rejected. Open Profile > API Settings to update it.');
    }
    throw Exception('Server error (HTTP ${response.statusCode})');
  }

  Future<HomeModel> getHome() async {
    final response = await _get(Uri.parse('$baseURL/home'));
    if (response.statusCode == 200) {
      return HomeModel.fromJson(jsonDecode(response.body));
    }
    _fail(response);
  }

  Future<List<Episodes>> getEpisode(int id, int season) async {
    final uri = Uri.parse('$baseURL/episode').replace(
      queryParameters: {'tmdbId': '$id', 'season': '$season'},
    );
    final response = await _get(uri);
    if (response.statusCode == 200) {
      final model = EpisodeModel.fromJson(jsonDecode(response.body));
      return model.episodes!
          .where((element) => element.seasonNumber! > 0)
          .toList();
    }
    _fail(response);
  }

  Future<List<ItemModel>> getSearch(String title, int page) async {
    final uri = Uri.parse('$baseURL/search').replace(
      queryParameters: {'keyword': title, 'page': '$page'},
    );
    final response = await _get(uri);
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((e) => ItemModel.fromJson(e)).toList();
    }
    _fail(response);
  }

  Future<List<ItemModel>> getCategory(String category, int page) async {
    final uri = Uri.parse('$baseURL/genre').replace(
      queryParameters: {'genre': category, 'page': '$page'},
    );
    final response = await _get(uri);
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((e) => ItemModel.fromJson(e)).toList();
    }
    _fail(response);
  }

  Future<Map<String, List<SubtitlePathModel>>> getSubtitlePath(
      String imdbId) async {
    final uri =
        Uri.parse('$baseURL/subtitle').replace(queryParameters: {'imdb': imdbId});
    final response = await _get(uri);
    if (response.statusCode == 200) {
      final Map<String, dynamic> data = jsonDecode(response.body);
      final Map<String, List> newData = data.map((key, value) => MapEntry(key, value));
      return newData.map(
        (key, value) => MapEntry(
          key,
          value.map((e) => SubtitlePathModel.fromJson(e)).toList(),
        ),
      );
    }
    _fail(response);
  }

  Future<String> getSubtitleRawData(String imdbId, String path) async {
    final uri = Uri.parse('$baseURL/subtitle').replace(
      queryParameters: {'imdb': imdbId, 'path': path},
    );
    final response = await _get(uri);
    if (response.statusCode == 200) {
      return response.body;
    }
    _fail(response);
  }

  Future<List<SourceModel>> getSources({
    String? imdb,
    int? tmdb,
    num? season,
    num? episode,
  }) async {
    final params = <String, String>{};
    if (imdb != null && imdb.isNotEmpty) params['imdb'] = imdb;
    if (tmdb != null) params['tmdb'] = '$tmdb';
    if (season != null) {
      params['season'] = '$season';
      params['episode'] = '${episode ?? 1}';
    }

    final response = await _get(
      Uri.parse('$baseURL/link').replace(queryParameters: params),
    );
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((e) => SourceModel.fromJson(e)).toList();
    }
    _fail(response);
  }
}
