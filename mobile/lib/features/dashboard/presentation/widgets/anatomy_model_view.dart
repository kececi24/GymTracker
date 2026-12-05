import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../../dashboard/domain/home_models.dart';

class AnatomyModelView extends StatefulWidget {
  const AnatomyModelView({required this.measurements, super.key});

  final BodyMeasurements measurements;

  @override
  State<AnatomyModelView> createState() => _AnatomyModelViewState();
}

class _AnatomyModelViewState extends State<AnatomyModelView> {
  final SceneNodeController _modelController = SceneNodeController();
  late final OrbitCameraController _cameraController;
  late final CameraComponent _cameraComponent;
  late final DirectionalLightComponent _keyLight;
  late final PointLightComponent _rimLight;

  @override
  void initState() {
    super.initState();
    _cameraController = OrbitCameraController(
      target: vm.Vector3(0, 0.95, 0),
      distance: 2.2,
      polar: 0.06,
      minDistance: 1.35,
      maxDistance: 2.8,
      minPolar: -0.35,
      maxPolar: 0.45,
      smoothing: 0.08,
    );
    _cameraComponent = CameraComponent(activateOnMount: true);
    _keyLight = DirectionalLightComponent.aimed(
      DirectionalLight(intensity: 2.4, color: vm.Vector3(1, 0.96, 0.92)),
      vm.Vector3(-0.4, -0.8, -0.6),
    );
    _rimLight = PointLightComponent(
      PointLight(
        intensity: 7,
        range: 5,
        radius: 0.3,
        color: vm.Vector3(1, 0.24, 0),
      ),
    );
  }

  void _animateModel(Duration elapsed, double _) {
    final node = _modelController.node;
    if (node == null) return;
    final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    node.position = vm.Vector3(0, math.sin(seconds * 3) * 0.015, 0);
    node.rotation = vm.Quaternion.euler(
      math.sin(seconds * 2) * 0.03,
      0,
      math.sin(seconds * 4) * 0.01,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: 'Interactive 3D anatomy model. Drag to rotate and pinch to zoom.',
      child: CameraControls(
        controller: _cameraController,
        autofocus: false,
        child: SceneView.declarative(
          exposure: Theme.of(context).brightness == Brightness.dark
              ? 1.15
              : 0.9,
          maxFrameRate: 45,
          onTick: _animateModel,
          loadingBuilder: (context, progress) => Center(
            child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                value: progress > 0 ? progress : null,
                strokeWidth: 2,
                color: accent,
              ),
            ),
          ),
          errorBuilder: (context, error, retry) => Center(
            child: IconButton(
              key: const Key('anatomy-retry'),
              tooltip: 'Retry 3D model',
              onPressed: retry,
              color: accent,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
          children: [
            SceneNode(components: [_cameraComponent, _cameraController]),
            SceneNode(components: [_keyLight]),
            SceneNode(
              position: vm.Vector3(0, 0.2, 1.2),
              components: [_rimLight],
            ),
            SceneModel(
              'assets/models/man.glb',
              controller: _modelController,
              scale: widget.measurements.modelScale,
            ),
          ],
        ),
      ),
    );
  }
}
