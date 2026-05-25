import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

import 'ai_api_error_formatter.dart';
import 'backup_service.dart';
import 'search_models.dart';

class HelpSearchResult {
  const HelpSearchResult({
    required this.query,
    required this.answer,
    required this.hits,
    required this.usedOpenAi,
    this.warning,
  });

  final String query;
  final String answer;
  final List<HelpSearchHit> hits;
  final bool usedOpenAi;
  final String? warning;
}

class HelpSearchHit {
  const HelpSearchHit({
    required this.document,
    required this.score,
    required this.snippet,
  });

  final HelpDocument document;
  final double score;
  final String snippet;
}

class HelpDocument {
  const HelpDocument({
    required this.path,
    required this.title,
    required this.text,
  });

  final String path;
  final String title;
  final String text;

  String get githubUrl => 'https://github.com/felizvida/elnla/blob/main/$path';
}

class HelpSearchService {
  HelpSearchService(this.backupService);

  static const documentationHome = 'https://felizvida.github.io/elnla/';

  static const _docPaths = [
    'README.md',
    'docs/README.md',
    'docs/user/quickstart.md',
    'docs/trust_safety_and_correctness.md',
    'docs/implementation_limitations.md',
    'docs/evidence_witness_architecture.md',
    'docs/platform_release_checklist.md',
    'docs/strategic_plan.md',
  ];

  final BackupService backupService;

