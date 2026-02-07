// lib/core/notifications/notification_inbox_screen.dart
import 'package:flutter/material.dart';

import 'notification_store.dart';

class NotificationInboxScreen extends StatelessWidget {
  const NotificationInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: NotificationStore.instance,
      builder: (_, __) {
        final items = NotificationStore.instance.items;

        return Scaffold(
          appBar: AppBar(
            title: const Text("Notifications"),
            actions: [
              TextButton(
                onPressed: items.isEmpty
                    ? null
                    : () => NotificationStore.instance.markAllRead(),
                child: const Text("Mark all read"),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: items.isEmpty
              ? const Center(
                  child: Text("No notifications in the last 7 days."),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final n = items[i];

                    return Card(
                      child: ListTile(
                        leading: Icon(
                          n.isRead ? Icons.notifications : Icons.circle,
                          size: n.isRead ? 24 : 12,
                        ),
                        title: Text(
                          n.title,
                          style: TextStyle(
                            fontWeight: n.isRead
                                ? FontWeight.w600
                                : FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(n.message),
                        onTap: () {
                          // mark read on tap
                          NotificationStore.instance.markRead(n.id);
                        },
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
