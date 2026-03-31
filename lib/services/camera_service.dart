import 'dart:typed_data';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class CameraService {
  CameraController? controller;
  List<CameraDescription> cameras = [];
  int currentIndex = 0;

  bool get isInitialized => controller?.value.isInitialized ?? false;

  Future<void> initialize() async {
    cameras = await availableCameras();
    if (cameras.isNotEmpty) {
      await _startCamera(0);
    }
  }

  Future<void> _startCamera(int index) async {
    await controller?.dispose();
    controller = CameraController(
      cameras[index],
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await controller!.initialize();
    currentIndex = index;
  }

  Future<void> flipCamera() async {
    if (cameras.length < 2) return;
    final next = (currentIndex + 1) % cameras.length;
    await _startCamera(next);
  }

  Future<Uint8List?> captureFrame() async {
    if (!isInitialized) {
      debugPrint('[Camera] Not initialized');
      return null;
    }
    try {
      final xfile = await controller!.takePicture();
      final bytes = await xfile.readAsBytes();
      debugPrint('[Camera] Captured bytes: ' + bytes.length.toString());
      try {
        File(xfile.path).deleteSync();
      } catch (_) {}
      return bytes;
    } catch (e) {
      debugPrint('[Camera] Capture error: ' + e.toString());
      return null;
    }
  }

  void dispose() {
    controller?.dispose();
  }
}