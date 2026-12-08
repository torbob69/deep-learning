// Adegan 3D hanya ada di web; platform lain (dan tes) memakai pengganti kosong.
export 'office3d_native.dart' if (dart.library.js_interop) 'office3d_web.dart';
