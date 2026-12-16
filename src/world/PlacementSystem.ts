import * as THREE from 'three';
import { buildBlueprintMesh } from '../ai-craft/MeshBuilder';
import type { CraftBlueprint, PlacedItemSave } from '../ai-craft/types';
import { CABIN_FLOOR_Y, type Cabin } from './Cabin';

const GRID_STEP = 0.25;
const ROTATION_STEP = Math.PI / 4; // 45 degrees

export class PlacementSystem {
  public isActive = false;
  public readonly placedGroup = new THREE.Group();

  private readonly scene: THREE.Scene;
  private readonly camera: THREE.PerspectiveCamera;
  private readonly cabin: Cabin;
  private readonly raycaster = new THREE.Raycaster();
  private readonly centerNDC = new THREE.Vector2(0, 0);

  private currentBlueprint: CraftBlueprint | null = null;
  private previewMesh: THREE.Group | null = null;
  private previewRotationY = 0;
  private hasValidPosition = false;
  private previewPos = new THREE.Vector3();

  private onConfirmCallback: ((saved: PlacedItemSave) => void) | null = null;
  private onCancelCallback: (() => void) | null = null;

  constructor(scene: THREE.Scene, camera: THREE.PerspectiveCamera, cabin: Cabin) {
    this.scene = scene;
    this.camera = camera;
    this.cabin = cabin;
    this.scene.add(this.placedGroup);
  }

  public startPlacement(
    blueprint: CraftBlueprint,
    onConfirm: (saved: PlacedItemSave) => void,
    onCancel: () => void
  ): void {
    this.cancel(false);

    this.currentBlueprint = blueprint;
    this.onConfirmCallback = onConfirm;
    this.onCancelCallback = onCancel;
    this.previewRotationY = 0;
    this.isActive = true;

    this.previewMesh = buildBlueprintMesh(blueprint, { previewMode: true });
    this.previewMesh.visible = false;
    this.scene.add(this.previewMesh);
  }

  public rotateLeft(): void {
    if (!this.isActive) return;
    this.previewRotationY += ROTATION_STEP;
  }

  public rotateRight(): void {
    if (!this.isActive) return;
    this.previewRotationY -= ROTATION_STEP;
  }

  public confirm(): boolean {
    if (!this.isActive || !this.currentBlueprint || !this.hasValidPosition) {
      return false;
    }

    const blueprint = this.currentBlueprint;
    const saved: PlacedItemSave = {
      instanceId: `${blueprint.id}_${Date.now()}`,
      blueprint,
      position: [this.previewPos.x, this.previewPos.y, this.previewPos.z],
      rotationY: this.previewRotationY,
    };

    this.spawnPlacedItem(saved);

    const cb = this.onConfirmCallback;
    this.cleanupPreview();
    cb?.(saved);
    return true;
  }

  public cancel(notify = true): void {
    if (!this.isActive) return;
    const cb = this.onCancelCallback;
    this.cleanupPreview();
    if (notify) {
      cb?.();
    }
  }

  public spawnPlacedItem(saved: PlacedItemSave): THREE.Group {
    const mesh = buildBlueprintMesh(saved.blueprint, { previewMode: false });
    mesh.position.set(saved.position[0], saved.position[1], saved.position[2]);
    mesh.rotation.y = saved.rotationY;
    mesh.userData.instanceId = saved.instanceId;
    this.placedGroup.add(mesh);
    return mesh;
  }

  public clearAllPlaced(): void {
    while (this.placedGroup.children.length > 0) {
      this.placedGroup.remove(this.placedGroup.children[0]);
    }
  }

  public update(): void {
    if (!this.isActive || !this.previewMesh || !this.currentBlueprint) return;

    this.raycaster.setFromCamera(this.centerNDC, this.camera);
    this.raycaster.far = 7.5;

    const targets = this.getTargetsForPlacement(this.currentBlueprint.placement);
    const hits = this.raycaster.intersectObjects(targets, true);

    if (hits.length > 0) {
      const hit = hits[0];
      const snappedX = Math.round(hit.point.x / GRID_STEP) * GRID_STEP;
      const snappedZ = Math.round(hit.point.z / GRID_STEP) * GRID_STEP;
      const y =
        this.currentBlueprint.placement === 'floor'
          ? CABIN_FLOOR_Y
          : Math.round(hit.point.y * 100) / 100;

      this.previewPos.set(snappedX, y, snappedZ);
      this.previewMesh.position.copy(this.previewPos);
      this.previewMesh.rotation.y = this.previewRotationY;
      this.previewMesh.visible = true;
      this.hasValidPosition = true;
    } else {
      // Fallback: project onto cabin floor plane 2.4m ahead if inside cabin bounds
      const forward = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion);
      const approx = this.camera.position.clone().addScaledVector(forward, 2.3);
      const snappedX = THREE.MathUtils.clamp(
        Math.round(approx.x / GRID_STEP) * GRID_STEP,
        -2.75,
        2.75
      );
      const snappedZ = THREE.MathUtils.clamp(
        Math.round(approx.z / GRID_STEP) * GRID_STEP,
        -2.25,
        2.25
      );
      this.previewPos.set(snappedX, CABIN_FLOOR_Y, snappedZ);
      this.previewMesh.position.copy(this.previewPos);
      this.previewMesh.rotation.y = this.previewRotationY;
      this.previewMesh.visible = true;
      this.hasValidPosition = true;
    }
  }

  private getTargetsForPlacement(
    placement: CraftBlueprint['placement']
  ): THREE.Object3D[] {
    switch (placement) {
      case 'wall':
        return [...this.cabin.wallMeshes, ...this.cabin.floorMeshes];
      case 'surface':
        return [...this.cabin.surfaceMeshes, ...this.placedGroup.children, ...this.cabin.floorMeshes];
      case 'ceiling':
        return [...this.cabin.ceilingMeshes, ...this.cabin.floorMeshes];
      case 'floor':
      default:
        return [...this.cabin.floorMeshes, ...this.cabin.surfaceMeshes];
    }
  }

  private cleanupPreview(): void {
    if (this.previewMesh) {
      this.scene.remove(this.previewMesh);
      this.previewMesh = null;
    }
    this.currentBlueprint = null;
    this.isActive = false;
    this.hasValidPosition = false;
    this.onConfirmCallback = null;
    this.onCancelCallback = null;
  }
}
