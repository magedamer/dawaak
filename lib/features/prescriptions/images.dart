import 'dart:io';

import 'package:path/path.dart' as p;

/// Prescription photos live in app-private storage; the database keeps file names only.
Directory imageFolder(String dataDir) => Directory(p.join(dataDir, 'prescriptions'))..createSync(recursive: true);
File imageFile(String dataDir, String name) => File(p.join(imageFolder(dataDir).path, p.basename(name)));
