// lib/main.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:saf_util/saf_util.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saf_util/saf_util_platform_interface.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import "package:managefile/file.dart";
import "package:managefile/file_explorer.dart";

void main() => runApp(MaterialApp(home: MyApp()));

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final SafUtil _safUtil = SafUtil();
  final SafStream _safStream = SafStream();

  SafDocumentFile? _pickedDir; // dossier choisi SAF
  SafDocumentFile? _lastFile;  // dernier fichier SAF
  Directory? _pickeDirLegacy;
  // String? _lastFilePath;       // chemin direct pour Android <10
  String? _lastFileLegacy;
  String _fileContent = '';
  int _androidVersion = 30;    // valeur par défaut

  @override
  void initState() {
    super.initState();
    _initAndroidVersion();
  }

  Future<void> _initAndroidVersion() async {
    final info = await DeviceInfoPlugin().androidInfo;
    _androidVersion = info.version.sdkInt;
    await _restoreLastFile();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cross-Android File Example')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
                child: const Text('Create "hello" file'),
                onPressed: () => _createHelloFile(context)),
            const SizedBox(height: 8),
            ElevatedButton(
                child: const Text('Open file'),
                onPressed: () => _openFile(context)),
            const SizedBox(height: 8),
            ElevatedButton(
                child: const Text('Delete last file'),
                onPressed: _deleteLastFile),
            const SizedBox(height: 16),
            Text('Picked dir: ${_pickedDir?.name ?? "none"}'),
            Text('Last file path: ${_lastFile?.name ?? _lastFileLegacy ?? "none"}'),
            const SizedBox(height: 12),
            const Text('File content:'),
            const SizedBox(height: 6),
            Expanded(child: SingleChildScrollView(child: Text(_fileContent))),
          ],
        ),
      ),
    );
  }

  Future<void> _createHelloFile(BuildContext context) async {
    final fileName = await _askFileName(context);
    if (fileName == null || fileName.trim().isEmpty) return;

    try {
      if (_androidVersion < 29) {
        // Android <10
        final status = await Permission.storage.request();
        if (!status.isGranted) return;
        Directory? dir = await pickDirectoryLegacy();
        if (dir == null) return;
        setState(() => _pickeDirLegacy = dir);
        // final dir = await getExternalStorageDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsString('hello');
        setState(() {
          _lastFileLegacy = file.path;
          _fileContent = 'File created: ${file.path}';
        });
        await _saveLastFileInfo(path: file.path, name: fileName, isSaf: false);
      } else {
        // Android >=10 SAF
        final dir = await _safUtil.pickDirectory(writePermission: true, persistablePermission: true);
        if (dir == null) return;
        setState(() => _pickedDir = dir);

        await _safStream.writeFileBytes(
            dir.uri, fileName, 'text/plain', utf8.encode('hello'),
            overwrite: true);

        final created = await _safUtil.child(dir.uri, [fileName]);
        if (created != null) {
          setState(() {
            _lastFile = created;
            _fileContent = 'File created: $fileName';
          });
          await _saveLastFileInfo(file: created, name: fileName, isSaf: true);
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File created')));
    } catch (e) {
      debugPrint('create error: $e');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

Future<Directory?> pickDirectoryLegacy() async {
  final path = await FilePicker.platform.getDirectoryPath();
  if (path == null) return null;

  return Directory(path);
}

// Future<File?> pickFileLegacy() async {
//   // final result = await FilePicker.platform.pickFiles();
//   // if (result == null) return null;

//   // final pickedFile = File(result.files.single.path!);

//   // // Récupérer le vrai dossier Downloads
//   // final downloadsDir = Directory('/storage/emulated/0/Download');
//   // if (!downloadsDir.existsSync()) {
//   //   // fallback : utiliser Documents si Download absent
//   //   final docsDir = await getApplicationDocumentsDirectory();
//   //   return pickedFile.copy(p.join(docsDir.path, p.basename(pickedFile.path)));
//   // }

//   // // Copier dans Download pour garder une vraie version persistante
//   // final newPath = p.join(downloadsDir.path, p.basename(pickedFile.path));
//   // final newFile = await pickedFile.copy(newPath);

//   // return newFile;

//     Navigator.push(
//       context,
//       MaterialPageRoute(
//         builder: (_) => FileExplorer(
//           initialPath: "/storage/emulated/0", // point de départ
//           onFileSelected: (file) {
//             Navigator.pop(context);
//             debugPrint("Fichier choisi: ${file.path}");
//             // Ici tu as directement le chemin réel !
//           },
//         ),
//       ),
//     );
// }

  Future<void> _openFile(BuildContext context) async {
  try {
    if (_androidVersion < 29) {
      // 🔑 Vérifier permission stockage
      final status = await Permission.storage.request();
      if (!status.isGranted) return;

      // 🚀 Ouvrir mon explorateur maison
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FileExplorer(
            initialPath: _pickeDirLegacy == null ? "/storage/emulated/0/Download" : _pickeDirLegacy!.path, // point de départ
            allowedExtensions: [".txt",],
            onFileSelected: (file) async {
              Navigator.pop(context); // Fermer l’explorateur

              final bytes = await file.readAsBytes();
              final text = utf8.decode(bytes);

              setState(() {
                _lastFileLegacy = file.path; // si tu veux garder compat SAF, sinon remplace
                _fileContent = text;
              });

              debugPrint("📂 Fichier choisi: ${file.path}");
            },
          ),
        ),
      );
    } else {
      // Android >= 10 SAF
      final initialUri = _pickedDir?.uri;
      final file = await _safUtil.pickFile(initialUri: initialUri);
      if (file == null) return;

      final bytes = await _safStream.readFileBytes(file.uri);
      setState(() {
        _lastFile = file;
        _fileContent = utf8.decode(bytes);
      });
      await _saveLastFileInfo(file: file, name: file.name, isSaf: true);
    }
  } catch (e) {
    debugPrint('open error: $e');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Error: $e')));
  }
}


  Future<void> _deleteLastFile() async {
    try {
      if (_androidVersion < 29) {
        if (_lastFileLegacy == null) return;
        final file = File(_lastFileLegacy!);
        if (await file.exists()) await file.delete();
        setState(() {
          _fileContent = '';
          _lastFileLegacy = null;
        });
      } else {
        if (_lastFile == null) return;
        await _safUtil.delete(_lastFile!.uri, false);
        setState(() {
          _fileContent = '';
          _lastFile = null;
        });
      }
      await _clearLastFileInfo();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File deleted')));
    } catch (e) {
      debugPrint('delete error: $e');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<String?> _askFileName(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('File name (e.g. eric.txt)'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(null), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(controller.text), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<String?> _pickFileDialog(BuildContext context, List<String> files) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Pick a file'),
        children: files.map((f) => SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, f),
          child: Text(f.split('/').last),
        )).toList(),
      ),
    );
  }

  // --- SharedPreferences helpers ---
  Future<void> _saveLastFileInfo({SafDocumentFile? file, String? path, required String name, required bool isSaf}) async {
    final prefs = await SharedPreferences.getInstance();
    if (isSaf && file != null) {
      await prefs.setString('last_file_uri', file.uri);
      await prefs.setString('last_file_name', file.name);
      await prefs.setInt('last_file_length', file.length);
      await prefs.setInt('last_file_lastModified', file.lastModified);
      await prefs.setBool('last_file_isSaf', true);
    } else if (!isSaf && path != null) {
      await prefs.setString('last_file_path', path);
      await prefs.setString('last_file_name', name);
      await prefs.setBool('last_file_isSaf', false);
    }
  }

  Future<void> _clearLastFileInfo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_file_uri');
    await prefs.remove('last_file_path');
    await prefs.remove('last_file_name');
    await prefs.remove('last_file_length');
    await prefs.remove('last_file_lastModified');
    await prefs.remove('last_file_isSaf');
  }

  Future<void> _restoreLastFile() async {
    final prefs = await SharedPreferences.getInstance();
    final isSaf = prefs.getBool('last_file_isSaf') ?? false;

    if (isSaf) {
      final uri = prefs.getString('last_file_uri');
      final name = prefs.getString('last_file_name');
      final length = prefs.getInt('last_file_length');
      final lastModified = prefs.getInt('last_file_lastModified');
      if (uri != null && name != null && length != null && lastModified != null) {
        try {
          final bytes = await _safStream.readFileBytes(uri);
          setState(() {
            _lastFile = SafDocumentFile(uri: uri, name: name, isDir: false, length: length, lastModified: lastModified);
            _fileContent = utf8.decode(bytes);
          });
        } catch (e) {
          debugPrint('restore SAF error: $e');
        }
      }
    } else {
      final path = prefs.getString('last_file_path');
      if (path != null) {
        try {
          final bytes = await File(path).readAsBytes();
          setState(() {
            _lastFileLegacy = path;
            _fileContent = utf8.decode(bytes);
          });
        } catch (e) {
          debugPrint('restore direct file error: $e');
        }
      }
    }
  }
}
