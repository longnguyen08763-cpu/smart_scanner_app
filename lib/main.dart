import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

void main() {
  runApp(const SmartScannerApp());
}

class SmartScannerApp extends StatelessWidget {
  const SmartScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Scanner ML Kit',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const MainHomePage(),
    );
  }
}

// Model lưu lịch sử quét
class ScanRecord {
  final String type; // 'Văn bản' hoặc 'Mã QR/Barcode'
  final String content;
  final DateTime time;

  ScanRecord({required this.type, required this.content, required this.time});
}

class MainHomePage extends StatefulWidget {
  const MainHomePage({super.key});

  @override
  State<MainHomePage> createState() => _MainHomePageState();
}

class _MainHomePageState extends State<MainHomePage> {
  int _currentIndex = 0;
  final List<ScanRecord> _history = [];

  void _addHistory(String type, String content) {
    if (content.trim().isEmpty) return;
    setState(() {
      _history.insert(
        0,
        ScanRecord(type: type, content: content.trim(), time: DateTime.now()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      TextScannerTab(onScanned: (text) => _addHistory('Văn bản (OCR)', text)),
      BarcodeScannerTab(onScanned: (code) => _addHistory('Mã QR / Barcode', code)),
      HistoryTab(
        records: _history,
        onClear: () => setState(() => _history.clear()),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Scanner AI', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.document_scanner), label: 'Quét chữ'),
          NavigationDestination(icon: Icon(Icons.qr_code_scanner), label: 'Quét mã'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Lịch sử'),
        ],
      ),
    );
  }
}

// ==================== TAB 1: NHẬN DIỆN VĂN BẢN (OCR) ====================
class TextScannerTab extends StatefulWidget {
  final Function(String) onScanned;
  const TextScannerTab({super.key, required this.onScanned});

  @override
  State<TextScannerTab> createState() => _TextScannerTabState();
}

class _TextScannerTabState extends State<TextScannerTab> {
  String _extractedText = 'Chưa có dữ liệu. Hãy chọn hoặc chụp ảnh chứa văn bản.';
  String? _imagePath;
  bool _isProcessing = false;

  Future<void> _pickAndProcessImage(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile == null) return;

    setState(() {
      _imagePath = pickedFile.path;
      _isProcessing = true;
    });

    // Kiểm tra nếu đang chạy thử UI trên Web/Windows Desktop
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      await Future.delayed(const Duration(milliseconds: 600));
      const mockResult = '[Chế độ xem thử UI trên PC]\nCài lên iPhone 12 Pro Max hoặc máy ảo Android để chạy AI ML Kit thật.';
      setState(() {
        _extractedText = mockResult;
        _isProcessing = false;
      });
      widget.onScanned(mockResult);
      return;
    }

    try {
      final inputImage = InputImage.fromFilePath(pickedFile.path);
      final textRecognizer = TextRecognizer();
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);
      await textRecognizer.close();

      final result = recognizedText.text.isEmpty
          ? 'Không tìm thấy văn bản nào trong ảnh.'
          : recognizedText.text;

      setState(() {
        _extractedText = result;
        _isProcessing = false;
      });
      if (recognizedText.text.isNotEmpty) {
        widget.onScanned(recognizedText.text);
      }
    } catch (e) {
      setState(() {
        _extractedText = 'Lỗi xử lý ảnh: $e';
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _pickAndProcessImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Chụp ảnh'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _pickAndProcessImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Chọn thư viện'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_imagePath != null && !kIsWeb)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(File(_imagePath!), height: 180, fit: BoxFit.cover),
            ),
          const SizedBox(height: 16),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: _isProcessing
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(child: SelectableText(_extractedText)),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _extractedText));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đã sao chép văn bản!')),
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Sao chép kết quả'),
          ),
        ],
      ),
    );
  }
}

// ==================== TAB 2: QUÉT MÃ QR / BARCODE ====================
class BarcodeScannerTab extends StatefulWidget {
  final Function(String) onScanned;
  const BarcodeScannerTab({super.key, required this.onScanned});

  @override
  State<BarcodeScannerTab> createState() => _BarcodeScannerTabState();
}

class _BarcodeScannerTabState extends State<BarcodeScannerTab> {
  String _barcodeResult = 'Chọn hoặc chụp ảnh chứa mã QR / Mã vạch sản phẩm.';
  bool _isProcessing = false;

  Future<void> _scanBarcode(ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile == null) return;

    setState(() => _isProcessing = true);

    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      await Future.delayed(const Duration(milliseconds: 500));
      const mockCode = 'https://hutech.edu.vn (Dữ liệu mô phỏng trên PC)';
      setState(() {
        _barcodeResult = mockCode;
        _isProcessing = false;
      });
      widget.onScanned(mockCode);
      return;
    }

    try {
      final inputImage = InputImage.fromFilePath(pickedFile.path);
      final barcodeScanner = BarcodeScanner();
      final List<Barcode> barcodes = await barcodeScanner.processImage(inputImage);
      await barcodeScanner.close();

      if (barcodes.isEmpty) {
        setState(() {
          _barcodeResult = 'Không tìm thấy mã QR hoặc mã vạch nào.';
          _isProcessing = false;
        });
      } else {
        final buffer = StringBuffer();
        for (var barcode in barcodes) {
          buffer.writeln('• Loại: ${barcode.type.name}');
          buffer.writeln('  Nội dung: ${barcode.displayValue ?? "Không rõ"}');
        }
        final res = buffer.toString();
        setState(() {
          _barcodeResult = res;
          _isProcessing = false;
        });
        widget.onScanned(res);
      }
    } catch (e) {
      setState(() {
        _barcodeResult = 'Lỗi quét mã: $e';
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _scanBarcode(ImageSource.camera),
                  icon: const Icon(Icons.qr_code),
                  label: const Text('Chụp mã'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _scanBarcode(ImageSource.gallery),
                  icon: const Icon(Icons.image_search),
                  label: const Text('Chọn ảnh mã'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: _isProcessing
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      child: SelectableText(
                        _barcodeResult,
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== TAB 3: LỊCH SỬ ĐÃ QUÉT ====================
class HistoryTab extends StatelessWidget {
  final List<ScanRecord> records;
  final VoidCallback onClear;
  const HistoryTab({super.key, required this.records, required this.onClear});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return const Center(child: Text('Chưa có lịch sử quét nào.'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Tổng cộng: ${records.length} mục',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Xóa tất cả', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: records.length,
            itemBuilder: (context, index) {
              final item = records[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: ListTile(
                  leading: Icon(
                    item.type.contains('Văn bản') ? Icons.text_fields : Icons.qr_code,
                    color: Colors.indigo,
                  ),
                  title: Text(item.type, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(item.content, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: item.content));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã sao chép mục này!')),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}