import 'dart:convert';
import 'dart:typed_data';

/// Error correction level supported by [QrCodeEncoder].
enum QrErrorCorrectionLevel {
  /// ~7% recovery capacity (higher byte capacity).
  low,

  /// ~15% recovery capacity (default balanced level).
  medium,
}

/// Immutable ISO/IEC 18004 QR code module matrix.
class QrCodeMatrix {
  const QrCodeMatrix({
    required this.version,
    required this.size,
    required this.errorCorrectionLevel,
    required List<bool> modules,
  }) : _modules = modules;

  final int version;
  final int size;
  final QrErrorCorrectionLevel errorCorrectionLevel;
  final List<bool> _modules;

  /// Returns `true` when the module at `(row, col)` is dark.
  bool isDark(int row, int col) {
    return _modules[row * size + col];
  }
}

/// Pure-Dart ISO/IEC 18004 Byte-mode QR code encoder (versions 1..40, ECC M/L).
///
/// Zero external dependencies so QuanClash can render scannable QR codes on
/// Windows and Android without adding third-party packages.
class QrCodeEncoder {
  const QrCodeEncoder._();

  // Error correction codewords per block for versions 1..40.
  static const List<int> _ecCodewordsPerBlockL = [
    7, 10, 15, 20, 26, 18, 20, 24, 30, 18,
    20, 24, 26, 30, 22, 24, 28, 30, 28, 28,
    28, 28, 30, 30, 26, 28, 30, 30, 30, 30,
    30, 30, 30, 30, 30, 30, 30, 30, 30, 30,
  ];

  static const List<int> _ecCodewordsPerBlockM = [
    10, 16, 26, 18, 24, 16, 18, 22, 22, 26,
    30, 22, 22, 24, 24, 28, 28, 26, 26, 26,
    26, 28, 28, 28, 28, 28, 28, 28, 28, 28,
    28, 28, 28, 28, 28, 28, 28, 28, 28, 28,
  ];

  // Number of error correction blocks for versions 1..40.
  static const List<int> _numEcBlocksL = [
    1, 1, 1, 1, 1, 2, 2, 2, 2, 4,
    4, 4, 4, 4, 6, 6, 6, 6, 7, 8,
    8, 9, 9, 10, 12, 12, 12, 13, 14, 15,
    16, 17, 18, 19, 19, 20, 21, 22, 24, 25,
  ];

  static const List<int> _numEcBlocksM = [
    1, 1, 1, 2, 2, 4, 4, 4, 5, 5,
    5, 8, 9, 9, 10, 10, 11, 13, 14, 16,
    17, 17, 18, 20, 21, 23, 25, 26, 28, 29,
    31, 33, 35, 37, 38, 40, 43, 45, 47, 49,
  ];

  /// Encodes UTF-8 [text] as a QR code using Byte mode.
  ///
  /// Uses [QrErrorCorrectionLevel.medium] by default and automatically falls
  /// back to [QrErrorCorrectionLevel.low] for larger payloads (up to 2953
  /// UTF-8 bytes). Returns `null` if [text] is empty or exceeds QR v40-L.
  static QrCodeMatrix? encode(String text) {
    if (text.isEmpty) {
      return null;
    }
    final bytes = Uint8List.fromList(utf8.encode(text));
    final levels = <QrErrorCorrectionLevel>[
      QrErrorCorrectionLevel.medium,
      QrErrorCorrectionLevel.low,
    ];
    for (final level in levels) {
      final version = _selectVersion(bytes.length, level);
      if (version == null) {
        continue;
      }
      return _buildMatrix(bytes, version, level);
    }
    return null;
  }

  static int? _selectVersion(int byteLength, QrErrorCorrectionLevel level) {
    for (var version = 1; version <= 40; version++) {
      final dataCapacityBits = _getNumDataCodewords(version, level) * 8;
      final charCountBits = version <= 9 ? 8 : 16;
      final neededBits = 4 + charCountBits + byteLength * 8;
      if (neededBits <= dataCapacityBits) {
        return version;
      }
    }
    return null;
  }

