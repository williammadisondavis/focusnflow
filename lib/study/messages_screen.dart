import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../backend/app_backend.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.groupId, required this.uid});
  final String groupId;
  final String uid;
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _message;
  DocumentReference<Map<String, dynamic>>? _pending;
  late final _messages = AppBackend.firestore
      .collection('groups')
      .doc(widget.groupId)
      .collection('messages');
  late final _stream = _messages
      .orderBy('createdAt')
      .orderBy(FieldPath.documentId)
      .limitToLast(100)
      .snapshots(includeMetadataChanges: true);
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || text.length > 1000) {
      setState(() {
        _message = 'Write between 1 and 1000 characters.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final retrying = _pending != null;
    final reference = _pending ?? _messages.doc();
    _pending = reference;
    try {
      final existing = retrying
          ? await reference
                .get(const GetOptions(source: Source.server))
                .timeout(const Duration(seconds: 12))
          : null;
      if (existing?.exists != true) {
        await reference
            .set({
              'senderId': widget.uid,
              'text': text,
              'createdAt': FieldValue.serverTimestamp(),
              'deletedAt': null,
              'clientRequestId': reference.id,
            })
            .timeout(const Duration(seconds: 12));
      }
      if (mounted) {
        setState(() {
          _pending = null;
          _text.clear();
          _message = 'Message confirmed by server.';
        });
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _message = 'Still awaiting the server. Reconnect, then check this send; do not start a duplicate message.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Message not confirmed. Restore membership/connection, then check this send again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _delete(
    DocumentReference<Map<String, dynamic>> reference,
  ) async {
    try {
      await reference
          .update({'text': '', 'deletedAt': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Deletion not confirmed. Check connection and membership; it may still sync.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text(
                    'Messages unavailable. You may have been removed, or the connection failed.',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final documents = [...snapshot.data!.docs]
                ..sort((a, b) {
                  if (a.metadata.hasPendingWrites !=
                      b.metadata.hasPendingWrites) {
                    return a.metadata.hasPendingWrites ? 1 : -1;
                  }
                  final aTime =
                      (a.data()['createdAt'] as Timestamp?)
                          ?.millisecondsSinceEpoch ??
                      0;
                  final bTime =
                      (b.data()['createdAt'] as Timestamp?)
                          ?.millisecondsSinceEpoch ??
                      0;
                  final order = aTime.compareTo(bTime);
                  return order == 0 ? a.id.compareTo(b.id) : order;
                });
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (snapshot.data!.metadata.isFromCache)
                    const Text(
                      'Cached messages · permissions rechecked after reconnect',
                    ),
                  if (documents.isEmpty) const Text('No messages yet.'),
                  for (final doc in documents)
                    Card(
                      child: ListTile(
                        title: Text(
                          doc.data()['deletedAt'] != null
                              ? '[Message deleted]'
                              : doc.data()['text'] as String? ?? '',
                        ),
                        subtitle: Text(
                          '${doc.data()['senderId'] == widget.uid ? 'You' : 'Group member'} · ${doc.metadata.hasPendingWrites ? 'Pending' : 'Confirmed'}',
                        ),
                        trailing:
                            doc.data()['senderId'] == widget.uid &&
                                doc.data()['deletedAt'] == null &&
                                !doc.metadata.hasPendingWrites
                            ? IconButton(
                                tooltip: 'Delete message',
                                onPressed: () => _delete(doc.reference),
                                icon: const Icon(Icons.delete_outline),
                              )
                            : null,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              if (_message != null) Text(_message!),
              TextField(
                controller: _text,
                enabled: !_busy && _pending == null,
                maxLength: 1000,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  border: OutlineInputBorder(),
                ),
              ),
              FilledButton(
                onPressed: _busy ? null : _send,
                child: Text(
                  _pending == null ? 'Send message' : 'Check pending send',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
