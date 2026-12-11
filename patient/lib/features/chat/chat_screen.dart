import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

class _SampleThread {
  const _SampleThread({
    required this.name,
    required this.role,
    required this.lastMessage,
    required this.time,
    required this.messages,
  });

  final String name;
  final String role;
  final String lastMessage;
  final String time;
  final List<({bool fromPatient, String text, String time})> messages;
}

/// UI-only Care Messages Preview (P11) with explicit prototype banner & disabled input.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  int? _selectedThreadIdx;

  static const List<_SampleThread> _threads = <_SampleThread>[
    _SampleThread(
      name: 'Dr. Ayesha Khan (Demo)',
      role: 'General Physician · Lahore',
      lastMessage: 'Please keep previous prescription ready for the visit.',
      time: '10:15 AM',
      messages: <({bool fromPatient, String text, String time})>[
        (
          fromPatient: true,
          text: 'Assalam-o-Alaikum Doctor, my mother has mild fever since yesterday.',
          time: '10:10 AM',
        ),
        (
          fromPatient: false,
          text: 'Wa-Alaikum-Assalam. Please keep previous prescription ready for the visit.',
          time: '10:15 AM',
        ),
      ],
    ),
    _SampleThread(
      name: 'Nurse Sana Tariq (Demo)',
      role: 'Home Care Nurse · Karachi',
      lastMessage: 'Arriving at 4:00 PM as confirmed in your booking.',
      time: 'Yesterday',
      messages: <({bool fromPatient, String text, String time})>[
        (
          fromPatient: false,
          text: 'Arriving at 4:00 PM as confirmed in your booking.',
          time: 'Yesterday',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final _SampleThread? active = _selectedThreadIdx != null
        ? _threads[_selectedThreadIdx!]
        : null;

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: active != null ? active.name : HomigoStrings.tr(lang, 'nav_chat'),
        showBack: true,
        leading: active != null
            ? IconButton(
                tooltip: HomigoStrings.tr(lang, 'back'),
                onPressed: () => setState(() => _selectedThreadIdx = null),
                icon: Icon(
                  lang == LanguageCode.ur
                      ? LucideIcons.arrowRight
                      : LucideIcons.arrowLeft,
                ),
              )
            : null,
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: HomigoDisclaimerBanner(
              text: HomigoStrings.tr(lang, 'chat_demo_banner'),
            ),
          ),
          Expanded(
            child: active == null
                ? ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: _threads.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (BuildContext ctx, int i) {
                      final _SampleThread t = _threads[i];
                      return HomigoCard(
                        onTap: () => setState(() => _selectedThreadIdx = i),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 48,
                              height: 48,
                              decoration: const BoxDecoration(
                                color: HomigoColors.tealTint,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                LucideIcons.stethoscope,
                                size: 22,
                                color: HomigoColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          t.name,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                      ),
                                      Text(
                                        t.time,
                                        style: Theme.of(ctx)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: HomigoColors.slate),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    t.role,
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: HomigoColors.primary),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    t.lastMessage,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: HomigoColors.slate),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  )
                : Column(
                    children: <Widget>[
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                          itemCount: active.messages.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (BuildContext ctx, int i) {
                            final m = active.messages[i];
                            return Align(
                              alignment: m.fromPatient
                                  ? AlignmentDirectional.centerEnd
                                  : AlignmentDirectional.centerStart,
                              child: Container(
                                constraints:
                                    const BoxConstraints(maxWidth: 280),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: m.fromPatient
                                      ? HomigoColors.primary
                                      : HomigoColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: m.fromPatient
                                      ? null
                                      : Border.all(color: HomigoColors.line),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      m.text,
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: m.fromPatient
                                                ? Colors.white
                                                : HomigoColors.ink,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      m.time,
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontSize: 10,
                                            color: m.fromPatient
                                                ? Colors.white
                                                    .withValues(alpha: 0.78)
                                                : HomigoColors.slate,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                          decoration: const BoxDecoration(
                            color: HomigoColors.surface,
                            border: Border(
                              top: BorderSide(color: HomigoColors.line),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: TextField(
                                  enabled: false,
                                  decoration: InputDecoration(
                                    hintText: HomigoStrings.tr(
                                        lang, 'chat_input_disabled'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const IconButton(
                                onPressed: null,
                                icon: Icon(LucideIcons.send),
                              ),
                            ],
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
}
