import * as THREE from 'three';
import { MATERIAL_META, type MaterialId } from '../ai-craft/types';
import type { BiomeDefinition } from './BiomeConfig';
import { getProceduralTextures } from './ProceduralTextures';
import type { TerrainLake } from './TerrainLake';

export interface ScavengeNode {
  id: string;
  name: string;
  position: THREE.Vector3;
  drops: MaterialId[];
  nextDropIdx: number;
  ringMesh: THREE.Mesh;
  cooldown: number;
}

export class ScavengePoints {
  public readonly group = new THREE.Group();
  public nodes: ScavengeNode[] = [];

  constructor(scene: THREE.Scene, terrain: TerrainLake, biome: BiomeDefinition) {
    scene.add(this.group);
    this.rebuild(terrain, biome);
  }

  public rebuild(terrain: TerrainLake, biome: BiomeDefinition): void {
    while (this.group.children.length > 0) {
      this.group.remove(this.group.children[0]);
    }
    this.nodes = [];

    this.createPineLogs(terrain, biome.scavengeCoords.pineLogs);
    this.createBoathouse(terrain, biome.scavengeCoords.boathouse, biome.waterMode === 'stream');
    this.createOldTent(terrain, biome.scavengeCoords.oldTent);
    this.createGeneratorShed(terrain, biome.scavengeCoords.generatorShed);
  }

  private createGlowRing(x: number, y: number, z: number, radius = 1.75): THREE.Mesh {
    const ringGeo = new THREE.RingGeometry(radius - 0.14, radius, 36);
    ringGeo.rotateX(-Math.PI / 2);
    const ringMat = new THREE.MeshBasicMaterial({
      color: 0xffcf78,
      transparent: true,
      opacity: 0.48,
      side: THREE.DoubleSide,
      depthWrite: false,
    });
    const ring = new THREE.Mesh(ringGeo, ringMat);
    ring.position.set(x, y + 0.08, z);
    this.group.add(ring);
    return ring;
  }

  private createPineLogs(terrain: TerrainLake, [x, z]: [number, number]): void {
    const y = terrain.getHeightAt(x, z);
    const textures = getProceduralTextures();

    const logMat = new THREE.MeshStandardMaterial({
      map: textures.bark,
      color: 0x9b724f,
      roughness: 0.9,
    });
    const barkMat = new THREE.MeshStandardMaterial({
      map: textures.bark,
      color: 0x765338,
      roughness: 0.94,
    });

    const pile = new THREE.Group();
    pile.position.set(x, y, z);

    const logOffsets: Array<[number, number, number, number]> = [
      [0, 0.22, 0, 0.15],
      [0.15, 0.22, 0.48, -0.08],
      [-0.1, 0.22, -0.45, 0.22],
      [0.05, 0.56, 0.18, 0.05],
      [-0.08, 0.54, -0.25, -0.14],
    ];
    for (const [lx, ly, lz, rotY] of logOffsets) {
      const log = new THREE.Mesh(
        new THREE.CylinderGeometry(0.2, 0.23, 2.7, 10),
        lx > 0 ? logMat : barkMat
      );
      log.rotation.z = Math.PI / 2;
      log.rotation.y = rotY;
      log.position.set(lx, ly, lz);
      log.castShadow = true;
      log.receiveShadow = true;
      pile.add(log);
    }

    this.group.add(pile);
    const ringMesh = this.createGlowRing(x, y, z, 1.95);

    this.nodes.push({
      id: 'pine_logs',
      name: '松林倒木堆',
      position: new THREE.Vector3(x, y + 0.7, z),
      drops: ['driftwood'],
      nextDropIdx: 0,
      ringMesh,
      cooldown: 0,
    });
  }

