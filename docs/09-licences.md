# 9. Licences: what Pick may use for free

Rule: Pick uses only code and AI models that are **free for commercial use**, with no
licence fees. Each model's licence is checked from its own source page before it is added.

## Face recognition models (for the people filter, roadmap Phase 2b)

Checked December 2026.

| Model | Licence of the weights | Free for commercial use? | Notes |
|---|---|---|---|
| **SFace** (OpenCV Zoo) | Apache 2.0 ("All files in this directory are licensed under Apache 2.0") | ✅ Yes | ONNX; MobileFaceNet-style, so small and fast; int8 version available. Training data not stated on the page |
| **dlib ResNet face model** (dlib-models) | Public domain (the author released all model files into it) | ✅ Yes | dlib `.dat` format, needs converting for phones. Trained on FaceScrub, VGG Face and web images |
| InsightFace (buffalo_l, antelopev2) | Non-commercial research only; commercial needs a paid licence | ❌ No | Excluded |
| MobileFaceNet (Qualcomm AI Hub copy) | Not stated | ❌ Not until stated | Excluded |
| EdgeFace, FaceNet copies, deepface downloads | Not checked / unclear | ❌ Not until checked | Excluded |

**Choice: SFace** (int8 version). It's Apache 2.0, small, and made for mobile.
**Backup: dlib** (public domain).

### Supporting pieces
| Piece | Licence | Use |
|---|---|---|
| Google ML Kit face detection (already in Pick) | Free under Google's ML Kit terms | Finding faces and eyes |
| YuNet face detector (OpenCV Zoo) | MIT | Only if face landmarks are needed for alignment |
| ONNX Runtime (Microsoft, native library) | MIT | Running SFace on the phone |
| `flutter_onnxruntime` (Flutter wrapper) | MIT | Calls ONNX Runtime from Dart. Avoid `fonix` (GPL-3.0, copyleft) |
| `share_plus` (Flutter Community) | BSD-3-Clause | Sharing photos through Android's share sheet (1.4.0). Adds no permissions |
| `path_provider` (Flutter team) | BSD-3-Clause | Temporary file for sharing an edit (1.4.0) |

### Remaining risk (no licence fee, but worth knowing)
- The model licences above are free. The photos the models were *trained* on may have
  had their own terms. Apps that ship these models usually rely on the model's own
  licence, but this is not legal advice.
- Face fingerprints are sensitive biometric data. They stay on the phone, are never
  uploaded, can be deleted in one tap, and are declared in the privacy policy and
  Play's data safety form.

### Sources
- https://github.com/opencv/opencv_zoo/blob/main/models/face_recognition_sface/README.md
- https://github.com/opencv/opencv_zoo/blob/main/models/face_detection_yunet/README.md
- https://github.com/davisking/dlib-models
- https://github.com/deepinsight/insightface/blob/master/model_zoo/README.md
- https://huggingface.co/qualcomm/MobileFaceNet
