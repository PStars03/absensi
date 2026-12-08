import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FaceRecognitionService {
  static Future<void> init() async {
    debugPrint('FaceRecognitionService: Running on Web (Mock Mode)');
  }

  static void close() {}

  static Future<List<double>?> extractFaceEmbedding(
    CameraImage cameraImage,
    Face face,
    int rotation,
  ) async {
    // Return dummy 192-dimension embedding for web simulation
    return List.filled(192, 0.1);
  }

  static double computeDistance(List<double> e1, List<double> e2) {
    // Return simulated matching distance
    return 0.2;
  }
}
