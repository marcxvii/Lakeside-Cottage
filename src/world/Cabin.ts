import * as THREE from 'three';
import type { AABB } from '../core/InputCollision';
import type { RoofBounds } from '../core/TimeWeather';
import { getProceduralTextures } from './ProceduralTextures';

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
  private readonly roofSnowGroup = new THREE.Group();
  private readonly doorPivot = new THREE.Group();
  private readonly warmLight: THREE.PointLight;
  private readonly porchLight: THREE.PointLight;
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

    // Cozy warm outdoor porch lantern next to the front door (always welcoming!)
    const porchGroup = new THREE.Group();
    porchGroup.position.set(1.05, CABIN_FLOOR_Y + 2.02, CABIN_HALF_D + 0.22);

    const bracket = new THREE.Mesh(
      new THREE.BoxGeometry(0.06, 0.06, 0.24),
      new THREE.MeshStandardMaterial({ color: 0x3b332d, roughness: 0.7, metalness: 0.5 })
    );
    bracket.position.set(0, 0.12, -0.08);
    porchGroup.add(bracket);

    const lanternGlow = new THREE.Mesh(
      new THREE.BoxGeometry(0.16, 0.22, 0.16),
      new THREE.MeshStandardMaterial({
        color: 0xfff0c8,
        emissive: 0xffb34d,
        emissiveIntensity: 1.6,
        roughness: 0.25,
      })
    );
    porchGroup.add(lanternGlow);

    this.porchLight = new THREE.PointLight(0xffbc66, 1.8, 12, 1.5);
    this.porchLight.position.set(0, -0.05, 0.12);
    porchGroup.add(this.porchLight);
    this.group.add(porchGroup);

    // Warm interior pendant light
    const lampGroup = new THREE.Group();
    lampGroup.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H - 0.45, -0.1);

    const cord = new THREE.Mesh(
      new THREE.CylinderGeometry(0.015, 0.015, 0.55, 6),
      new THREE.MeshStandardMaterial({ color: 0x2c2621, roughness: 0.9 })
    );
    cord.position.y = 0.25;
    lampGroup.add(cord);

    const shade = new THREE.Mesh(
      new THREE.ConeGeometry(0.3, 0.22, 14, 1, true),
      new THREE.MeshStandardMaterial({
        color: 0x5c4636,
        roughness: 0.7,
        metalness: 0.2,
        side: THREE.DoubleSide,
      })
    );
    lampGroup.add(shade);

    this.lampBulbMat = new THREE.MeshStandardMaterial({
      color: 0xffe8b8,
      emissive: 0xffb454,
      emissiveIntensity: 0.3,
      roughness: 0.3,
    });
    const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.08, 10, 10), this.lampBulbMat);
    bulb.position.y = -0.05;
    lampGroup.add(bulb);

    this.warmLight = new THREE.PointLight(0xffbd6b, 0, 15, 1.35);
    this.warmLight.position.set(0, -0.14, 0);
    this.warmLight.castShadow = true;
    this.warmLight.shadow.mapSize.width = 512;
    this.warmLight.shadow.mapSize.height = 512;
    this.warmLight.shadow.bias = -0.002;
    lampGroup.add(this.warmLight);

    this.stage1Group.add(lampGroup);
    this.stage1Group.add(this.roofSnowGroup);

    this.group.add(this.stage1Group);
    this.group.add(this.stage2Group);
    scene.add(this.group);

    this.setStage(0);
    this.setRoofSnow(false);
  }

  public setStage(stage: 0 | 1 | 2): void {
    this.stage = stage;
    this.stage1Group.visible = stage >= 1;
    this.stage2Group.visible = stage >= 2;
  }

  public setRoofSnow(enabled: boolean): void {
    this.roofSnowGroup.visible = enabled;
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

    const flicker =
      1 + Math.sin(elapsed * 2.5) * 0.04 + Math.sin(elapsed * 5.8) * 0.018;

    // Porch lantern shines softly during day and warmly bright at dusk/night
    this.porchLight.intensity = THREE.MathUtils.lerp(0.85, 3.1, nightFactor) * flicker;

    // Warm interior light turns on automatically at night or when sheltered indoors
    const shouldGlow = this.stage >= 1 && (nightFactor > 0.3 || isSheltered);
    const targetIntensity = shouldGlow
      ? (isSheltered ? 3.5 : 2.6) * Math.max(0.7, nightFactor) * flicker
      : this.stage >= 1
        ? 0.45
        : 0;

    this.warmLight.intensity = THREE.MathUtils.lerp(
      this.warmLight.intensity,
      targetIntensity,
      Math.min(1, dt * 4.5)
    );
    this.lampBulbMat.emissiveIntensity = shouldGlow ? 1.9 * flicker : 0.25;
  }

  private buildStage0Skeleton(): void {
    const textures = getProceduralTextures();

    const foundationMat = new THREE.MeshStandardMaterial({
      map: textures.stoneWall,
      bumpMap: textures.stoneWallBump,
      bumpScale: 0.03,
      color: 0xdad6ce,
      roughness: 0.92,
    });
    const floorMat = new THREE.MeshStandardMaterial({
      map: textures.woodFloor,
      bumpMap: textures.woodPlanksBump,
      bumpScale: 0.018,
      color: 0xe6d3bc,
      roughness: 0.8,
    });
    const beamMat = new THREE.MeshStandardMaterial({
      map: textures.bark,
      color: 0x8c6340,
      roughness: 0.86,
    });

    // Stone masonry foundation
    const foundation = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2 + 0.32, CABIN_FLOOR_Y, CABIN_HALF_D * 2 + 0.32),
      foundationMat
    );
    foundation.position.set(0, CABIN_FLOOR_Y * 0.5 - 0.05, 0);
    foundation.receiveShadow = true;
    this.group.add(foundation);

    // Warm textured wooden floor planks
    const floor = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2, 0.12, CABIN_HALF_D * 2),
      floorMat
    );
    floor.position.set(0, CABIN_FLOOR_Y - 0.06, 0);
    floor.receiveShadow = true;
    this.group.add(floor);
    this.floorMeshes.push(floor);

    // Front wooden entry step
    const step = new THREE.Mesh(new THREE.BoxGeometry(1.8, 0.18, 0.58), floorMat);
    step.position.set(0, 0.09, CABIN_HALF_D + 0.34);
    step.receiveShadow = true;
    step.castShadow = true;
    this.group.add(step);

    // Corner & mid timber pillars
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

    // Door frame posts & lintel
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

    // Panoramic north window frame
    const sill = new THREE.Mesh(new THREE.BoxGeometry(5.2, 0.14, 0.26), beamMat);
    sill.position.set(0, CABIN_FLOOR_Y + 0.45, -CABIN_HALF_D);
    sill.castShadow = true;
    this.group.add(sill);

    const winHeader = new THREE.Mesh(new THREE.BoxGeometry(5.2, 0.14, 0.26), beamMat);
    winHeader.position.set(0, CABIN_FLOOR_Y + 2.65, -CABIN_HALF_D);
    winHeader.castShadow = true;
    this.group.add(winHeader);

    const winPostGeo = new THREE.BoxGeometry(0.16, 2.25, 0.26);
    const winLeft = new THREE.Mesh(winPostGeo, beamMat);
    winLeft.position.set(-2.52, CABIN_FLOOR_Y + 1.55, -CABIN_HALF_D);
    this.group.add(winLeft);

    const winRight = new THREE.Mesh(winPostGeo, beamMat);
    winRight.position.set(2.52, CABIN_FLOOR_Y + 1.55, -CABIN_HALF_D);
    this.group.add(winRight);

    // Perimeter AABB colliders
    const t = 0.22;
    this.staticColliders.push(
      { minX: -CABIN_HALF_W - t, maxX: CABIN_HALF_W + t, minZ: -CABIN_HALF_D - t, maxZ: -CABIN_HALF_D + t },
      { minX: -CABIN_HALF_W - t, maxX: -CABIN_HALF_W + t, minZ: -CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t },
      { minX: CABIN_HALF_W - t, maxX: CABIN_HALF_W + t, minZ: -CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t },
      { minX: -CABIN_HALF_W - t, maxX: -0.64, minZ: CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t },
      { minX: 0.64, maxX: CABIN_HALF_W + t, minZ: CABIN_HALF_D - t, maxZ: CABIN_HALF_D + t }
    );
  }

  private buildDoor(): void {
    const textures = getProceduralTextures();
    this.doorPivot.position.set(-0.6, CABIN_FLOOR_Y, CABIN_HALF_D);

    const doorMat = new THREE.MeshStandardMaterial({
      map: textures.woodPlanks,
      bumpMap: textures.woodPlanksBump,
      bumpScale: 0.02,
      color: 0xd9be9e,
      roughness: 0.8,
    });
    const trimMat = new THREE.MeshStandardMaterial({
      color: 0x7a5536,
      roughness: 0.84,
    });
    const handleMat = new THREE.MeshStandardMaterial({
      color: 0xdcb368,
      roughness: 0.3,
      metalness: 0.8,
    });

    const panel = new THREE.Mesh(new THREE.BoxGeometry(1.18, 2.18, 0.08), doorMat);
    panel.position.set(0.59, 1.09, 0);
    panel.castShadow = true;
    panel.receiveShadow = true;
    this.doorPivot.add(panel);

    const braceTop = new THREE.Mesh(new THREE.BoxGeometry(1.08, 0.14, 0.11), trimMat);
    braceTop.position.set(0.59, 1.75, 0);
    this.doorPivot.add(braceTop);

    const braceBot = new THREE.Mesh(new THREE.BoxGeometry(1.08, 0.14, 0.11), trimMat);
    braceBot.position.set(0.59, 0.45, 0);
    this.doorPivot.add(braceBot);

    const handleIn = new THREE.Mesh(new THREE.SphereGeometry(0.052, 8, 8), handleMat);
    handleIn.position.set(1.02, 1.04, -0.075);
    this.doorPivot.add(handleIn);

    const handleOut = handleIn.clone();
    handleOut.position.z = 0.075;
    this.doorPivot.add(handleOut);

    this.group.add(this.doorPivot);
  }

  private buildWorkbench(): void {
    const textures = getProceduralTextures();
    const bench = new THREE.Group();
    bench.position.set(2.25, CABIN_FLOOR_Y, 1.55);

    const woodMat = new THREE.MeshStandardMaterial({
      map: textures.woodFloor,
      color: 0xe3cba9,
      roughness: 0.82,
    });
    const darkWood = new THREE.MeshStandardMaterial({
      map: textures.bark,
      color: 0x7c5838,
      roughness: 0.88,
    });
    const metalMat = new THREE.MeshStandardMaterial({
      color: 0x899199,
      roughness: 0.42,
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
    for (const [lx, lz] of [
      [-0.56, -0.28],
      [0.56, -0.28],
      [-0.56, 0.28],
      [0.56, 0.28],
    ]) {
      const leg = new THREE.Mesh(legGeo, darkWood);
      leg.position.set(lx, 0.41, lz);
      leg.castShadow = true;
      bench.add(leg);
    }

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

    this.staticColliders.push({
      minX: 2.25 - 0.68,
      maxX: 2.25 + 0.68,
      minZ: 1.55 - 0.38,
      maxZ: 1.55 + 0.38,
    });
  }

  private buildStage1WallsAndRoof(): void {
    const textures = getProceduralTextures();
    const wallMat = new THREE.MeshStandardMaterial({
      map: textures.woodPlanks,
      bumpMap: textures.woodPlanksBump,
      bumpScale: 0.025,
      color: 0xe8d5be,
      roughness: 0.84,
    });
    const roofMat = new THREE.MeshStandardMaterial({
      map: textures.roofShingles,
      color: 0xc9bdb2,
      roughness: 0.9,
    });
    const ceilingMat = new THREE.MeshStandardMaterial({
      map: textures.woodFloor,
      color: 0xd9c0a3,
      roughness: 0.88,
    });
    const stoneMat = new THREE.MeshStandardMaterial({
      map: textures.stoneWall,
      bumpMap: textures.stoneWallBump,
      bumpScale: 0.03,
      color: 0xd6d2ca,
      roughness: 0.92,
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

    // North wall framing around panoramic window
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

    // Flat wooden inner ceiling
    const ceiling = new THREE.Mesh(
      new THREE.BoxGeometry(CABIN_HALF_W * 2, 0.1, CABIN_HALF_D * 2),
      ceilingMat
    );
    ceiling.position.set(0, CABIN_FLOOR_Y + CABIN_WALL_H - 0.04, 0);
    ceiling.receiveShadow = true;
    this.stage1Group.add(ceiling);
    this.ceilingMeshes.push(ceiling);

    // Sloped pitched gable roof
    const roofSlopeW = 4.05;
    const roofLen = CABIN_HALF_D * 2 + 1.25;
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

    // Cozy stone chimney rising through the roof
    const chimney = new THREE.Mesh(new THREE.BoxGeometry(0.68, 1.55, 0.68), stoneMat);
    chimney.position.set(-1.55, CABIN_FLOOR_Y + CABIN_WALL_H + 1.35, -0.75);
    chimney.castShadow = true;
    this.stage1Group.add(chimney);

    // Snow blanket on roof (shown in snowy_mountain biome)
    const snowMat = new THREE.MeshStandardMaterial({
      color: 0xf4f8fc,
      roughness: 0.84,
    });
    const snowGeo = new THREE.BoxGeometry(roofSlopeW + 0.08, 0.14, roofLen + 0.08);
    const snowLeft = new THREE.Mesh(snowGeo, snowMat);
    snowLeft.position.set(-1.72, CABIN_FLOOR_Y + CABIN_WALL_H + 0.8, 0);
    snowLeft.rotation.z = 0.36;
    snowLeft.receiveShadow = true;
    this.roofSnowGroup.add(snowLeft);

    const snowRight = new THREE.Mesh(snowGeo, snowMat);
    snowRight.position.set(1.72, CABIN_FLOOR_Y + CABIN_WALL_H + 0.8, 0);
    snowRight.rotation.z = -0.36;
    snowRight.receiveShadow = true;
    this.roofSnowGroup.add(snowRight);

    // Gable triangles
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
      color: 0x6b4a2e,
      roughness: 0.76,
    });
    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0xd8eefc,
      transparent: true,
      opacity: 0.22,
      roughness: 0.06,
      metalness: 0.04,
      reflectivity: 0.9,
      depthWrite: false,
      side: THREE.DoubleSide,
    });

    const winW = 4.92;
    const winH = 2.16;
    const winY = CABIN_FLOOR_Y + 1.55;
    const winZ = -CABIN_HALF_D;

    const glass = new THREE.Mesh(new THREE.PlaneGeometry(winW, winH), glassMat);
    glass.position.set(0, winY, winZ);
    this.stage2Group.add(glass);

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