  private createBoathouse(
    terrain: TerrainLake,
    [x, z]: [number, number],
    isStream: boolean
  ): void {
    const y = Math.max(terrain.waterLevel + 0.4, terrain.getHeightAt(x, z));
    const textures = getProceduralTextures();

    const woodMat = new THREE.MeshStandardMaterial({
      map: textures.woodPlanks,
      color: 0xbba48d,
      roughness: 0.88,
    });
    const metalMat = new THREE.MeshStandardMaterial({
      map: textures.roofShingles,
      color: 0x8998a3,
      roughness: 0.65,
      metalness: 0.35,
    });
    const glassMat = new THREE.MeshPhysicalMaterial({
      color: 0xcbe8fa,
      transparent: true,
      opacity: 0.55,
      roughness: 0.12,
    });

    const house = new THREE.Group();
    house.position.set(x, y, z);
    house.rotation.y = -0.28;

    const deck = new THREE.Mesh(new THREE.BoxGeometry(3.4, 0.18, 2.8), woodMat);
    deck.position.y = 0.09;
    deck.receiveShadow = true;
    house.add(deck);

    for (const [px, pz] of [
      [-1.4, -1.1],
      [1.4, -1.1],
      [-1.4, 1.1],
      [1.4, 1.1],
    ]) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(0.16, 2.1, 0.16), woodMat);
      post.position.set(px, 1.1, pz);
      post.castShadow = true;
      house.add(post);
    }

    const roof = new THREE.Mesh(new THREE.BoxGeometry(3.8, 0.12, 3.2), metalMat);
    roof.position.set(0, 2.22, 0);
    roof.rotation.z = 0.12;
    roof.castShadow = true;
    house.add(roof);

    const pane1 = new THREE.Mesh(new THREE.BoxGeometry(0.95, 1.15, 0.05), glassMat);
    pane1.position.set(-0.6, 0.72, 0.5);
    pane1.rotation.x = -0.18;
    house.add(pane1);

    const crate = new THREE.Mesh(new THREE.BoxGeometry(0.75, 0.65, 0.75), woodMat);
    crate.position.set(0.7, 0.5, -0.2);
    crate.castShadow = true;
    house.add(crate);

    this.group.add(house);
    const ringMesh = this.createGlowRing(x, y, z, 2.3);

    this.nodes.push({
      id: 'boathouse',
      name: isStream ? '溪畔旧木棚' : '湖边废弃船屋',
      position: new THREE.Vector3(x, y + 0.9, z),
      drops: ['salvaged_glass', 'scrap_metal'],
      nextDropIdx: 0,
      ringMesh,
      cooldown: 0,
    });
  }

  private createOldTent(terrain: TerrainLake, [x, z]: [number, number]): void {
    const y = Math.max(terrain.waterLevel + 0.4, terrain.getHeightAt(x, z));
    const textures = getProceduralTextures();

    const canvasMat = new THREE.MeshStandardMaterial({
      color: 0xd4c3a3,
      roughness: 0.92,
      side: THREE.DoubleSide,
    });
    const stoneMat = new THREE.MeshStandardMaterial({
      map: textures.stoneWall,
      color: 0x9fa3a1,
      roughness: 0.9,
      flatShading: true,
    });

    const camp = new THREE.Group();
    camp.position.set(x, y, z);
    camp.rotation.y = 0.45;

    const tent = new THREE.Mesh(new THREE.ConeGeometry(1.45, 1.65, 4), canvasMat);
    tent.position.y = 0.82;
    tent.rotation.y = Math.PI / 4;
    tent.castShadow = true;
    tent.receiveShadow = true;
    camp.add(tent);

    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      const stone = new THREE.Mesh(new THREE.DodecahedronGeometry(0.22, 0), stoneMat);
      stone.position.set(1.55 + Math.cos(a) * 0.45, 0.14, 0.5 + Math.sin(a) * 0.45);
      stone.castShadow = true;
      camp.add(stone);
    }

    this.group.add(camp);
    const ringMesh = this.createGlowRing(x, y, z, 2.05);

    this.nodes.push({
      id: 'old_tent',
      name: '岸边旧帐篷',
      position: new THREE.Vector3(x, y + 0.8, z),
      drops: ['rough_fabric', 'weathered_stone'],
      nextDropIdx: 0,
      ringMesh,
      cooldown: 0,
    });
  }

  private createGeneratorShed(terrain: TerrainLake, [x, z]: [number, number]): void {
    const y = terrain.getHeightAt(x, z);

    const rustMat = new THREE.MeshStandardMaterial({
      color: 0x91664f,
      roughness: 0.78,
      metalness: 0.4,
    });
    const copperMat = new THREE.MeshStandardMaterial({
      color: 0xd4844e,
      roughness: 0.38,
      metalness: 0.78,
    });
    const frameMat = new THREE.MeshStandardMaterial({
      color: 0x576068,
      roughness: 0.68,
      metalness: 0.55,
    });

    const shed = new THREE.Group();
    shed.position.set(x, y, z);
    shed.rotation.y = -0.6;

    const body = new THREE.Mesh(new THREE.BoxGeometry(1.5, 1.05, 0.95), rustMat);
    body.position.set(0, 0.58, 0);
    body.castShadow = true;
    body.receiveShadow = true;
    shed.add(body);

    const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.9, 8), frameMat);
    pipe.position.set(0.55, 1.25, -0.2);
    shed.add(pipe);

    const spool = new THREE.Mesh(new THREE.TorusGeometry(0.28, 0.08, 8, 18), copperMat);
    spool.rotation.x = Math.PI / 2;
    spool.position.set(-1.1, 0.14, 0.4);
    spool.castShadow = true;
    shed.add(spool);

    const canopy = new THREE.Mesh(new THREE.BoxGeometry(2.6, 0.1, 2.0), frameMat);
    canopy.position.set(0, 2.05, 0);
    canopy.rotation.z = -0.1;
    canopy.castShadow = true;
    shed.add(canopy);

    for (const [px, pz] of [
      [-1.1, -0.8],
      [1.1, -0.8],
      [-1.1, 0.8],
      [1.1, 0.8],
    ]) {
      const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 2.05, 6), frameMat);
      pole.position.set(px, 1.02, pz);
      shed.add(pole);
    }

    this.group.add(shed);
    const ringMesh = this.createGlowRing(x, y, z, 2.1);

    this.nodes.push({
      id: 'generator_shed',
      name: '树林废弃发电机棚',
      position: new THREE.Vector3(x, y + 0.9, z),
      drops: ['copper_wire', 'scrap_metal'],
      nextDropIdx: 0,
      ringMesh,
      cooldown: 0,
    });
  }

  public getNearestInteractable(playerPos: THREE.Vector3): ScavengeNode | null {
    let best: ScavengeNode | null = null;
    let bestDist = 3.7;

    for (const node of this.nodes) {
      const d = Math.hypot(playerPos.x - node.position.x, playerPos.z - node.position.z);
      if (d < bestDist) {
        bestDist = d;
        best = node;
      }
    }
    return best;
  }

  public scavenge(node: ScavengeNode): { materialId: MaterialId; label: string } | null {
    if (node.cooldown > 0) return null;

    const materialId = node.drops[node.nextDropIdx % node.drops.length];
    node.nextDropIdx += 1;
    node.cooldown = 0.45;
    return {
      materialId,
      label: MATERIAL_META[materialId].name,
    };
  }

  public update(dt: number, elapsed: number): void {
    for (let i = 0; i < this.nodes.length; i++) {
      const node = this.nodes[i];
      if (node.cooldown > 0) {
        node.cooldown = Math.max(0, node.cooldown - dt);
      }
      const pulse = 0.34 + 0.24 * (0.5 + 0.5 * Math.sin(elapsed * 2.4 + i * 1.3));
      const mat = node.ringMesh.material as THREE.MeshBasicMaterial;
      mat.opacity = pulse;
      const scale = 0.96 + 0.06 * Math.sin(elapsed * 2.4 + i * 1.3);
      node.ringMesh.scale.set(scale, scale, 1);
    }
  }
}
