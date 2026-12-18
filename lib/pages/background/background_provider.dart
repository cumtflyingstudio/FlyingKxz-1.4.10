// Modified by changan0617. See docs/campus-flow.md.
import 'dart:io';

import 'package:flutter/cupertino.dart';

import 'package:flying_kxz/model/prefs.dart';
import 'package:flying_kxz/ui/toast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
// 设置背景

class BackgroundProvider extends ChangeNotifier {
  // static String _backgroundImagePrefsStr = "background_image2";
  static String _backgroundImagePrefsStr = "background_image3";

  static String? backgroundPath;

  List<String> get recent =>
      Prefs.prefs?.getStringList('background.recent') ?? [];
  String get getBackgroundPath {
    final path = Prefs.prefs?.getString(_backgroundImagePrefsStr);
    return backgroundPath ??= path != null && File(path).existsSync()
        ? path
        : 'images/background.png';
  }

  Future<void> selectBackground(String path) async {
    if (!await File(path).exists()) {
      showToast('背景文件不存在');
      return;
    }
    final old = getBackgroundPath;
    final paths =
        {path, if (old != 'images/background.png') old, ...recent}.toList();
    await Prefs.prefs!.setString(_backgroundImagePrefsStr, path);
    await Prefs.prefs!
        .setStringList('background.recent', paths.take(3).toList());
    backgroundPath = path;
    notifyListeners();
    final root = Directory(
        '${(await getApplicationDocumentsDirectory()).path}/background');
    for (final extra in paths.skip(3)) {
      final file = File(extra);
      if (file.parent.path == root.path &&
          file.uri.pathSegments.last.startsWith('background_image') &&
          await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> precacheBackground(BuildContext context) async {
    if (getBackgroundPath != "images/background.png") {
      if (await File(getBackgroundPath).exists()) {
        await precacheImage(new FileImage(File(getBackgroundPath)), context);
      }
    } else {
      await precacheImage(new AssetImage("images/background.png"), context);
    }
  }

  void setBackgroundImage() async {
    try {
      XFile? pickedImage = await _pickImage();
      if (pickedImage != null) {
        String imagePath = await _copyImageToStorage(pickedImage.path);
        await selectBackground(imagePath);
      }
    } catch (e) {
      showToast("😭更换失败～\n${e.toString()}");
    }
  }

  Future<void> _createFolderIfNotExists(String folderPath) async {
    Directory folder = Directory(folderPath);
    bool folderExists = await folder.exists();
    if (!folderExists) {
      await folder.create(recursive: true);
    }
  }

  Future<String> _copyImageToStorage(String imagePath) async {
    Directory appDocumentsDirectory = await getApplicationDocumentsDirectory();
    String directoryPath = '${appDocumentsDirectory.path}/background';
    await _createFolderIfNotExists(directoryPath);
    final dest =
        '$directoryPath/background_image${DateTime.now().microsecondsSinceEpoch}.${imagePath.split('.').last}';
    await File(imagePath).copy(dest);
    return dest;
  }

  Future<XFile?> _pickImage() async {
    final imagePicker = ImagePicker();
    try {
      final pickedImage = await imagePicker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 2160,
          maxHeight: 3200,
          imageQuality: 88);
      return pickedImage;
    } catch (e) {
      showToast("不支持该图片格式\n${e.toString()}");
      return null;
    }
  }
}