  Future<HelpSearchResult> search(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) {
      return const HelpSearchResult(
        query: '',
        answer: 'Ask a BenchVault question, or open the documentation links.',
        hits: [],
        usedOpenAi: false,
      );
    }
    final docs = await _loadDocuments();
    if (docs.isEmpty) {
      return HelpSearchResult(
        query: cleanQuery,
        answer:
            'BenchVault could not load the bundled help documents. Open the documentation site instead: $documentationHome',
        hits: const [],
        usedOpenAi: false,
      );
    }
    final hits = _rank(cleanQuery, docs);
    final settings = await backupService.loadOpenAiSearchSettings();
    if (settings == null || !settings.hasApiKey) {
      return HelpSearchResult(
        query: cleanQuery,
        answer: _localAnswer(hits, missingOpenAiKey: true),
        hits: hits,
        usedOpenAi: false,
      );
    }
    try {
      final answer = await _askOpenAi(
        query: cleanQuery,
        hits: hits.isEmpty ? _fallbackHits(docs) : hits.take(8).toList(),
        settings: settings,
      );
      return HelpSearchResult(
        query: cleanQuery,
        answer: answer.isEmpty ? _localAnswer(hits) : answer,
        hits: hits,
        usedOpenAi: answer.isNotEmpty,
      );
    } catch (error) {
      return HelpSearchResult(
        query: cleanQuery,
        answer: _localAnswer(
          hits,
          fallbackReason: 'AI-assisted help unavailable',
        ),
        hits: hits,
        usedOpenAi: false,
        warning:
            'AI-assisted help unavailable; showing local document matches.',
      );
    }
  }

  Future<List<HelpDocument>> _loadDocuments() async {
    final docs = <HelpDocument>[];
    for (final path in _docPaths) {
      final text = await _loadText(path);
      if (text == null || text.trim().isEmpty) {
        continue;
      }
      docs.addAll(_splitDocument(path, text));
    }
    return docs;
  }

  Future<String?> _loadText(String path) async {
    final file = File(_join(backupService.root.path, path));
    if (await file.exists()) {
      return file.readAsString();
    }
    try {
      return await rootBundle.loadString(path);
    } catch (_) {
      return null;
    }
  }

  List<HelpDocument> _splitDocument(String path, String markdown) {
    final lines = const LineSplitter().convert(markdown);
    final docs = <HelpDocument>[];
    var title = _fallbackTitle(path);
    var buffer = StringBuffer();

    void flush() {
      final text = buffer.toString().trim();
      if (text.isEmpty) {
        return;
      }
      docs.add(HelpDocument(path: path, title: title, text: text));
      buffer = StringBuffer();
    }

    for (final line in lines) {
      final heading = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(line);
      if (heading != null) {
        flush();
        title = heading.group(2)!.trim();
      }
      buffer.writeln(line);
    }
    flush();
    return docs;
  }

  List<HelpSearchHit> _rank(String query, List<HelpDocument> docs) {
    final queryTokens = _tokens(query);
    final queryText = _normalize(query);
    final hits = <HelpSearchHit>[];
    for (final doc in docs) {
      final haystack = _normalize('${doc.title} ${doc.text}');
      var score = 0.0;
      for (final token in queryTokens) {
        if (haystack.contains(token)) {
          score += doc.title.toLowerCase().contains(token) ? 3.0 : 1.0;
        }
      }
      if (haystack.contains(queryText) && queryText.length > 4) {
        score += 6.0;
      }
      score += _trigramOverlap(queryText, haystack) * 4.0;
      if (score > 0) {
        hits.add(
          HelpSearchHit(
            document: doc,
            score: score,
            snippet: _snippet(doc.text, queryTokens),
          ),
        );
      }
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(10).toList();
  }

  List<HelpSearchHit> _fallbackHits(List<HelpDocument> docs) {
    return docs
        .take(5)
        .map(
          (doc) => HelpSearchHit(
            document: doc,
            score: 0,
            snippet: _truncate(doc.text.replaceAll(RegExp(r'\s+'), ' '), 220),
          ),
        )
        .toList();
  }

  String _localAnswer(
    List<HelpSearchHit> hits, {
    bool missingOpenAiKey = false,
    String? fallbackReason,
  }) {
    if (hits.isEmpty) {
      return missingOpenAiKey
          ? 'No local documentation matches found. Add an AI key in Search Settings for AI-assisted help.'
          : 'No local documentation matches found.';
    }
    final buffer = StringBuffer();
    if (fallbackReason != null) {
      buffer.writeln('$fallbackReason.');
    }
    buffer.writeln(
      'Local documentation search found ${hits.length} likely match${hits.length == 1 ? '' : 'es'}.',
    );
    if (missingOpenAiKey) {
      buffer.writeln(
        'Add an AI key in Search Settings for a synthesized answer across the docs.',
      );
    }
    buffer.writeln();
    buffer.writeln('Best matches:');
    for (final hit in hits.take(4)) {
      buffer
        ..writeln('- ${hit.document.title} (${hit.document.path})')
        ..writeln('  ${_truncate(hit.snippet, 220)}');
    }
    return buffer.toString().trim();
  }

  Future<String> _askOpenAi({
    required String query,
    required List<HelpSearchHit> hits,
    required OpenAiSearchSettings settings,
  }) async {
    final requestedModel = settings.model.trim().isEmpty
        ? OpenAiSearchSettings.defaultModel
        : settings.model.trim();
    final candidateModels = _candidateModels(requestedModel);
    Object? lastError;
    for (final model in candidateModels) {
      try {
        return await _postOpenAi(
          query: query,
          hits: hits,
          settings: settings,
          model: model,
        );
      } catch (error) {
        lastError = error;
        if (!isLikelyModelAvailabilityError(error)) {
          rethrow;
        }
      }
    }
    throw lastError ?? StateError('AI-assisted help failed.');
  }

  Future<String> _postOpenAi({
    required String query,
    required List<HelpSearchHit> hits,
    required OpenAiSearchSettings settings,
    required String model,
  }) async {
    final client = HttpClient();
    try {
      final request = await client
          .postUrl(Uri.https('api.openai.com', '/v1/responses'))
          .timeout(const Duration(seconds: 20));
      request.headers
        ..set(
          HttpHeaders.authorizationHeader,
          'Bearer ${settings.apiKey.trim()}',
        )
        ..set(HttpHeaders.contentTypeHeader, ContentType.json.toString());
      final body = jsonEncode({
        'model': model,
        'store': false,
        'reasoning': {'effort': 'low'},
        'text': {'verbosity': 'low'},
        'instructions': sanitizeAiApiText(
          'Answer BenchVault help questions using only the supplied project documentation excerpts. Use numbered source references like [1]. Be direct and practical. Do not ask for or reveal credentials.',
        ),
        'input': sanitizeAiApiText(
          'Question: $query\n\nBenchVault project documentation excerpts:\n${_openAiContext(hits)}',
        ),
      });
      request.add(utf8.encode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 90),
      );
      // Timeout the body read independently; response.close() only covers headers.
      final responseBody = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 120));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiApiHttpException(response.statusCode, responseBody);
      }
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, Object?>) {
        return '';
      }
      return _extractResponseText(decoded).trim();
    } finally {
      client.close(force: true);
    }
  }

  List<String> _candidateModels(String requestedModel) {
    if (requestedModel != OpenAiSearchSettings.defaultModel) {
      return [requestedModel];
    }
    return const [OpenAiSearchSettings.defaultModel, 'gpt-5'];
  }

  String _openAiContext(List<HelpSearchHit> hits) {
    final buffer = StringBuffer();
    for (var index = 0; index < hits.length; index++) {
      final hit = hits[index];
      buffer
        ..writeln('[${index + 1}] ${hit.document.title}')
        ..writeln('Path: ${hit.document.path}')
        ..writeln('GitHub: ${hit.document.githubUrl}')
        ..writeln(_truncate(hit.document.text, 2600))
        ..writeln();
    }
    return buffer.toString();
  }

  String _extractResponseText(Map<String, Object?> json) {
    final outputText = json['output_text'];
    if (outputText is String && outputText.isNotEmpty) {
      return outputText;
    }
    final pieces = <String>[];
    void walk(Object? value) {
      if (value is List<Object?>) {
        for (final item in value) {
          walk(item);
        }
      } else if (value is Map<String, Object?>) {
        final type = value['type'];
        final text = value['text'];
        if ((type == 'output_text' || type == 'text') && text is String) {
          pieces.add(text);
        }
        for (final item in value.values) {
          walk(item);
        }
      }
    }

    walk(json['output']);
    return pieces.join('\n').trim();
  }
}

