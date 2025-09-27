import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

class FileExplorer extends StatefulWidget {
  final String initialPath;
  final void Function(File file) onFileSelected;
  final List<String>? allowedExtensions; // 🔥 Extensions autorisées, ex: [".txt", ".pdf"]

  const FileExplorer({
    Key? key,
    required this.initialPath,
    required this.onFileSelected,
    this.allowedExtensions,
  }) : super(key: key);

  @override
  State<FileExplorer> createState() => _FileExplorerState();
}

class _FileExplorerState extends State<FileExplorer> {
  late String _currentPath;
  late List<FileSystemEntity> _entities;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.initialPath;
    _loadEntities();
  }

  void _loadEntities() {
    final dir = Directory(_currentPath);
    final List<FileSystemEntity> items = [];

    // 🔼 Ajouter ".." sauf si on est déjà à la racine
    // final parent = Directory(_currentPath).parent;
    if (_currentPath != "/storage/emulated/0") {
      items.add(Directory(p.join(_currentPath, "..")));
    }

    if (dir.existsSync()) {
      final children = dir.listSync();

      // 🔥 Filtrer si extensions spécifiées
      final filtered = children.where((entity) {
        if (entity is Directory) return true; // toujours afficher les dossiers
        if (entity is File && widget.allowedExtensions != null) {
          final ext = p.extension(entity.path).toLowerCase();
          return widget.allowedExtensions!.contains(ext);
        }
        return true; // pas de filtre -> tout afficher
      }).toList();

      filtered.sort((a, b) => a.path.compareTo(b.path));
      items.addAll(filtered);
    }

    setState(() {
      _entities = items;
    });
  }

  void _onTap(FileSystemEntity entity) {
    if (entity is Directory) {
      final newPath = p.normalize(entity.path);
      setState(() => _currentPath = newPath);
      _loadEntities();
    } else if (entity is File) {
      widget.onFileSelected(entity);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_currentPath)),
      body: ListView.builder(
        itemCount: _entities.length,
        itemBuilder: (context, index) {
          final entity = _entities[index];
          final name = p.basename(entity.path);

          final displayName = (name == "..") ? ".. (Parent folder)" : name;

          return ListTile(
            leading: Icon(
              entity is Directory ? Icons.folder : Icons.insert_drive_file,
            ),
            title: Text(displayName),
            onTap: () => _onTap(entity),
          );
        },
      ),
    );
  }
}


// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:path/path.dart' as p;

// class FileExplorer extends StatefulWidget {
//   final String initialPath;
//   final Function(File file) onFileSelected;

//   const FileExplorer({
//     Key? key,
//     required this.initialPath,
//     required this.onFileSelected,
//   }) : super(key: key);

//   @override
//   State<FileExplorer> createState() => _FileExplorerState();
// }

// class _FileExplorerState extends State<FileExplorer> {
//   late Directory currentDir;
//   List<FileSystemEntity> items = [];

//   @override
//   void initState() {
//     super.initState();
//     currentDir = Directory(widget.initialPath);
//     _listDir();
//   }

//   void _listDir() {
//     try {
//       final entities = currentDir.listSync();
//       setState(() {
//         items = entities;
//       });
//     } catch (e) {
//       debugPrint("Error reading dir: $e");
//       setState(() {
//         items = [];
//       });
//     }
//   }

//   void _navigateTo(Directory dir) {
//     setState(() {
//       currentDir = dir;
//     });
//     _listDir();
//   }

//   Widget _buildItem(FileSystemEntity entity) {
//     final isDir = FileSystemEntity.isDirectorySync(entity.path);
//     final name = p.basename(entity.path);

//     return ListTile(
//       leading: Icon(isDir ? Icons.folder : Icons.insert_drive_file),
//       title: Text(name),
//       onTap: () {
//         if (isDir) {
//           _navigateTo(Directory(entity.path));
//         } else {
//           widget.onFileSelected(File(entity.path));
//         }
//       },
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     final parentDir = currentDir.parent;

//     return Scaffold(
//       appBar: AppBar(
//         title: Text("Explorer: ${p.basename(currentDir.path)}"),
//         leading: currentDir.path != widget.initialPath
//             ? IconButton(
//                 icon: const Icon(Icons.arrow_back),
//                 onPressed: () => _navigateTo(parentDir),
//               )
//             : null,
//       ),
//       body: ListView.builder(
//         itemCount: items.length,
//         itemBuilder: (context, index) {
//           return _buildItem(items[index]);
//         },
//       ),
//     );
//   }
// }
