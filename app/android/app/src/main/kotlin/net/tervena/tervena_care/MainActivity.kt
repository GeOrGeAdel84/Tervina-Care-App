package net.tervena.tervena_care

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (not FlutterActivity) is required by local_auth so the fingerprint
// prompt can be shown. Everything else in the app behaves the same.
class MainActivity : FlutterFragmentActivity()
