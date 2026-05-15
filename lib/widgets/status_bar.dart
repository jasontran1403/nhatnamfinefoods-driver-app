// lib/widgets/status_bar.dart
import 'package:flutter/material.dart';
import '../services/app_provider.dart';

class ActiveStatusBar extends StatelessWidget {
  final AppProvider provider;
  const ActiveStatusBar({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1A237E), Color(0xFF283593)]),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: const Color(0xFF1A237E).withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.navigation_rounded, color: Colors.greenAccent, size: 16),
              const SizedBox(width: 6),
              const Text('ĐANG GIAO HÀNG', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: 0.8)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: provider.isConnected ? Colors.greenAccent.withOpacity(0.15) : Colors.red.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(provider.isConnected ? Icons.wifi : Icons.wifi_off, size: 12,
                        color: provider.isConnected ? Colors.greenAccent : Colors.redAccent),
                    const SizedBox(width: 4),
                    Text(provider.isConnected ? 'Online' : 'Offline',
                        style: TextStyle(color: provider.isConnected ? Colors.greenAccent : Colors.redAccent, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Stat(
                icon: Icons.battery_charging_full_rounded,
                label: 'Pin dùng',
                // Tính từ lúc bắt đầu đến hiện tại
                value: '${provider.batteryUsed}%',
                color: provider.batteryUsed > 30 ? Colors.orange : Colors.greenAccent,
              ),
              _Stat(
                icon: Icons.data_usage_rounded,
                label: 'Băng thông',
                value: provider.bandwidthUsed,
                color: Colors.lightBlueAccent,
              ),
              _Stat(
                icon: Icons.battery_full_rounded,
                label: 'Pin còn',
                value: '${provider.batteryLevel}%',
                color: provider.batteryLevel > 20 ? Colors.greenAccent : Colors.redAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _Stat({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 14)),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ],
    );
  }
}