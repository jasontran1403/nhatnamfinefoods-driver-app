// lib/screens/home_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/app_provider.dart';
import '../models/models.dart';
import '../widgets/assignment_card.dart';
import '../widgets/status_bar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _refetchTimer;
  bool _isConnectError = false;
  // Track newly added assignment ids for animation
  final Set<int> _newAssignmentIds = {};
  final Map<int, Timer> _newBorderTimers = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _doFetch();
    });
    _startRefetchTimer();
  }

  @override
  void dispose() {
    _refetchTimer?.cancel();
    for (final t in _newBorderTimers.values) t.cancel();
    super.dispose();
  }

  void _startRefetchTimer() {
    _refetchTimer?.cancel();
    _refetchTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      final provider = context.read<AppProvider>();
      // Only refetch when not actively delivering
      if (provider.activeAssignment?.isActive != true) {
        _doFetch();
      }
    });
  }

  Future<void> _doFetch() async {
    final provider = context.read<AppProvider>();
    final prevIds = provider.assignments.map((a) => a.id).toSet();

    final success = await provider.loadAssignments();

    if (!mounted) return;

    // Chỉ hiện lỗi kết nối khi thực sự không gọi được API
    // KHÔNG set error khi list rỗng (rỗng = chưa được assign, bình thường)
    if (!success) {
      setState(() => _isConnectError = true);
    } else {
      setState(() => _isConnectError = false); // reset khi thành công

      final newIds = provider.assignments
          .map((a) => a.id)
          .where((id) => !prevIds.contains(id))
          .toSet();

      if (newIds.isNotEmpty) {
        setState(() => _newAssignmentIds.addAll(newIds));
        for (final id in newIds) {
          _newBorderTimers[id]?.cancel();
          _newBorderTimers[id] = Timer(const Duration(seconds: 10), () {
            if (mounted) setState(() => _newAssignmentIds.remove(id));
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1A237E),
        title: Consumer<AppProvider>(
          builder: (_, p, __) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Đơn hàng', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
              Text(p.user?.fullName ?? '', style: const TextStyle(fontSize: 12, color: Colors.white60)),
            ],
          ),
        ),
        actions: [
          Consumer<AppProvider>(
            builder: (_, p, __) => Row(
              children: [
                // Battery
                Icon(
                  p.batteryLevel > 50 ? Icons.battery_full : p.batteryLevel > 20 ? Icons.battery_3_bar : Icons.battery_1_bar,
                  size: 16, color: p.batteryLevel > 20 ? Colors.white : Colors.redAccent,
                ),
                Text(' ${p.batteryLevel}%', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                const SizedBox(width: 6),
                // Connection (only when delivering)
                if (p.activeAssignment?.isActive == true)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.isConnected ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(p.isConnected ? Icons.wifi : Icons.wifi_off, size: 13,
                            color: p.isConnected ? Colors.greenAccent : Colors.redAccent),
                        const SizedBox(width: 3),
                        Text(p.isConnected ? 'Online' : 'Offline',
                            style: TextStyle(fontSize: 11, color: p.isConnected ? Colors.greenAccent : Colors.redAccent)),
                      ],
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.logout, size: 20, color: Colors.white70),
                  onPressed: () async {
                    await context.read<AppProvider>().logout();
                    if (mounted) Navigator.pushReplacementNamed(context, '/login');
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: Consumer<AppProvider>(
        builder: (ctx, provider, _) {
          if (provider.isLoading && provider.assignments.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          // Connection error & no data
          if (_isConnectError && provider.assignments.where((a) => a.status == 'PENDING' || a.status == 'ACTIVE').isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 56, color: Colors.redAccent),
                  const SizedBox(height: 16),
                  const Text('Không thể kết nối server', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87)),
                  const SizedBox(height: 6),
                  const Text('Đang thử lại mỗi 3 giây...', style: TextStyle(fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: _doFetch,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Thử lại ngay'),
                  ),
                ],
              ),
            );
          }

          if (provider.assignments.where((a) => a.status == 'PENDING' || a.status == 'ACTIVE').isEmpty && !_isConnectError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.inbox_outlined, size: 56, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('Chưa có đơn hàng nào', style: TextStyle(color: Colors.grey, fontSize: 15)),
                  const SizedBox(height: 6),
                  const Text('Đang tự động kiểm tra mỗi 3 giây', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // Active status bar
              if (provider.activeAssignment?.isActive == true) ...[
                ActiveStatusBar(provider: provider),
                const SizedBox(height: 12),
              ],
              // Chỉ hiện PENDING và ACTIVE, ẩn COMPLETED
              ...provider.assignments
                  .where((a) => a.status == 'PENDING' || a.status == 'ACTIVE')
                  .map((assignment) {
                final isNew = _newAssignmentIds.contains(assignment.id);
                return _AnimatedCard(
                  key: ValueKey(assignment.id),
                  isNew: isNew,
                  child: AssignmentCard(
                    assignment: assignment,
                    isActive: assignment.id == provider.activeAssignment?.id,
                    onStart: () => _startDelivery(provider, assignment.id),
                    onCompleteOrder: (orderId) => provider.completeOrder(orderId),
                    onComplete: () => _completeAssignment(provider, assignment.id),
                  ),
                );
              }),
              // Nếu không có chuyến active/pending
              if (provider.assignments.where((a) => a.status == 'PENDING' || a.status == 'ACTIVE').isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 60),
                    child: Column(
                      children: [
                        const Icon(Icons.inbox_outlined, size: 56, color: Colors.grey),
                        const SizedBox(height: 16),
                        const Text('Chưa có đơn hàng nào', style: TextStyle(color: Colors.grey, fontSize: 15)),
                        const SizedBox(height: 6),
                        const Text('Đang tự động kiểm tra mỗi 3 giây', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _startDelivery(AppProvider provider, int assignmentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Bắt đầu giao hàng?'),
        content: const Text('App sẽ tự động gửi vị trí về server mỗi 30 giây.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Huỷ')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1A237E)),
            child: const Text('Bắt đầu'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.startDelivery(assignmentId);
      if (provider.error != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.error!), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _completeAssignment(AppProvider provider, int assignmentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Kết thúc chuyến?'),
        content: const Text('Xác nhận đã giao tất cả đơn hàng và kết thúc chuyến này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Chưa')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Kết thúc'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await provider.completeAssignment(assignmentId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Chuyến giao hoàn thành!'), backgroundColor: Colors.green),
        );
      }
    }
  }
}

// ── Animated card wrapper ─────────────────────────────────────────────────────
class _AnimatedCard extends StatefulWidget {
  final Widget child;
  final bool isNew;
  const _AnimatedCard({super.key, required this.child, required this.isNew});

  @override
  State<_AnimatedCard> createState() => _AnimatedCardState();
}

class _AnimatedCardState extends State<_AnimatedCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _slide = Tween<Offset>(begin: const Offset(0, -0.3), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _fade = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    if (widget.isNew) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: widget.isNew
              ? BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF1A237E), width: 2),
            boxShadow: [BoxShadow(color: const Color(0xFF1A237E).withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 4))],
          )
              : null,
          child: widget.child,
        ),
      ),
    );
  }
}