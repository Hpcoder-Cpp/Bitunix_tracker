import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';

void main() {
  runApp(const BitunixApp());
}

class BitunixApp extends StatelessWidget {
  const BitunixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bitunix Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E1012),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFC5F43D),
          secondary: Color(0xFFC5F43D),
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: DashboardScreen(),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _apiKeyCtrl = TextEditingController();
  final TextEditingController _secretKeyCtrl = TextEditingController();

  Timer? _timer;
  List<dynamic> _positions = [];
  String _status = 'در انتظار ورود کلیدهای API...';
  bool _isRunning = false;
  DateTime? _lastUpdate;

  String _generateNonce([int length = 32]) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rand = Random.secure();
    return List.generate(length, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  String _generateSignature({
    required String nonce,
    required String timestamp,
    required String apiKey,
    required String secretKey,
    String queryParams = '',
    String body = '',
  }) {
    final digestStr = '$nonce$timestamp$apiKey$queryParams$body';
    final digest = sha256.convert(utf8.encode(digestStr)).toString();
    final signStr = '$digest$secretKey';
    return sha256.convert(utf8.encode(signStr)).toString();
  }

  Future<void> _fetchPositions() async {
    final apiKey = _apiKeyCtrl.text.trim();
    final secretKey = _secretKeyCtrl.text.trim();

    if (apiKey.isEmpty || secretKey.isEmpty) {
      setState(() => _status = 'لطفاً API Key و Secret Key را وارد کنید.');
      return;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final nonce = _generateNonce();
    final sign = _generateSignature(
      nonce: nonce,
      timestamp: timestamp,
      apiKey: apiKey,
      secretKey: secretKey,
    );

    final url = Uri.parse(
        'https://fapi.bitunix.com/api/v1/futures/position/get_pending_positions');

    try {
      final response = await http.get(url, headers: {
        'api-key': apiKey,
        'nonce': nonce,
        'timestamp': timestamp,
        'sign': sign,
        'Content-Type': 'application/json',
      }).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        if (json['code'] == 0) {
          setState(() {
            _positions = json['data'] ?? [];
            _status = 'متصل • به‌روزرسانی خودکار فعال';
            _lastUpdate = DateTime.now();
          });
        } else {
          setState(() => _status = 'خطای صرافی: ${json['msg']} (کد: ${json['code']})');
        }
      } else {
        setState(() => _status = 'خطای HTTP: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _status = 'خطای شبکه/اتصال: $e');
    }
  }

  void _toggleAutoRefresh() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() {
        _isRunning = false;
        _status = 'متوقف شده';
      });
    } else {
      _fetchPositions();
      _timer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchPositions());
      setState(() => _isRunning = true);
    }
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: const Color(0xFF1A1D21),
          title: const Text('تنظیمات API (فقط Read-Only)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _apiKeyCtrl,
                decoration: const InputDecoration(labelText: 'API Key'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _secretKeyCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Secret Key'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('بستن'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                if (!_isRunning) _toggleAutoRefresh();
              },
              child: const Text('ذخیره و شروع', style: TextStyle(color: Colors.black)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _apiKeyCtrl.dispose();
    _secretKeyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF16191D),
        title: const Text('داشبورد معاملات بیت‌یونیکس'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showSettingsDialog,
            tooltip: 'تنظیمات API',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: const Color(0xFF16191D),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _status,
                        style: TextStyle(
                          fontSize: 13,
                          color: _isRunning ? const Color(0xFFC5F43D) : Colors.amber,
                        ),
                      ),
                      if (_lastUpdate != null)
                        Text(
                          'آخرین دریافت: ${_lastUpdate!.hour}:${_lastUpdate!.minute.toString().padLeft(2, '0')}:${_lastUpdate!.second.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _toggleAutoRefresh,
                  icon: Icon(
                    _isRunning ? Icons.stop : Icons.play_arrow,
                    color: Colors.black,
                  ),
                  label: Text(
                    _isRunning ? 'توقف' : 'شروع (۳ ثانیه)',
                    style: const TextStyle(color: Colors.black),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _positions.isEmpty
                ? const Center(
                    child: Text(
                      'پوزیشن بازی وجود ندارد یا هنوز متصل نشده‌اید.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _positions.length,
                    itemBuilder: (ctx, i) {
                      final pos = _positions[i];
                      final symbol = pos['symbol'] ?? '-';
                      final side = pos['side'] ?? '-';
                      final qty = pos['qty'] ?? '0';
                      final entryPrice = pos['avgOpenPrice'] ?? pos['entryPrice'] ?? '0';
                      final unrealizedPnl = double.tryParse(pos['unrealizedPNL']?.toString() ?? '0') ?? 0;
                      final isProfit = unrealizedPnl >= 0;

                      return Card(
                        color: const Color(0xFF1A1D21),
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    symbol,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: side == 'BUY' || side == 'LONG'
                                          ? Colors.green.withOpacity(0.2)
                                          : Colors.red.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      side,
                                      style: TextStyle(
                                        color: side == 'BUY' || side == 'LONG'
                                            ? Colors.greenAccent
                                            : Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 20, color: Colors.white12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('حجم: $qty'),
                                  Text('قیمت ورود: $entryPrice'),
                                  Text(
                                    'PnL: ${unrealizedPnl.toStringAsFixed(2)} USDT',
                                    style: TextStyle(
                                      color: isProfit ? const Color(0xFFC5F43D) : Colors.redAccent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
