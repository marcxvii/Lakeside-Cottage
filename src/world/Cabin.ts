import * as THREE from 'three';
import type { AABB } from '../core/InputCollision';
import type { RoofBounds } from '../core/TimeWeather';

export const CABIN_FLOOR_Y = 0.35;
export const CABIN_HALF_W = 3.2;
export const CABIN_HALF_D = 2.6;
export const CABIN_WALL_H = 2.9;

export class Cabin {
  public readonly group = new THREE.Group();
  public stage: 0 | 1 | 2 = 0;
  public doorOpen = false;

  public readonly floorMeshes: THREE.Object3D[] = [];
  public readonly wallMeshes: THREE.Object3D[] = [];
  public readonly surfaceMeshes: THREE.Object3D[] = [];
  public readonly ceilingMeshes: THREE.Object3D[] = [];

  public readonly doorHitboxPos = new THREE.Vector3(0, CABIN_FLOOR_Y + 1.15, CABIN_HALF_D);
  public readonly workbenchPos = new THREE.Vector3(2.25, CABIN_FLOOR_Y + 0.45, 1.55);

  private readonly stage1Group = new THREE.Group();
  private readonly stage2Group = new THREE.Group();
  private readonly doorPivot = new THREE.Group();
  private readonly warmLight: THREE.PointLight;
  private readonly lampBulbMat: THREE.MeshStandardMaterial;

  private currentDoorAngle = 0;

  private readonly staticColliders: AABB[] = [];
  private readonly doorClosedCollider: AABB = {
    minX: -0.68,
    maxX: 0.68,
    minZ: CABIN_HALF_D - 0.18,
    maxZ: CABIN_HALF_D + 0.18,
  };

  constructor(scene: THREE.Scene) {
    this.buildStage0Skeleton();
    this.buildDoor();
    this.buildWorkbench();
    this.buildStage1WallsAndRoof();
    this.buildStage2LakesideWindow();

    // Warm interior pendant light
    const lampGroup = new THREE.Group();
    lampGroup.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H - 0.45, -0.1);

    const cord = new THREE.Mesh(
      new THREE.CylinderGeometry(0.015, 0.015, 0.55, 6),
      new THREE.MeshStandardMaterial({ color: 0x22201d, roughness: 0.9 })
    );
    cord.position.y = 0.25;
    lampGroup.add(cord);

    const shade = new THREE.Mesh(
      new THREE.ConeGeometry(0.28, 0.2, 12, 1, true),
      new THREE.MeshStandardMaterial({
        color: 0x42352a,
        roughness: 0.75,
        metalness: 0.25,
        side: THREE.DoubleSide,
      })
    );
    lampGroup.add(shade);