List<String> _tokens(String value) {
  return _normalize(value)
      .split(RegExp(r'[^a-z0-9]+'))
      .where((token) => token.length >= 2)
      .toSet()
      .toList();
}

String _normalize(String value) {
  return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

double _trigramOverlap(String query, String text) {
  final queryTrigrams = _trigrams(query);
  if (queryTrigrams.isEmpty) {
    return 0;
  }
  final textTrigrams = _trigrams(text);
  if (textTrigrams.isEmpty) {
    return 0;
  }
  return queryTrigrams.intersection(textTrigrams).length / queryTrigrams.length;
}

Set<String> _trigrams(String text) {
  final compact = text.replaceAll(' ', '');
  if (compact.length < 3) {
    return compact.isEmpty ? <String>{} : {compact};
  }
  return {
    for (var index = 0; index <= compact.length - 3; index++)
      compact.substring(index, index + 3),
  };
}

String _snippet(String text, List<String> tokens) {
  final collapsed = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.isEmpty) {
    return '';
  }
  var first = -1;
  final lower = collapsed.toLowerCase();
  for (final token in tokens) {
    final index = lower.indexOf(token);
    if (index >= 0 && (first < 0 || index < first)) {
      first = index;
    }
  }
  if (first < 0) {
    return _truncate(collapsed, 260);
  }
  final start = max(0, first - 90);
  final end = min(collapsed.length, first + 220);
  return '${start > 0 ? '...' : ''}${collapsed.substring(start, end)}${end < collapsed.length ? '...' : ''}';
}

String _truncate(String value, int maxChars) {
  if (value.length <= maxChars) {
    return value;
  }
  return '${value.substring(0, maxChars)}...';
}

String _fallbackTitle(String path) {
  final name = path.split('/').last.replaceAll('.md', '').replaceAll('_', ' ');
  return name
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

String _join(String first, String second) {
  if (first.endsWith(Platform.pathSeparator)) {
    return '$first$second';
  }
  return '$first${Platform.pathSeparator}$second';
}
