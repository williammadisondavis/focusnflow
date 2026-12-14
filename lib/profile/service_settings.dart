import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../backend/app_backend.dart';
import '../services/live_services.dart';
import 'demo_avatar.dart';

class ServiceSettings extends StatefulWidget {
  const ServiceSettings({super.key, required this.uid});
  final String uid;
  @override
  State<ServiceSettings> createState() => _ServiceSettingsState();
}

class _ServiceSettingsState extends State<ServiceSettings> {
  Uint8List? _avatar, _retryBytes;
  String _retryType = 'image/png';
  double? _progress;
  String? _message;
  bool _busy = false;
  StreamSubscription<TaskSnapshot>? _upload;
  Reference get _ref =>
      AppBackend.storage.ref('users/${widget.uid}/profile/avatar');
  @override
  void initState() {
    super.initState();
    _download();
  }

  @override
  void dispose() {
    _upload?.cancel();
    super.dispose();
  }

  Future<bool> _download() async {
    try {
      final bytes = await _ref
          .getData(5 * 1024 * 1024)
          .timeout(const Duration(seconds: 12));
      if (mounted) {
        setState(() {
          _avatar = bytes;
        });
      }
      return bytes != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _put(Uint8List bytes, String contentType) async {
    if (bytes.length > 5 * 1024 * 1024) {
      setState(() {
        _message = 'Image must be at most 5 MB.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0;
      _message = null;
      _retryBytes = bytes;
      _retryType = contentType;
    });
    try {
      final task = _ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      await _upload?.cancel();
      _upload = task.snapshotEvents.listen((snapshot) {
        if (mounted) {
          setState(() {
            _progress = snapshot.totalBytes == 0
                ? 0
                : snapshot.bytesTransferred / snapshot.totalBytes;
          });
        }
      }, onError: (Object error) {});
      await task;
      final downloaded = await _download();
      if (mounted) {
        setState(() {
          _message = downloaded
              ? 'Profile image uploaded and downloaded.'
              : 'Image uploaded; download not confirmed.';
          _retryBytes = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message =
              'Upload failed. Check connection and Storage rules, then retry.';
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

  Future<void> _pick() async {
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image == null) {
        return;
      }
      final name = image.name.toLowerCase();
      final type = name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
          ? 'image/webp'
          : name.endsWith('.jpg') || name.endsWith('.jpeg')
          ? 'image/jpeg'
          : null;
      if (type == null) {
        if (mounted) {
          setState(() {
            _message = 'Choose PNG, JPEG or WebP.';
          });
        }
        return;
      }
      await _put(await image.readAsBytes(), type);
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Image selection failed or permission was denied.';
        });
      }
    }
  }

  Future<void> _enableNotifications() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        if (mounted) {
          setState(() {
            _message = 'Notification permission was not granted.';
          });
        }
        return;
      }
      await LiveServices.saveToken(
        widget.uid,
        await FirebaseMessaging.instance.getToken(),
      );
      if (mounted) {
        setState(() {
          _message = 'Notification permission and device token registered.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Notifications could not be enabled. Check the live project and connection.';
        });
      }
    }
  }

  Future<void> _topics(bool subscribe) async {
    try {
      final preferences = await AppBackend.firestore
          .doc('users/${widget.uid}/private/preferences')
          .get();
      final courses = subscribe
          ? (preferences.data()?['courseIds'] as List? ?? [])
          : ['cs101', 'cs201', 'cs301'];
      for (final course in courses) {
        if (subscribe) {
          await FirebaseMessaging.instance.subscribeToTopic('course_$course');
        } else {
          await FirebaseMessaging.instance.unsubscribeFromTopic(
            'course_$course',
          );
        }
      }
      if (mounted) {
        setState(() {
          _message = subscribe
              ? 'Subscribed to saved-course announcements.'
              : 'Unsubscribed from course announcements.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Topic change failed. Retry after reconnect.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Divider(),
      Text('Profile image', style: Theme.of(context).textTheme.titleLarge),
      if (_avatar != null)
        Image.memory(
          _avatar!,
          height: 100,
          width: 100,
          errorBuilder: (context, error, stack) =>
              const Text('Image could not be displayed.'),
        ),
      if (_progress != null) LinearProgressIndicator(value: _progress),
      TextButton(
        onPressed: _busy ? null : _pick,
        child: const Text('Choose profile image'),
      ),
      TextButton(
        onPressed: _busy
            ? null
            : () => _put(base64Decode(demoAvatarBase64), 'image/png'),
        child: const Text('Upload demo avatar'),
      ),
      if (_retryBytes != null && !_busy)
        TextButton(
          onPressed: () => _put(_retryBytes!, _retryType),
          child: const Text('Retry upload'),
        ),
      if (_message != null) Text(_message!),
      const Divider(),
      Text('App services', style: Theme.of(context).textTheme.titleLarge),
      if (AppBackend.local)
        const Text(
          'Storage runs locally. Remote Config, Analytics, Crashlytics and device push require the live project.',
        )
      else ...[
        TextButton(
          onPressed: _enableNotifications,
          child: const Text('Enable notifications'),
        ),
        TextButton(
          onPressed: () => _topics(true),
          child: const Text('Subscribe to course announcements'),
        ),
        TextButton(
          onPressed: () => _topics(false),
          child: const Text('Unsubscribe from course announcements'),
        ),
        TextButton(
          onPressed: () async {
            final result = await LiveServices.refreshConfig();
            if (mounted) {
              setState(() {
                _message = result;
              });
            }
          },
          child: const Text('Refresh Remote Config theme'),
        ),
        TextButton(
          onPressed: () async {
            await LiveServices.event('profile_view');
            if (mounted) {
              setState(() {
                _message =
                    'Analytics event requested. Verify receipt in the console.';
              });
            }
          },
          child: const Text('Record profile event'),
        ),
        TextButton(
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Test Crashlytics'),
                content: const Text(
                  'This intentionally closes the app. Restart it to upload the crash report.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Crash app'),
                  ),
                ],
              ),
            );
            if (confirm == true) {
              FirebaseCrashlytics.instance.crash();
            }
          },
          child: const Text('Force test crash'),
        ),
      ],
    ],
  );
}
