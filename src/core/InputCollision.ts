import * as THREE from 'three';

export interface AABB {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
}

export interface CollisionProvider {
  getColliders(): AABB[];
  getGroundHeight(x: number, z: number): number;
  isWaterBlocked(x: number, z: number): boolean;
}

export class InputCollision {
  public readonly position: THREE.Vector3;
  public yaw = 0; // Facing -Z (toward the lake)
  public pitch = -0.05;
  public isPointerLocked = false;
  public movementEnabled = true;

  private readonly keys = new Set<string>();
  private readonly camera: THREE.PerspectiveCamera;
  private readonly domElement: HTMLElement;

  private readonly eyeHeight = 1.66;
  private readonly playerRadius = 0.34;
  private readonly walkSpeed = 4.6;
  private readonly sprintSpeed = 6.8;

  private bobPhase = 0;
  private bobAmount = 0;

  private readonly onLockChange?: (locked: boolean) => void;

  constructor(
    camera: THREE.PerspectiveCamera,
    domElement: HTMLElement,
    startPos: THREE.Vector3,
    onLockChange?: (locked: boolean) => void
  ) {
    this.camera = camera;
    this.domElement = domElement;
    this.position = startPos.clone();
    this.onLockChange = onLockChange;

    this.syncCamera(0);

    window.addEventListener('keydown', this.handleKeyDown);
    window.addEventListener('keyup', this.handleKeyUp);
    window.addEventListener('mousemove', this.handleMouseMove);
    document.addEventListener('pointerlockchange', this.handlePointerLockChange);
  }

  public requestPointerLock(): void {
    if (!this.isPointerLocked && document.pointerLockElement !== this.domElement) {
      this.domElement.requestPointerLock();
    }
  }

  public exitPointerLock(): void {
    if (document.pointerLockElement) {
      document.exitPointerLock();
    }
  }

  public clearKeys(): void {
    this.keys.clear();
  }

  private readonly handleKeyDown = (e: KeyboardEvent): void => {
    this.keys.add(e.code);
  };

  private readonly handleKeyUp = (e: KeyboardEvent): void => {
    this.keys.delete(e.code);
  };

  private readonly handleMouseMove = (e: MouseEvent): void => {
    if (!this.isPointerLocked || !this.movementEnabled) return;
    const sensitivity = 0.0021;
    this.yaw -= e.movementX * sensitivity;
    this.pitch -= e.movementY * sensitivity;
    const maxPitch = Math.PI * 0.47;
    this.pitch = THREE.MathUtils.clamp(this.pitch, -maxPitch, maxPitch);
  };

  private readonly handlePointerLockChange = (): void => {
    this.isPointerLocked = document.pointerLockElement === this.domElement;
    if (!this.isPointerLocked) {
      this.keys.clear();
    }
    this.onLockChange?.(this.isPointerLocked);
  };

  public update(dt: number, world: CollisionProvider): void {
    const clampedDt = Math.min(dt, 0.05);

    let moveForward = 0;
    let moveRight = 0;

    if (this.isPointerLocked && this.movementEnabled) {
      if (this.keys.has('KeyW') || this.keys.has('ArrowUp')) moveForward += 1;
      if (this.keys.has('KeyS') || this.keys.has('ArrowDown')) moveForward -= 1;
      if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) moveRight += 1;
      if (this.keys.has('KeyA') || this.keys.has('ArrowLeft')) moveRight -= 1;
    }

    const isMoving = moveForward !== 0 || moveRight !== 0;
    const speed =
      this.keys.has('ShiftLeft') || this.keys.has('ShiftRight')
        ? this.sprintSpeed
        : this.walkSpeed;

    if (isMoving) {
      const len = Math.hypot(moveForward, moveRight);
      moveForward /= len;
      moveRight /= len;

      const sinY = Math.sin(this.yaw);
      const cosY = Math.cos(this.yaw);

      // Forward is (-sinY, -cosY), right is (cosY, -sinY)
      const dx = (-sinY * moveForward + cosY * moveRight) * speed * clampedDt;
      const dz = (-cosY * moveForward - sinY * moveRight) * speed * clampedDt;

      const colliders = world.getColliders();

      // Slide on X axis
      const nextX = THREE.MathUtils.clamp(this.position.x + dx, -52, 52);
      if (
        !this.collidesAt(nextX, this.position.z, colliders) &&
        !world.isWaterBlocked(nextX, this.position.z)
      ) {
        this.position.x = nextX;
      }

      // Slide on Z axis
      const nextZ = THREE.MathUtils.clamp(this.position.z + dz, -52, 52);
      if (
        !this.collidesAt(this.position.x, nextZ, colliders) &&
        !world.isWaterBlocked(this.position.x, nextZ)
      ) {
        this.position.z = nextZ;
      }

      this.bobPhase += clampedDt * (speed > 5.5 ? 11.5 : 8.5);
      this.bobAmount = THREE.MathUtils.lerp(this.bobAmount, 1, clampedDt * 10);
    } else {
      this.bobAmount = THREE.MathUtils.lerp(this.bobAmount, 0, clampedDt * 8);
    }

    // Smooth ground height following
    const targetGroundY = world.getGroundHeight(this.position.x, this.position.z);
    this.position.y = THREE.MathUtils.lerp(
      this.position.y,
      targetGroundY,
      Math.min(1, clampedDt * 14)
    );

    this.syncCamera(this.bobAmount);
  }

  private collidesAt(x: number, z: number, colliders: AABB[]): boolean {
    const r = this.playerRadius;
    for (let i = 0; i < colliders.length; i++) {
      const box = colliders[i];
      if (
        x + r > box.minX &&
        x - r < box.maxX &&
        z + r > box.minZ &&
        z - r < box.maxZ
      ) {
        return true;
      }
    }
    return false;
  }

  private syncCamera(bobScale: number): void {
    const bobY = Math.sin(this.bobPhase) * 0.042 * bobScale;
    const bobX = Math.cos(this.bobPhase * 0.5) * 0.018 * bobScale;

    this.camera.position.set(
      this.position.x + bobX * Math.cos(this.yaw),
      this.position.y + this.eyeHeight + bobY,
      this.position.z - bobX * Math.sin(this.yaw)
    );
    this.camera.rotation.y = this.yaw;
    this.camera.rotation.x = this.pitch;
  }

  public dispose(): void {
    window.removeEventListener('keydown', this.handleKeyDown);
    window.removeEventListener('keyup', this.handleKeyUp);
    window.removeEventListener('mousemove', this.handleMouseMove);
    document.removeEventListener('pointerlockchange', this.handlePointerLockChange);
  }
}