  static int _getNumRawDataModules(int version) {
    var result = (16 * version + 128) * version + 64;
    if (version >= 2) {
      final numAlign = version ~/ 7 + 2;
      result -= (25 * numAlign - 10) * numAlign - 55;
      if (version >= 7) {
        result -= 36;
      }
    }
    return result;
  }

  static int _getNumDataCodewords(int version, QrErrorCorrectionLevel level) {
    final totalCodewords = _getNumRawDataModules(version) ~/ 8;
    final ecPerBlock = level == QrErrorCorrectionLevel.low
        ? _ecCodewordsPerBlockL[version - 1]
        : _ecCodewordsPerBlockM[version - 1];
    final numBlocks = level == QrErrorCorrectionLevel.low
        ? _numEcBlocksL[version - 1]
        : _numEcBlocksM[version - 1];
    return totalCodewords - ecPerBlock * numBlocks;
  }

  static QrCodeMatrix _buildMatrix(
    Uint8List payload,
    int version,
    QrErrorCorrectionLevel level,
  ) {
    final size = version * 4 + 17;
    final dataCodewords = _encodeDataCodewords(payload, version, level);
    final allCodewords = _addErrorCorrectionAndInterleave(
      dataCodewords,
      version,
      level,
    );

    final modules = List<bool>.filled(size * size, false);
    final isFunction = List<bool>.filled(size * size, false);

    void setFunctionModule(int x, int y, bool dark) {
      final index = y * size + x;
      modules[index] = dark;
      isFunction[index] = true;
    }

    // Timing patterns.
    for (var i = 0; i < size; i++) {
      setFunctionModule(6, i, i.isEven);
      setFunctionModule(i, 6, i.isEven);
    }

    // Finder patterns + separators.
    void drawFinder(int centerX, int centerY) {
      for (var dy = -4; dy <= 4; dy++) {
        for (var dx = -4; dx <= 4; dx++) {
          final xx = centerX + dx;
          final yy = centerY + dy;
          if (xx < 0 || xx >= size || yy < 0 || yy >= size) {
            continue;
          }
          final dist = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
          setFunctionModule(xx, yy, dist != 2 && dist != 4);
        }
      }
    }

    drawFinder(3, 3);
    drawFinder(size - 4, 3);
    drawFinder(3, size - 4);

    // Alignment patterns.
    final alignCoords = _alignmentPatternPositions(version);
    final numAlign = alignCoords.length;
    for (var i = 0; i < numAlign; i++) {
      for (var j = 0; j < numAlign; j++) {
        // Skip the three corners occupied by finder patterns.
        if ((i == 0 && j == 0) ||
            (i == 0 && j == numAlign - 1) ||
            (i == numAlign - 1 && j == 0)) {
          continue;
        }
        final cx = alignCoords[i];
        final cy = alignCoords[j];
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            final dist = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
            setFunctionModule(cx + dx, cy + dy, dist != 1);
          }
        }
      }
    }

    // Reserve format info modules (written per mask below).
    for (var i = 0; i <= 5; i++) {
      setFunctionModule(8, i, false);
    }
    setFunctionModule(8, 7, false);
    setFunctionModule(8, 8, false);
    setFunctionModule(7, 8, false);
    for (var i = 9; i < 15; i++) {
      setFunctionModule(14 - i, 8, false);
    }
    for (var i = 0; i < 8; i++) {
      setFunctionModule(size - 1 - i, 8, false);
    }
    for (var i = 8; i < 15; i++) {
      setFunctionModule(8, size - 15 + i, false);
    }
    // Dark module.
    setFunctionModule(8, size - 8, true);

    // Version info for v >= 7.
    if (version >= 7) {
      var rem = version;
      for (var i = 0; i < 12; i++) {
        rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
      }
      final bits = (version << 12) | rem;
      for (var i = 0; i < 18; i++) {
        final color = ((bits >> i) & 1) != 0;
        final a = size - 11 + (i % 3);
        final b = i ~/ 3;
        setFunctionModule(a, b, color);
        setFunctionModule(b, a, color);
      }
    }

    // Place data + EC bits in zigzag columns.
    var bitIndex = 0;
    final totalBits = allCodewords.length * 8;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) {
        right = 5;
      }
      for (var vert = 0; vert < size; vert++) {
        for (var j = 0; j < 2; j++) {
          final x = right - j;
          final upward = ((right + 1) & 2) == 0;
          final y = upward ? size - 1 - vert : vert;
          final idx = y * size + x;
          if (!isFunction[idx] && bitIndex < totalBits) {
            final byteVal = allCodewords[bitIndex >> 3];
            final dark = ((byteVal >> (7 - (bitIndex & 7))) & 1) != 0;
            modules[idx] = dark;
            bitIndex++;
          }
        }
      }
    }

    // Evaluate all 8 mask patterns and choose the lowest penalty score.
    var bestMask = 0;
    var bestPenalty = 1 << 30;
    for (var mask = 0; mask < 8; mask++) {
      final candidate = List<bool>.from(modules);
      _applyMask(candidate, isFunction, size, mask);
      _drawFormatBits(candidate, size, level, mask);
      final penalty = _getPenaltyScore(candidate, size);
      if (penalty < bestPenalty) {
        bestPenalty = penalty;
        bestMask = mask;
      }
    }

    _applyMask(modules, isFunction, size, bestMask);
    _drawFormatBits(modules, size, level, bestMask);

    return QrCodeMatrix(
      version: version,
      size: size,
      errorCorrectionLevel: level,
      modules: modules,
    );
  }

  static Uint8List _encodeDataCodewords(
    Uint8List payload,
    int version,
    QrErrorCorrectionLevel level,
  ) {
    final dataCapacityCodewords = _getNumDataCodewords(version, level);
    final dataCapacityBits = dataCapacityCodewords * 8;
    final bits = <int>[];

    void appendBits(int value, int length) {
      for (var i = length - 1; i >= 0; i--) {
        bits.add((value >> i) & 1);
      }
    }

    // Byte mode indicator: 0100.
    appendBits(0x4, 4);
    final charCountBits = version <= 9 ? 8 : 16;
    appendBits(payload.length, charCountBits);
    for (final byte in payload) {
      appendBits(byte, 8);
    }

    // Terminator (up to 4 zero bits).
    final terminatorLen = (dataCapacityBits - bits.length).clamp(0, 4);
    appendBits(0, terminatorLen);

    // Pad to byte boundary.
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    // Pad with alternating 0xEC, 0x11 codewords.
    var padToggle = false;
    while (bits.length < dataCapacityBits) {
      appendBits(padToggle ? 0x11 : 0xEC, 8);
      padToggle = !padToggle;
    }

    final out = Uint8List(dataCapacityCodewords);
    for (var i = 0; i < dataCapacityCodewords; i++) {
      var val = 0;
      for (var b = 0; b < 8; b++) {
        val = (val << 1) | bits[i * 8 + b];
      }
      out[i] = val;
    }
    return out;
  }

  static Uint8List _addErrorCorrectionAndInterleave(
    Uint8List data,
    int version,
    QrErrorCorrectionLevel level,
  ) {
    final numBlocks = level == QrErrorCorrectionLevel.low
        ? _numEcBlocksL[version - 1]
        : _numEcBlocksM[version - 1];
    final blockEccLen = level == QrErrorCorrectionLevel.low
        ? _ecCodewordsPerBlockL[version - 1]
        : _ecCodewordsPerBlockM[version - 1];
    final rawCodewords = _getNumRawDataModules(version) ~/ 8;
    final numShortBlocks = numBlocks - rawCodewords % numBlocks;
    final shortBlockLen = rawCodewords ~/ numBlocks;

    final blocks = <Uint8List>[];
    final rsDiv = _reedSolomonComputeDivisor(blockEccLen);
    var offset = 0;
    for (var i = 0; i < numBlocks; i++) {
      final datLen =
          shortBlockLen - blockEccLen + (i < numShortBlocks ? 0 : 1);
      final dat = Uint8List.sublistView(data, offset, offset + datLen);
      offset += datLen;
      final ecc = _reedSolomonComputeRemainder(dat, rsDiv);
      final fullBlock = Uint8List(dat.length + ecc.length);
      fullBlock.setRange(0, dat.length, dat);
      fullBlock.setRange(dat.length, fullBlock.length, ecc);
      blocks.add(fullBlock);
    }

    final result = BytesBuilder(copy: false);
    final maxDataLen = shortBlockLen - blockEccLen + 1;
    // Interleave data codewords.
    for (var i = 0; i < maxDataLen; i++) {
      for (var j = 0; j < blocks.length; j++) {
        final datLen =
            shortBlockLen - blockEccLen + (j < numShortBlocks ? 0 : 1);
        if (i < datLen) {
          result.addByte(blocks[j][i]);
        }
      }
    }
    // Interleave error correction codewords.
    for (var i = 0; i < blockEccLen; i++) {
      for (var j = 0; j < blocks.length; j++) {
        final datLen =
            shortBlockLen - blockEccLen + (j < numShortBlocks ? 0 : 1);
        result.addByte(blocks[j][datLen + i]);
      }
    }
    return result.toBytes();
  }

  static List<int> _alignmentPatternPositions(int version) {
    if (version == 1) {
      return const [];
    }
    final numAlign = version ~/ 7 + 2;
    final step = version == 32
        ? 26
        : ((version * 4 + numAlign * 2 + 1) ~/ (numAlign * 2 - 2)) * 2;
    final result = List<int>.filled(numAlign, 0);
    result[0] = 6;
    for (var i = numAlign - 1, pos = version * 4 + 10; i >= 1; i--, pos -= step) {
      result[i] = pos;
    }
    return result;
  }

  static int _reedSolomonMultiply(int x, int y) {
    var z = 0;
    for (var i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
    }
    return z;
  }

  static Uint8List _reedSolomonComputeDivisor(int degree) {
    final result = Uint8List(degree);
    result[degree - 1] = 1;
    var root = 1;
    for (var i = 0; i < degree; i++) {
      for (var j = 0; j < degree; j++) {
        result[j] = _reedSolomonMultiply(result[j], root);
        if (j + 1 < degree) {
          result[j] ^= result[j + 1];
        }
      }
      root = _reedSolomonMultiply(root, 0x02);
    }
    return result;
  }

  static Uint8List _reedSolomonComputeRemainder(
    Uint8List data,
    Uint8List divisor,
  ) {
    final result = Uint8List(divisor.length);
    for (final byte in data) {
      final factor = byte ^ result[0];
      for (var i = 0; i < divisor.length - 1; i++) {
        result[i] = result[i + 1];
      }
      result[divisor.length - 1] = 0;
      for (var i = 0; i < divisor.length; i++) {
        result[i] ^= _reedSolomonMultiply(divisor[i], factor);
      }
    }
    return result;
  }

  static void _applyMask(
    List<bool> modules,
    List<bool> isFunction,
    int size,
    int mask,
  ) {
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final idx = y * size + x;
        if (isFunction[idx]) {
          continue;
        }
        final invert = switch (mask) {
          0 => (x + y) % 2 == 0,
          1 => y % 2 == 0,
          2 => x % 3 == 0,
          3 => (x + y) % 3 == 0,
          4 => (x ~/ 3 + y ~/ 2) % 2 == 0,
          5 => (x * y) % 2 + (x * y) % 3 == 0,
          6 => ((x * y) % 2 + (x * y) % 3) % 2 == 0,
          7 => ((x + y) % 2 + (x * y) % 3) % 2 == 0,
          _ => false,
        };
        if (invert) {
          modules[idx] = !modules[idx];
        }
      }
    }
  }

  static void _drawFormatBits(
    List<bool> modules,
    int size,
    QrErrorCorrectionLevel level,
    int mask,
  ) {
    // ISO/IEC 18004 format bits: L = 1 (01), M = 0 (00).
    final formatLevelBits = level == QrErrorCorrectionLevel.low ? 1 : 0;
    final data = (formatLevelBits << 3) | mask;
    var rem = data;
    for (var i = 0; i < 10; i++) {
      rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    }
    final bits = ((data << 10) | rem) ^ 0x5412;

    void setMod(int x, int y, bool dark) {
      modules[y * size + x] = dark;
    }

    for (var i = 0; i <= 5; i++) {
      setMod(8, i, ((bits >> i) & 1) != 0);
    }
    setMod(8, 7, ((bits >> 6) & 1) != 0);
    setMod(8, 8, ((bits >> 7) & 1) != 0);
    setMod(7, 8, ((bits >> 8) & 1) != 0);
    for (var i = 9; i < 15; i++) {
      setMod(14 - i, 8, ((bits >> i) & 1) != 0);
    }
    for (var i = 0; i < 8; i++) {
      setMod(size - 1 - i, 8, ((bits >> i) & 1) != 0);
    }
    for (var i = 8; i < 15; i++) {
      setMod(8, size - 15 + i, ((bits >> i) & 1) != 0);
    }
    setMod(8, size - 8, true);
  }

  static int _getPenaltyScore(List<bool> modules, int size) {
    var result = 0;

    // Rule 1: adjacent modules in row/column with same color.
    for (var y = 0; y < size; y++) {
      var runColor = modules[y * size];
      var runLen = 1;
      for (var x = 1; x < size; x++) {
        final color = modules[y * size + x];
        if (color == runColor) {
          runLen++;
          if (runLen == 5) {
            result += 3;
          } else if (runLen > 5) {
            result += 1;
          }
        } else {
          runColor = color;
          runLen = 1;
        }
      }
    }
    for (var x = 0; x < size; x++) {
      var runColor = modules[x];
      var runLen = 1;
      for (var y = 1; y < size; y++) {
        final color = modules[y * size + x];
        if (color == runColor) {
          runLen++;
          if (runLen == 5) {
            result += 3;
          } else if (runLen > 5) {
            result += 1;
          }
        } else {
          runColor = color;
          runLen = 1;
        }
      }
    }

    // Rule 2: 2x2 blocks of same color.
    for (var y = 0; y < size - 1; y++) {
      for (var x = 0; x < size - 1; x++) {
        final c = modules[y * size + x];
        if (c == modules[y * size + x + 1] &&
            c == modules[(y + 1) * size + x] &&
            c == modules[(y + 1) * size + x + 1]) {
          result += 3;
        }
      }
    }

    // Rule 3: finder-like patterns in rows/columns.
    int countFinderPatterns(List<int> runHistory) {
      final w = runHistory[1];
      if (w == 0 ||
          runHistory[2] != w ||
          runHistory[3] != 3 * w ||
          runHistory[4] != w ||
          runHistory[5] != w) {
        return 0;
      }
      var count = 0;
      if (runHistory[0] >= 4 * w && runHistory[6] >= w) {
        count++;
      }
      if (runHistory[6] >= 4 * w && runHistory[0] >= w) {
        count++;
      }
      return count;
    }

    for (var y = 0; y < size; y++) {
      final history = List<int>.filled(7, 0);
      var runColor = false;
      var runLen = 0;
      for (var x = 0; x < size; x++) {
        final color = modules[y * size + x];
        if (color == runColor) {
          runLen++;
        } else {
          for (var i = 6; i > 0; i--) {
            history[i] = history[i - 1];
          }
          history[0] = runLen;
          if (!color) {
            result += countFinderPatterns(history) * 40;
          }
          runColor = color;
          runLen = 1;
        }
      }
      for (var i = 6; i > 0; i--) {
        history[i] = history[i - 1];
      }
      history[0] = runLen;
      if (runColor) {
        result += countFinderPatterns(history) * 40;
      }
    }
    for (var x = 0; x < size; x++) {
      final history = List<int>.filled(7, 0);
      var runColor = false;
      var runLen = 0;
      for (var y = 0; y < size; y++) {
        final color = modules[y * size + x];
        if (color == runColor) {
          runLen++;
        } else {
          for (var i = 6; i > 0; i--) {
            history[i] = history[i - 1];
          }
          history[0] = runLen;
          if (!color) {
            result += countFinderPatterns(history) * 40;
          }
          runColor = color;
          runLen = 1;
        }
      }
      for (var i = 6; i > 0; i--) {
        history[i] = history[i - 1];
      }
      history[0] = runLen;
      if (runColor) {
        result += countFinderPatterns(history) * 40;
      }
    }

    // Rule 4: balance of dark modules.
    var darkCount = 0;
    for (final m in modules) {
      if (m) {
        darkCount++;
      }
    }
    final total = size * size;
    final k = ((darkCount * 20 - total * 10).abs() + total - 1) ~/ total - 1;
    if (k > 0) {
      result += k * 10;
    }
    return result;
  }
}
