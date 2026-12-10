// Di web tombol Google harus digambar oleh skrip Google sendiri (renderButton); platform lain memakai tombol biasa.
export 'google_button_native.dart' if (dart.library.js_interop) 'google_button_web.dart';
