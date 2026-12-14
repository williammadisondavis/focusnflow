import 'package:cloud_functions/cloud_functions.dart';

import 'app_backend.dart';

Future<String?> campusCall(String name, Map<String, dynamic> data) async {
  try {
    await AppBackend.functions
        .httpsCallable(
          name,
          options: HttpsCallableOptions(timeout: const Duration(seconds: 15)),
        )
        .call<dynamic>(data);
    return null;
  } on FirebaseFunctionsException catch (error) {
    return error.message ?? 'Request failed. Check your connection and retry.';
  } catch (_) {
    return 'Unable to reach the server. Check your connection and retry.';
  }
}