    this.lampBulbMat = new THREE.MeshStandardMaterial({
      color: 0xffe4b0,
      emissive: 0xffad48,
      emissiveIntensity: 0.2,
      roughness: 0.3,
    });
    const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.075, 10, 10), this.lampBulbMat);
    bulb.position.y = -0.05;
    lampGroup.add(bulb);

    this.warmLight = new THREE.PointLight(0xffb45c, 0, 13.5, 1.4);
    this.warmLight.position.set(0, -0.14, 0);
    this.warmLight.castShadow = true;
    this.warmLight.shadow.mapSize.width = 512;
    this.warmLight.shadow.mapSize.height = 512;
    this.warmLight.shadow.bias = -0.002;
    lampGroup.add(this.warmLight);

    this.stage1Group.add(lampGroup);

    this.group.add(this.stage1Group);
    this.group.add(this.stage2Group);
    scene.add(this.group);

    this.setStage(0);
  }

  public setStage(stage: 0 | 1 | 2): void {
    this.stage = stage;
    this.stage1Group.visible = stage >= 1;
    this.stage2Group.visible = stage >= 2;
  }

  public toggleDoor(): boolean {
    this.doorOpen = !this.doorOpen;
    return this.doorOpen;
  }

  public isInside(pos: THREE.Vector3): boolean {
    return (
      pos.x > -CABIN_HALF_W + 0.15 &&
      pos.x < CABIN_HALF_W - 0.15 &&
      pos.z > -CABIN_HALF_D + 0.15 &&
      pos.z < CABIN_HALF_D - 0.15
    );
  }

  public isOnCabinFloor(x: number, z: number): boolean {
    return (
      x >= -CABIN_HALF_W - 0.25 &&
      x <= CABIN_HALF_W + 0.25 &&
      z >= -CABIN_HALF_D - 0.25 &&
      z <= CABIN_HALF_D + 0.55
    );
  }

  public getRoofBounds(): RoofBounds {
    return {
      minX: -CABIN_HALF_W - 0.55,
      maxX: CABIN_HALF_W + 0.55,
      minZ: -CABIN_HALF_D - 0.55,
      maxZ: CABIN_HALF_D + 0.55,
      roofY: CABIN_FLOOR_Y + CABIN_WALL_H + 0.35,
    };
  }

  public getColliders(): AABB[] {
    if (this.doorOpen) {
      return this.staticColliders;
    }
    return [...this.staticColliders, this.doorClosedCollider];
  }

  public update(dt: number, elapsed: number, nightFactor: number, isSheltered: boolean): void {
    const targetAngle = this.doorOpen ? -Math.PI * 0.56 : 0;
    this.currentDoorAngle = THREE.MathUtils.lerp(
      this.currentDoorAngle,
      targetAngle,
      Math.min(1, dt * 7.5)
    );
    this.doorPivot.rotation.y = this.currentDoorAngle;

    // Warm light turns on automatically at night or when sheltered indoors (cozy atmosphere)
    const shouldGlow = this.stage >= 1 && (nightFactor > 0.35 || isSheltered);
    const flicker =
      1 +
      Math.sin(elapsed * 2.7) * 0.045 +
      Math.sin(elapsed * 6.1) * 0.02;
    const targetIntensity = shouldGlow
      ? (isSheltered ? 3.2 : 2.35) * Math.max(0.65, nightFactor) * flicker
      : 0;

    this.warmLight.intensity = THREE.MathUtils.lerp(
      this.warmLight.intensity,
      targetIntensity,
      Math.min(1, dt * 4.5)
    );
    this.lampBulbMat.emissiveIntensity = shouldGlow ? 1.8 * flicker : 0.1;
  }

  private buildStage0Skeleton(): void {
    const foundationMat = new THREE.MeshStandardMaterial({
      color: 0x5d5a55,
      roughness: 0.95,
    });
    const floorMat = new THREE.MeshStandardMaterial({
      color: 0x7c5a3c,
      roughness: 0.86,
    });
    const beamMat = new THREE.MeshStandardMaterial({
      color: 0x5c3f28,
      roughness: 0.9,
    });

    // Stone foundation
    const foundation = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2 + 0.3, CABIN_FLOOR_Y, CABIN_HALF_D * 2 + 0.3),
      foundationMat
    );
    foundation.position.set(0, CABIN_FLOOR_Y * 0.5 - 0.05, 0);
    foundation.receiveShadow = true;
    this.group.add(foundation);

    // Wooden floor planks
    const floor = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2, 0.12, CABIN_HALF_D * 2),
      floorMat
    );
    floor.position.set(0, CABIN_FLOOR_Y - 0.06, 0);
    floor.receiveShadow = true;
    this.group.add(floor);
    this.floorMeshes.push(floor);

    // Front wooden entry step
    const step = new THREE.Mesh(new THREE.BoxGeometry(1.7, 0.18, 0.55), beamMat);
    step.position.set(0, 0.09, CABIN_HALF_D + 0.32);
    step.receiveShadow = true;
    step.castShadow = true;
    this.group.add(step);

    // 4 main corner pillars + 2 mid pillars
    const pillarPositions: Array<[number, number]> = [
      [-CABIN_HALF_W, -CABIN_HALF_D],
      [CABIN_HALF_W, -CABIN_HALF_D],
      [-CABIN_HALF_W, CABIN_HALF_D],
      [CABIN_HALF_W, CABIN_HALF_D],
      [-CABIN_HALF_W, 0],
      [CABIN_HALF_W, 0],
    ];
    for (const [px, pz] of pillarPositions) {
      const pillar = new THREE.Mesh(
        new THREE.BoxGeometry(0.22, CABIN_WALL_H, 0.22),
        beamMat
      );
      pillar.position.set(px, CABIN_FLOOR_Y + CABIN_WALL_H * 0.5, pz);
      pillar.castShadow = true;
      pillar.receiveShadow = true;
      this.group.add(pillar);
    }

    // Top perimeter wall plates
    const topFront = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2 + 0.22, 0.2, 0.22),
      beamMat
    );
    topFront.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H, CABIN_HALF_D);
    topFront.castShadow = true;
    this.group.add(topFront);

    const topBack = topFront.clone();
    topBack.position.z = -CABIN_HALF_D;
    this.group.add(topBack);

    const topLeft = new THREE.Mesh(
      new THREE.BoxGeometry(0.22, 0.2, CABIN_HALF_D * 2 + 0.22),
      beamMat
    );
    topLeft.position.set(-CABIN_HALF_W, CABIN_FLOOR_Y + CABIN_WALL_H, 0);
    topLeft.castShadow = true;
    this.group.add(topLeft);

    const topRight = topLeft.clone();
    topRight.position.x = CABIN_HALF_W;
    this.group.add(topRight);

    // Door frame posts & lintel (south side z = +CABIN_HALF_D, opening x in [-0.6, 0.6])
    const doorPostGeo = new THREE.BoxGeometry(0.16, 2.25, 0.22);
    const doorLeftPost = new THREE.Mesh(doorPostGeo, beamMat);
    doorLeftPost.position.set(-0.68, CABIN_FLOOR_Y + 1.125, CABIN_HALF_D);
    doorLeftPost.castShadow = true;
    this.group.add(doorLeftPost);

    const doorRightPost = new THREE.Mesh(doorPostGeo, beamMat);
    doorRightPost.position.set(0.68, CABIN_FLOOR_Y + 1.125, CABIN_HALF_D);
    doorRightPost.castShadow = true;
    this.group.add(doorRightPost);

    const doorLintel = new THREE.Mesh(new THREE.BoxGeometry(1.52, 0.16, 0.22), beamMat);
    doorLintel.position.set(0, CABIN_FLOOR_Y + 2.28, CABIN_HALF_D);
    doorLintel.castShadow = true;
    this.group.add(doorLintel);

    // Lakeside empty window frame (north side z = -CABIN_HALF_D)
    const sill = new THREE.Mesh(new THREE.BoxGeometry(5.2, 0.14, 0.24), beamMat);
    sill.position.set(0, CABIN_FLOOR_Y + 0.45, -CABIN_HALF_D);
    sill.castShadow = true;
    this.group.add(sill);

    const winHeader = new THREE.Mesh(new THREE.BoxGeometry(5.2, 0.14, 0.24), beamMat);
    winHeader.position.set(0, CABIN_FLOOR_Y + 2.65, -CABIN_HALF_D);
    winHeader.castShadow = true;
    this.group.add(winHeader);

    const winPostGeo = new THREE.BoxGeometry(0.16, 2.25, 0.24);
    const winLeft = new THREE.Mesh(winPostGeo, beamMat);
    winLeft.position.set(-2.52, CABIN_FLOOR_Y + 1.55, -CABIN_HALF_D);
    this.group.add(winLeft);

    const winRight = new THREE.Mesh(winPostGeo, beamMat);
    winRight.position.set(2.52, CABIN_FLOOR_Y + 1.55, -CABIN_HALF_D);
    this.group.add(winRight);

    // Perimeter AABB colliders (leaving south door opening clear)
    const t = 0.22;
    this.staticColliders.push(
      // North lakeside wall / window sill
      { minX: -CABIN_HALF_W - t, maxX: CABIN_HALF_W + t, minZ: -CABIN_HALF_D - t, maxZ: -CABIN_HALF_D + t },
      // West wall
      { minX: -CABIN_HALF_W - t, maxX: -CABIN_HALF_W + t, minZ: -CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t },
      // East wall
      { minX: CABIN_HALF_W - t, maxX: CABIN_HALF_W + t, minZ: -CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t },
      // South wall left of door
      { minX: -CABIN_HALF_W - t, maxX: -0.64, minZ: CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t },
      // South wall right of door
      { minX: 0.64, maxX: CABIN_HALF_W + t, minZ: CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t }
    );
  }

  private buildDoor(): void {
    // Hinge at left post (-0.6, CABIN_FLOOR_Y, CABIN_HALF_D)
    this.doorPivot.position.set(-0.6, CABIN_FLOOR_Y, CABIN_HALF_D);

    const doorMat = new THREE.MeshStandardMaterial({
      color: 0x6b472b,
      roughness: 0.84,
    });
    const handleMat = new THREE.MeshStandardMaterial({
      color: 0xc29b5a,
      roughness: 0.35,
      metalness: 0.78,
    });

    const panel = new THREE.Mesh(new THREE.BoxGeometry(1.18, 2.18, 0.08), doorMat);
    panel.position.set(0.59, 1.09, 0);
    panel.castShadow = true;
    panel.receiveShadow = true;
    this.doorPivot.add(panel);

    // Cross braces for rustic wood look
    const braceTop = new THREE.Mesh(new THREE.BoxGeometry(1.06, 0.14, 0.11), doorMat);
    braceTop.position.set(0.59, 1.75, 0);
    this.doorPivot.add(braceTop);

    const braceBot = new THREE.Mesh(new THREE.BoxGeometry(1.06, 0.14, 0.11), doorMat);
    braceBot.position.set(0.59, 0.45, 0);
    this.doorPivot.add(braceBot);

    // Brass handles on both sides
    const handleIn = new THREE.Mesh(new THREE.SphereGeometry(0.05, 8, 8), handleMat);
    handleIn.position.set(1.02, 1.04, -0.075);
    this.doorPivot.add(handleIn);

    const handleOut = handleIn.clone();
    handleOut.position.z = 0.075;
    this.doorPivot.add(handleOut);

    this.group.add(this.doorPivot);
  }

  private buildWorkbench(): void {
    const bench = new THREE.Group();
    bench.position.set(2.25, CABIN_FLOOR_Y, 1.55);

    const woodMat = new THREE.MeshStandardMaterial({ color: 0x86613e, roughness: 0.85 });
    const darkWood = new THREE.MeshStandardMaterial({ color: 0x5a3e25, roughness: 0.9 });
    const metalMat = new THREE.MeshStandardMaterial({
      color: 0x737980,
      roughness: 0.45,
      metalness: 0.72,
    });

    const top = new THREE.Mesh(new THREE.BoxGeometry(1.3, 0.09, 0.72), woodMat);
    top.position.y = 0.84;
    top.castShadow = true;
    top.receiveShadow = true;
    bench.add(top);
    this.surfaceMeshes.push(top);

    const shelf = new THREE.Mesh(new THREE.BoxGeometry(1.16, 0.05, 0.58), darkWood);
    shelf.position.y = 0.28;
    shelf.receiveShadow = true;
    bench.add(shelf);

    const legGeo = new THREE.BoxGeometry(0.08, 0.82, 0.08);
    const legOffsets: Array<[number, number]> = [
      [-0.56, -0.28],
      [0.56, -0.28],
      [-0.56, 0.28],
      [0.56, 0.28],
    ];
    for (const [lx, lz] of legOffsets) {
      const leg = new THREE.Mesh(legGeo, darkWood);
      leg.position.set(lx, 0.41, lz);
      leg.castShadow = true;
      bench.add(leg);
    }

    // Small decorative hammer on bench
    const hammerHandle = new THREE.Mesh(
      new THREE.CylinderGeometry(0.018, 0.02, 0.28, 6),
      woodMat
    );
    hammerHandle.rotation.z = Math.PI * 0.45;
    hammerHandle.rotation.y = 0.4;
    hammerHandle.position.set(-0.28, 0.91, 0.08);
    bench.add(hammerHandle);

    const hammerHead = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.05, 0.05), metalMat);
    hammerHead.position.set(-0.14, 0.92, 0.02);
    hammerHead.rotation.y = 0.4;
    bench.add(hammerHead);

    this.group.add(bench);

    // Workbench collider
    this.staticColliders.push({
      minX: 2.25 - 0.68,
      maxX: 2.25 + 0.68,
      minZ: 1.55 - 0.38,
      maxZ: 1.55 + 0.38,
    });
  }

  private buildStage1WallsAndRoof(): void {
    const wallMat = new THREE.MeshStandardMaterial({
      color: 0x7b583a,
      roughness: 0.88,
    });
    const roofMat = new THREE.MeshStandardMaterial({
      color: 0x3f3734,
      roughness: 0.92,
    });
    const ceilingMat = new THREE.MeshStandardMaterial({
      color: 0x674931,
      roughness: 0.9,
    });

    const wallCenterY = CABIN_FLOOR_Y + CABIN_WALL_H * 0.5;

    // West & East full walls
    const sideWallGeo = new THREE.BoxGeometry(0.16, CABIN_WALL_H, CABIN_HALF_D * 2);
    const westWall = new THREE.Mesh(sideWallGeo, wallMat);
    westWall.position.set(-CABIN_HALF_W, wallCenterY, 0);
    westWall.castShadow = true;
    westWall.receiveShadow = true;
    this.stage1Group.add(westWall);
    this.wallMeshes.push(westWall);

    const eastWall = new THREE.Mesh(sideWallGeo, wallMat);
    eastWall.position.set(CABIN_HALF_W, wallCenterY, 0);
    eastWall.castShadow = true;
    eastWall.receiveShadow = true;
    this.stage1Group.add(eastWall);
    this.wallMeshes.push(eastWall);

    // South wall segments around door
    const southSideGeo = new THREE.BoxGeometry(CABIN_HALF_W - 0.68, CABIN_WALL_H, 0.16);
    const southLeft = new THREE.Mesh(southSideGeo, wallMat);
    southLeft.position.set(-(CABIN_HALF_W + 0.68) * 0.5, wallCenterY, CABIN_HALF_D);
    southLeft.castShadow = true;
    southLeft.receiveShadow = true;
    this.stage1Group.add(southLeft);
    this.wallMeshes.push(southLeft);

    const southRight = new THREE.Mesh(southSideGeo, wallMat);
    southRight.position.set((CABIN_HALF_W + 0.68) * 0.5, wallCenterY, CABIN_HALF_D);
    southRight.castShadow = true;
    southRight.receiveShadow = true;
    this.stage1Group.add(southRight);
    this.wallMeshes.push(southRight);

    const southTransom = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.62, 0.16), wallMat);
    southTransom.position.set(0, CABIN_FLOOR_Y + 2.59, CABIN_HALF_D);
    southTransom.castShadow = true;
    this.stage1Group.add(southTransom);

    // North wall framing around the huge lakeside window opening
    const northLow = new THREE.Mesh(new THREE.BoxGeometry(CABIN_HALF_W * 2, 0.46, 0.16), wallMat);
    northLow.position.set(0, CABIN_FLOOR_Y + 0.23, -CABIN_HALF_D);
    northLow.castShadow = true;
    northLow.receiveShadow = true;
    this.stage1Group.add(northLow);

    const northTop = new THREE.Mesh(new THREE.BoxGeometry(CABIN_HALF_W * 2, 0.28, 0.16), wallMat);
    northTop.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H - 0.14, -CABIN_HALF_D);
    northTop.castShadow = true;
    this.stage1Group.add(northTop);

    const northSideGeo = new THREE.BoxGeometry(0.7, CABIN_WALL_H, 0.16);
    const northLeft = new THREE.Mesh(northSideGeo, wallMat);
    northLeft.position.set(-CABIN_HALF_W + 0.35, wallCenterY, -CABIN_HALF_D);
    northLeft.castShadow = true;
    this.stage1Group.add(northLeft);

    const northRight = new THREE.Mesh(northSideGeo, wallMat);
    northRight.position.set(CABIN_HALF_W - 0.35, wallCenterY, -CABIN_HALF_D);
    northRight.castShadow = true;
    this.stage1Group.add(northRight);

    // Flat wooden inner ceiling (also serves as ceiling placement target)
    const ceiling = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2, 0.1, CABIN_HALF_D * 2),
      ceilingMat
    );
    ceiling.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H - 0.04, 0);
    ceiling.receiveShadow = true;
    this.stage1Group.add(ceiling);
    this.ceilingMeshes.push(ceiling);

    // Sloped pitched gable roof (two tilted panels + gable triangles)
    const roofSlopeW = 3.95;
    const roofLen = CABIN_HALF_D * 2 + 1.1;
    const roofPanelGeo = new THREE.BoxGeometry(roofSlopeW, 0.16, roofLen);

    const roofLeft = new THREE.Mesh(roofPanelGeo, roofMat);
    roofLeft.position.set(-1.72, CABIN_FLOOR_Y + CABIN_WALL_H + 0.68, 0);
    roofLeft.rotation.z = 0.36;
    roofLeft.castShadow = true;
    roofLeft.receiveShadow = true;
    this.stage1Group.add(roofLeft);

    const roofRight = new THREE.Mesh(roofPanelGeo, roofMat);
    roofRight.position.set(1.72, CABIN_FLOOR_Y + CABIN_WALL_H + 0.68, 0);
    roofRight.rotation.z = -0.36;
    roofRight.castShadow = true;
    roofRight.receiveShadow = true;
    this.stage1Group.add(roofRight);

    // Gable fill triangles (north & south)
    const gableShape = new THREE.Shape();
    gableShape.moveTo(-CABIN_HALF_W, 0);
    gableShape.lineTo(CABIN_HALF_W, 0);
    gableShape.lineTo(0, 1.32);
    gableShape.closePath();

    const gableGeo = new THREE.ShapeGeometry(gableShape);
    const gableFront = new THREE.Mesh(gableGeo, wallMat);
    gableFront.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H, CABIN_HALF_D + 0.01);
    this.stage1Group.add(gableFront);

    const gableBack = new THREE.Mesh(gableGeo, wallMat);
    gableBack.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H, -CABIN_HALF_D - 0.01);
    gableBack.rotation.y = Math.PI;
    this.stage1Group.add(gableBack);
  }

  private buildStage2LakesideWindow(): void {
    const frameMat = new THREE.MeshStandardMaterial({
      color: 0x4b3320,
      roughness: 0.78,
    });
    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0xcbe4f5,
      transparent: true,
      opacity: 0.24,
      roughness: 0.08,
      metalness: 0.05,
      reflectivity: 0.85,
      depthWrite: false,
      side: THREE.DoubleSide,
    });

    const winW = 4.92;
    const winH = 2.16;
    const winY = CABIN_FLOOR_Y + 1.55;
    const winZ = -CABIN_HALF_D;

    // Large panoramic translucent glass pane
    const glass = new THREE.Mesh(new THREE.PlaneGeometry(winW, winH), glassMat);
    glass.position.set(0, winY, winZ);
    this.stage2Group.add(glass);

    // Wooden vertical mullions & horizontal transom bar
    const mullionGeo = new THREE.BoxGeometry(0.08, winH, 0.14);
    for (const mx of [-1.22, 0, 1.22]) {
      const m = new THREE.Mesh(mullionGeo, frameMat);
      m.position.set(mx, winY, winZ);
      m.castShadow = true;
      this.stage2Group.add(m);
    }

    const crossBar = new THREE.Mesh(new THREE.BoxGeometry(winW, 0.07, 0.14), frameMat);
    crossBar.position.set(0, winY + 0.45, winZ);
    crossBar.castShadow = true;
    this.stage2Group.add(crossBar);
  }
}
