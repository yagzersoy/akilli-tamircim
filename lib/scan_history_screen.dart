import 'package:flutter/material.dart';
import 'scan_history_service.dart';

/// Geçmiş taramalar ekranı — önceki AI tarama sonuçlarını listeler
class ScanHistoryScreen extends StatefulWidget {
  const ScanHistoryScreen({super.key});

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryScreenState();
}

class _ScanHistoryScreenState extends State<ScanHistoryScreen> {
  List<ScanRecord> _records = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    final records = await ScanHistoryService.getHistory();
    setState(() {
      _records = records;
      _isLoading = false;
    });
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF151A26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Geçmişi Temizle', style: TextStyle(color: Colors.white)),
        content: const Text('Tüm tarama geçmişi silinecek. Emin misiniz?', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Temizle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ScanHistoryService.clearAll();
      await _loadHistory();
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 60) return '${diff.inMinutes} dakika önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';

    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Geçmiş Taramalar'),
        actions: [
          if (_records.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
              onPressed: _clearAll,
              tooltip: 'Tümünü Temizle',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.cyanAccent))
          : _records.isEmpty
              ? _buildEmptyState()
              : _buildHistoryList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 80, color: Colors.grey.withValues(alpha: 0.4)),
          const SizedBox(height: 20),
          const Text('Henüz Tarama Yapılmadı', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white54)),
          const SizedBox(height: 10),
          const Text('Hızlı tarama yaparak geçmişinizi oluşturun', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _records.length,
      itemBuilder: (context, index) {
        final record = _records[index];
        bool isMoto = record.vehicleType == 'motosiklet';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF151A26),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (isMoto ? Colors.orangeAccent : const Color(0xFF007BFF)).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isMoto ? Icons.two_wheeler : Icons.directions_car,
                  color: isMoto ? Colors.orangeAccent : const Color(0xFF007BFF),
                ),
              ),
              title: Text(record.displayName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Row(
                children: [
                  Icon(Icons.access_time, size: 13, color: Colors.grey.withValues(alpha: 0.7)),
                  const SizedBox(width: 4),
                  Text(_formatDate(record.scannedAt), style: TextStyle(color: Colors.grey.withValues(alpha: 0.7), fontSize: 12)),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('${record.issues.length} arıza', style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              iconColor: Colors.grey,
              collapsedIconColor: Colors.grey,
              children: [
                ...record.issues.map((issue) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B111E),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            issue.severity == 'yüksek' ? Icons.warning : Icons.warning_amber_rounded,
                            color: issue.severity == 'yüksek' ? Colors.redAccent : (issue.severity == 'orta' ? Colors.orange : Colors.yellow),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(issue.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(issue.description, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.build, color: Colors.greenAccent, size: 14),
                          const SizedBox(width: 6),
                          Expanded(child: Text(issue.solution, style: const TextStyle(color: Colors.greenAccent, fontSize: 12))),
                        ],
                      ),
                    ],
                  ),
                )),
                // Tarama sil butonu
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 16),
                    label: const Text('Bu Taramayı Sil', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                    onPressed: () async {
                      await ScanHistoryService.deleteScan(record.id);
                      await _loadHistory();
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
