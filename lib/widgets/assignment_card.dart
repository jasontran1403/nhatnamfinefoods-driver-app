// lib/widgets/assignment_card.dart
import 'package:flutter/material.dart';
import '../models/models.dart';
import 'package:intl/intl.dart';

final _currencyFmt = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');

class AssignmentCard extends StatelessWidget {
  final AssignmentModel assignment;
  final bool isActive;
  final VoidCallback onStart;
  final Function(int) onCompleteOrder;
  final VoidCallback onComplete;

  const AssignmentCard({
    super.key,
    required this.assignment,
    required this.isActive,
    required this.onStart,
    required this.onCompleteOrder,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _headerColor.withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: _headerColor, borderRadius: BorderRadius.circular(8)),
                  child: Icon(_headerIcon, color: Colors.white, size: 14),
                ),
                const SizedBox(width: 10),
                Text('Chuyến #${assignment.id}',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: _headerColor)),
                const Spacer(),
                _StatusBadge(status: assignment.status),
              ],
            ),
          ),

          // Orders
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${assignment.orders.length} điểm giao',
                    style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)),
                const SizedBox(height: 10),
                ...assignment.orders.map((order) => _OrderTile(
                  order: order,
                  isDelivering: isActive,
                  onComplete: () => onCompleteOrder(order.id),
                )),

                const SizedBox(height: 12),

                // Action button
                if (assignment.isPending)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onStart,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('BẮT ĐẦU GIAO HÀNG', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1A237E),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),

                if (isActive && assignment.pendingOrderCount == 0)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onComplete,
                      icon: const Icon(Icons.check_circle_rounded, size: 18),
                      label: const Text('KẾT THÚC CHUYẾN', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color get _headerColor {
    switch (assignment.status) {
      case 'ACTIVE': return const Color(0xFF1A237E);
      case 'COMPLETED': return Colors.green.shade600;
      default: return Colors.orange.shade700;
    }
  }

  IconData get _headerIcon {
    switch (assignment.status) {
      case 'ACTIVE': return Icons.directions_car_rounded;
      case 'COMPLETED': return Icons.check_circle_rounded;
      default: return Icons.pending_actions_rounded;
    }
  }
}

// ── Order tile ────────────────────────────────────────────────────────────────
class _OrderTile extends StatelessWidget {
  final OrderModel order;
  final bool isDelivering;
  final VoidCallback onComplete;

  const _OrderTile({required this.order, required this.isDelivering, required this.onComplete});

  @override
  Widget build(BuildContext context) {
    final isDone = order.isCompleted;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDone ? Colors.green.shade50 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDone ? Colors.green.shade100 : Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: isDone ? Colors.green.shade400 : const Color(0xFF1A237E),
                child: isDone
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : Text('${order.orderIndex + 1}',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.recipientName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    if (order.recipientPhone.isNotEmpty)
                      Text(order.recipientPhone, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
              Text(_currencyFmt.format(order.amountToCollect),
                  style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w700, fontSize: 14)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on_rounded, size: 13, color: Colors.redAccent),
              const SizedBox(width: 4),
              Expanded(
                child: Text(order.deliveryAddress, style: const TextStyle(fontSize: 12, color: Colors.black87),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          if (order.orderNote != null && order.orderNote!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.notes_rounded, size: 13, color: Colors.orange),
                const SizedBox(width: 4),
                Expanded(child: Text(order.orderNote!, style: const TextStyle(fontSize: 12, color: Colors.orange))),
              ],
            ),
          ],
          if (isDelivering && !isDone) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      title: const Text('Xác nhận giao hàng?'),
                      content: Text('Xác nhận đã giao thành công cho ${order.recipientName}?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Huỷ')),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: FilledButton.styleFrom(backgroundColor: Colors.green.shade600),
                          child: const Text('Đã giao'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) onComplete();
                },
                icon: const Icon(Icons.check_rounded, size: 15),
                label: const Text('Đã giao thành công', style: TextStyle(fontSize: 13)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.green.shade700,
                  side: BorderSide(color: Colors.green.shade400),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
          if (isDone && order.completedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Đã giao lúc ${DateFormat('HH:mm dd/MM').format(order.completedAt!)}',
                  style: TextStyle(color: Colors.green.shade600, fontSize: 11)),
            ),
        ],
      ),
    );
  }
}

// ── Status badge ──────────────────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    String label;
    Color bg, fg;
    switch (status) {
      case 'ACTIVE':
        label = '● Đang giao'; bg = Colors.green.shade100; fg = Colors.green.shade700;
        break;
      case 'COMPLETED':
        label = '✓ Xong'; bg = Colors.grey.shade100; fg = Colors.grey.shade600;
        break;
      default:
        label = '⏳ Chờ'; bg = Colors.orange.shade50; fg = Colors.orange.shade700;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}