import 'package:flutter/material.dart';

import '../providers/announcement_provider.dart';

class TransportAnnouncementCard extends StatelessWidget {
  const TransportAnnouncementCard({super.key, required this.provider});

  final AnnouncementProvider provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.notifications_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'KM18 Service Announcements',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh announcements',
                      onPressed: provider.isLoading
                          ? null
                          : () => provider.refresh(),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (provider.isFromCache &&
                    !provider.isLoading &&
                    !provider.hasError)
                  const Text(
                    'Showing saved announcements. Data may be outdated.',
                  ),
                if (provider.isLoading)
                  const LinearProgressIndicator()
                else if (provider.hasError)
                  Text(provider.error!)
                else if (!provider.hasLoaded)
                  const Text('Check for service announcements.')
                else if (provider.isEmpty && provider.isFromCache)
                  const Text(
                    'No announcements in saved data. Live status unavailable.',
                  )
                else if (provider.isEmpty)
                  const Text('No active announcements reported.')
                else
                  for (final announcement in provider.announcements)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(),
                          Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: theme.colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  announcement.type,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(announcement.message),
                          const SizedBox(height: 6),
                          Text(
                            'Updated: ${announcement.updatedAt}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 8),
                Text(
                  'Source: Third-party transport API. '
                  'Verify service changes with IETT.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
