import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A server that gives these [answers] in order, and keeps the requests
class FakeServer {
  FakeServer(this.answers);

  final List<Object?> answers;
  final List<Uri> asked = [];

  late final client = SupabaseClient(
    'https://server.test',
    'key',
    httpClient: MockClient((request) async {
      asked.add(request.url);
      return http.Response(
        jsonEncode(answers.removeAt(0)),
        200,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    }),
  );
}
