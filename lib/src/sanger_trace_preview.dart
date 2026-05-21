import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

class SangerTracePreview {
  const SangerTracePreview({
    required this.title,
    required this.sampleName,
    required this.baseCalls,
    required this.channels,
    required this.synthetic,
    this.abifVersion,
  });

  final String title;
  final String sampleName;
  final List<SangerBaseCall> baseCalls;
  final List<SangerTraceChannel> channels;
  final bool synthetic;
  final int? abifVersion;

  int get baseCount => baseCalls.length;
  int get traceLength => channels.fold<int>(
    0,
    (length, channel) => math.max(length, channel.values.length),
  );

  static SangerTracePreview? fromBytes(List<int>? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final bytes = Uint8List.fromList(raw);
    if (!_startsWith(bytes, 'ABIF'.codeUnits)) {
      return null;
    }
    return _parseAbif(bytes) ?? syntheticFromMarker();
  }

  static SangerTracePreview syntheticFromMarker() {
    const bases = 'ATGCGTACGATCGTACGCTA';
    final baseCalls = [
      for (var index = 0; index < bases.length; index++)
        SangerBaseCall(base: bases[index], position: 12 + index * 12),
    ];
    return SangerTracePreview(
      title: 'Sanger trace preview',
      sampleName: 'ABIF marker found',
      baseCalls: baseCalls,
      channels: _channelsFromBaseCalls(baseCalls, traceLength: 280),
      synthetic: true,
    );
  }

  static SangerTracePreview? _parseAbif(Uint8List bytes) {
    if (bytes.length < 34) {
      return null;
    }
    final data = ByteData.sublistView(bytes);
    final version = data.getUint16(4, Endian.big);
    final rootOffset = 6;
    final directoryCount = data.getUint32(rootOffset + 12, Endian.big);
    final directorySize = data.getUint32(rootOffset + 16, Endian.big);
    final directoryOffset = data.getUint32(rootOffset + 20, Endian.big);
    if (directoryCount == 0 ||
        directoryCount > 20000 ||
        directorySize < directoryCount * _directoryEntrySize ||
        directoryOffset + directoryCount * _directoryEntrySize > bytes.length) {
      return null;
    }

    final entries = <String, _AbifEntry>{};
    for (var index = 0; index < directoryCount; index++) {
      final offset = directoryOffset + index * _directoryEntrySize;
      final entry = _AbifEntry.parse(bytes, data, offset);
      if (entry != null) {
        entries['${entry.name}${entry.number}'] = entry;
      }
    }
    if (entries.isEmpty) {
      return null;
    }

    final baseOrder = _entryText(entries['FWO_1']) ?? 'GATC';
    final bases = (_entryText(entries['PBAS2']) ?? _entryText(entries['PBAS1']))
        ?.replaceAll(RegExp(r'[^ACGTUNRYKMSWBDHV]', caseSensitive: false), '')
        .toUpperCase();
    final positions =
        _entryNumbers(entries['PLOC2']) ?? _entryNumbers(entries['PLOC1']);
    final baseCalls = _baseCallsFromParsedData(bases, positions);
    final channels = <SangerTraceChannel>[];
    for (var offset = 0; offset < 4; offset++) {
      final entry = entries['DATA${9 + offset}'];
      final values = _entryNumbers(entry);
      if (values != null && values.isNotEmpty) {
        final base = offset < baseOrder.length
            ? baseOrder[offset].toUpperCase()
            : '?';
        channels.add(SangerTraceChannel(base: base, values: values));
      }
    }
    final sampleName =
        _entryText(entries['SMPL1']) ??
        _entryText(entries['SMPL2']) ??
        _entryText(entries['RunN1']) ??
        '';

    if (baseCalls.isEmpty && channels.isEmpty) {
      return null;
    }
    final usableBaseCalls = baseCalls.isEmpty
        ? _baseCallsFromChannels(channels)
        : baseCalls;
    final usableChannels = channels.length >= 4
        ? channels
        : _channelsFromBaseCalls(
            usableBaseCalls,
            traceLength: math.max(
              channels.fold<int>(
                0,
                (length, channel) => math.max(length, channel.values.length),
              ),
              (usableBaseCalls.isEmpty ? 20 : usableBaseCalls.last.position) +
                  36,
            ),
          );
    return SangerTracePreview(
      title: 'Sanger trace preview',
      sampleName: sampleName,
      baseCalls: usableBaseCalls,
      channels: usableChannels,
      synthetic: false,
      abifVersion: version,
    );
  }
}

class SangerBaseCall {
  const SangerBaseCall({required this.base, required this.position});

  final String base;
  final int position;
}

class SangerTraceChannel {
  const SangerTraceChannel({required this.base, required this.values});

  final String base;
  final List<int> values;
}

class _AbifEntry {
  const _AbifEntry({
    required this.name,
    required this.number,
    required this.elementSize,
    required this.elementCount,
    required this.bytes,
  });

