import 'package:flutter/material.dart';

import 'admin_online_orders_screen.dart';

/// Совместимость: каталог перенесён в [JewelryAdminDashboard], заказы — в shell.
@Deprecated('Открывайте AdminWebShell с разделом «Онлайн-заказы»')
class AdminPanelScreen extends StatelessWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminOnlineOrdersScreen();
  }
}