  final String name;
  final int number;
  final int elementSize;
  final int elementCount;
  final Uint8List bytes;

  static _AbifEntry? parse(Uint8List fileBytes, ByteData data, int offset) {
    if (offset + _directoryEntrySize > fileBytes.length) {
      return null;
    }
    final name = ascii.decode(fileBytes.sublist(offset, offset + 4));
    final number = data.getUint32(offset + 4, Endian.big);
    final elementSize = data.getUint16(offset + 10, Endian.big);
    final elementCount = data.getUint32(offset + 12, Endian.big);
    final dataSize = data.getUint32(offset + 16, Endian.big);
    final dataOffset = data.getUint32(offset + 20, Endian.big);
    if (dataSize == 0) {
      return null;
    }
    Uint8List entryBytes;
    if (dataSize <= 4) {
      entryBytes = Uint8List.fromList(
        fileBytes.sublist(offset + 20, offset + 20 + dataSize),
      );
    } else {
      if (dataOffset + dataSize > fileBytes.length) {
        return null;
      }
      entryBytes = Uint8List.fromList(
        fileBytes.sublist(dataOffset, dataOffset + dataSize),
      );
    }
    return _AbifEntry(
      name: name,
      number: number,
      elementSize: elementSize,
      elementCount: elementCount,
      bytes: entryBytes,
    );
  }
}

List<SangerBaseCall> _baseCallsFromParsedData(
  String? bases,
  List<int>? positions,
) {
  if (bases == null || bases.isEmpty) {
    return const [];
  }
  return [
    for (var index = 0; index < bases.length; index++)
      SangerBaseCall(
        base: bases[index],
        position: positions != null && index < positions.length
            ? positions[index]
            : 12 + index * 12,
      ),
  ];
}

List<SangerBaseCall> _baseCallsFromChannels(List<SangerTraceChannel> channels) {
  if (channels.isEmpty) {
    return const [];
  }
  final traceLength = channels.fold<int>(
    0,
    (length, channel) => math.max(length, channel.values.length),
  );
  final calls = <SangerBaseCall>[];
  for (var position = 12; position < traceLength; position += 14) {
    SangerTraceChannel? best;
    var bestValue = -1;
    for (final channel in channels) {
      if (position < channel.values.length &&
          channel.values[position] > bestValue) {
        best = channel;
        bestValue = channel.values[position];
      }
    }
    if (best != null && bestValue > 0) {
      calls.add(SangerBaseCall(base: best.base, position: position));
    }
  }
  return calls.take(60).toList();
}

List<SangerTraceChannel> _channelsFromBaseCalls(
  List<SangerBaseCall> calls, {
  required int traceLength,
}) {
  final bases = ['G', 'A', 'T', 'C'];
  final channels = {
    for (final base in bases) base: List<int>.filled(traceLength, 0),
  };
  for (final call in calls) {
    final peakBase = channels[call.base] == null ? 'G' : call.base;
    for (var dx = -8; dx <= 8; dx++) {
      final position = call.position + dx;
      if (position < 0 || position >= traceLength) {
        continue;
      }
      final height = (900 * math.exp(-(dx * dx) / 18)).round();
      channels[peakBase]![position] = math.max(
        channels[peakBase]![position],
        height,
      );
      for (final base in bases.where((base) => base != peakBase)) {
        final shoulder = (height * 0.10).round();
        channels[base]![position] = math.max(
          channels[base]![position],
          shoulder,
        );
      }
    }
  }
  return [
    for (final base in bases)
      SangerTraceChannel(base: base, values: channels[base]!),
  ];
}

String? _entryText(_AbifEntry? entry) {
  if (entry == null || entry.bytes.isEmpty) {
    return null;
  }
  final text = ascii.decode(entry.bytes, allowInvalid: true);
  return text.replaceAll('\u0000', '').trim();
}

List<int>? _entryNumbers(_AbifEntry? entry) {
  if (entry == null || entry.bytes.isEmpty) {
    return null;
  }
  final bytes = entry.bytes;
  final data = ByteData.sublistView(bytes);
  if (entry.elementSize == 1) {
    return bytes.toList();
  }
  if (entry.elementSize == 4) {
    return [
      for (var offset = 0; offset + 4 <= bytes.length; offset += 4)
        data.getInt32(offset, Endian.big),
    ];
  }
  return [
    for (var offset = 0; offset + 2 <= bytes.length; offset += 2)
      data.getUint16(offset, Endian.big),
  ];
}

bool _startsWith(List<int> bytes, List<int> prefix) {
  if (bytes.length < prefix.length) {
    return false;
  }
  for (var index = 0; index < prefix.length; index++) {
    if (bytes[index] != prefix[index]) {
      return false;
    }
  }
  return true;
}

const _directoryEntrySize = 28;
