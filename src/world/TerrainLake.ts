import * as THREE from 'three';
import type { AABB } from '../core/InputCollision';
import { BIOMES, type BiomeDefinition } from './BiomeConfig';
import { getProceduralTextures } from './ProceduralTextures';

export class TerrainLake {
  public readonly group = new THREE.Group();
  public readonly waterLevel = -0.55;
  public colliders: AABB[] = [];

  private biome: BiomeDefinition = BIOMES.lakeside;
  private waterMat: THREE.ShaderMaterial | null = null;
  private bridgeCenterZ = -6.0;

  constructor(scene: THREE.Scene, initialBiome: BiomeDefinition = BIOMES.lakeside) {
    scene.add(this.group);
    this.setBiome(initialBiome);
  }

  public getBiome(): BiomeDefinition {
    return this.biome;
  }

  public setBiome(biome: BiomeDefinition): void {
    this.biome = biome;
    this.clearGroup();
    this.colliders = [];

    this.buildTerrain();
    this.buildWater();
    if (biome.waterMode === 'stream') {
      this.buildStreamBridge();
      this.buildMountainRing();
    }
    this.buildVegetation();
    this.buildShoreRocks();
  }

  private clearGroup(): void {
    while (this.group.children.length > 0) {
      this.group.remove(this.group.children[0]);
    }
    this.waterMat = null;
  }

  /** Centerline Z of the winding mountain stream as a function of X */
  public getStreamCenterZ(x: number): number {
    return -6.0 + Math.sin(x * 0.085) * 2.1 + Math.cos(x * 0.04) * 0.85;
  }

  /** Shoreline Z boundary for lake biome */
  public getLakeEdgeZ(x: number): number {
    const shorelineCurve = Math.sin(x * 0.09) * 1.1 + Math.cos(x * 0.045) * 0.7;
    return -6.5 + shorelineCurve;
  }

  /** Returns bridge deck height if player is on the wooden footbridge over the stream */
  public getBridgeHeightAt(x: number, z: number): number | null {
    if (this.biome.waterMode !== 'stream') return null;
    const bz = this.getStreamCenterZ(0);
    if (Math.abs(x) <= 1.25 && Math.abs(z - bz) <= 2.95) {
      const t = 1 - Math.abs(z - bz) / 2.95;
      return 0.08 + Math.sin(t * Math.PI * 0.5) * 0.42;
    }
    return null;
  }

  /** Deterministic height function supporting both lakeside and mountain-stream valleys */
  public getHeightAt(x: number, z: number): number {
    const bridgeY = this.getBridgeHeightAt(x, z);
    if (bridgeY !== null) {
      return bridgeY;
    }

    // Keep cabin yard flat around y = 0
    const cabinDist = Math.hypot(x * 0.85, (z - 0.5) * 0.95);
    const cabinFlat = THREE.MathUtils.smoothstep(cabinDist, 4.8, 10.2);

    // Flatten slightly around the 4 scavenge landmarks
    const spots = Object.values(this.biome.scavengeCoords);
    let landmarkFlat = 1;
    for (const [sx, sz] of spots) {
      const d = Math.hypot(x - sx, z - sz);
      landmarkFlat = Math.min(landmarkFlat, THREE.MathUtils.smoothstep(d, 2.3, 5.2));
    }

    const rawHill =
      (Math.sin(x * 0.085) * Math.cos(z * 0.08) + 1) * 0.65 +
      (Math.sin(x * 0.19 + 1.2) * Math.sin(z * 0.16) + 1) * 0.24;

    if (this.biome.waterMode === 'stream') {
      // Mountain valley rises gently around the perimeter
      const radial = Math.hypot(x, z);
      const valleyBowl = Math.max(0, (radial - 18) * 0.16);
      const streamZ = this.getStreamCenterZ(x);
      const distToStream = Math.abs(z - streamZ);

      // Carve a graceful creek bed (width ~4.4m)
      const streamChannel = 1 - THREE.MathUtils.smoothstep(distToStream, 1.1, 3.6);
      const landElev = (rawHill * 0.9 + valleyBowl) * cabinFlat * landmarkFlat;
      const bankFade = THREE.MathUtils.smoothstep(distToStream, 1.6, 4.2);

      return landElev * bankFade - streamChannel * 1.18;
    }

    // Lake mode
    const backSlope = Math.max(0, (z - 8) * 0.08);
    const lakeEdgeZ = this.getLakeEdgeZ(x);
    let lakeDrop = 0;
    if (z < lakeEdgeZ) {
      const d = lakeEdgeZ - z;
      lakeDrop = -Math.min(3.2, d * 0.3 + d * d * 0.012);
    }

    const landElevation = (rawHill + backSlope) * cabinFlat * landmarkFlat;
    const shoreFade = THREE.MathUtils.smoothstep(z, lakeEdgeZ - 1.0, lakeEdgeZ + 2.5);
    return landElevation * shoreFade + lakeDrop;
  }

  public isWaterBlocked(x: number, z: number): boolean {
    if (this.getBridgeHeightAt(x, z) !== null) return false;

    if (this.biome.waterMode === 'stream') {
      // Allow stepping right up to the shallow pebbles, block only deep center of stream
      const distToStream = Math.abs(z - this.getStreamCenterZ(x));
      return distToStream < 1.35 && this.getHeightAt(x, z) < this.waterLevel - 0.12;
    }

    return z < this.getLakeEdgeZ(x) - 0.8 && this.getHeightAt(x, z) < this.waterLevel + 0.08;
  }

  private buildTerrain(): void {
    const size = 148;
    const segments = 120;
    const geo = new THREE.PlaneGeometry(size, size, segments, segments);
    geo.rotateX(-Math.PI / 2);

    const pos = geo.attributes.position as THREE.BufferAttribute;
    const colors = new Float32Array(pos.count * 3);

    const pal = this.biome.palette;
    const primary = new THREE.Color(pal.groundPrimary);
    const secondary = new THREE.Color(pal.groundSecondary);
    const shore = new THREE.Color(pal.shoreColor);
    const bed = new THREE.Color(0x526268);
    const snowPeak = new THREE.Color(0xf4f8fc);
    const tmp = new THREE.Color();

    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i);
      const z = pos.getZ(i);
      const y = this.getHeightAt(x, z);
      pos.setY(i, y);

      if (y < this.waterLevel - 0.15) {
        tmp.copy(bed);
      } else if (y < this.waterLevel + 0.38) {
        const t = THREE.MathUtils.clamp((y - (this.waterLevel - 0.15)) / 0.53, 0, 1);
        tmp.copy(bed).lerp(shore, t);
      } else if (y < 0.28) {
        const t = THREE.MathUtils.clamp((y - (this.waterLevel + 0.38)) / 0.45, 0, 1);
        tmp.copy(shore).lerp(primary, t);
      } else {
        const n = 0.5 + 0.5 * Math.sin(x * 0.22 + z * 0.19);
        tmp.copy(primary).lerp(secondary, n * 0.6);
        if (this.biome.id === 'snowy_mountain' && y > 3.2) {
          tmp.lerp(snowPeak, THREE.MathUtils.clamp((y - 3.2) / 4.0, 0, 0.75));
        }
      }

      colors[i * 3] = tmp.r;
      colors[i * 3 + 1] = tmp.g;
      colors[i * 3 + 2] = tmp.b;
    }

    geo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    geo.computeVertexNormals();

    const textures = getProceduralTextures();
    const mat = new THREE.MeshStandardMaterial({
      vertexColors: true,
      map: textures.groundDetail,
      roughness: this.biome.id === 'snowy_mountain' ? 0.82 : 0.92,
      metalness: 0.02,
      flatShading: false,
    });

    const terrain = new THREE.Mesh(geo, mat);
    terrain.receiveShadow = true;
    this.group.add(terrain);
  }

  private buildWater(): void {
    const isStream = this.biome.waterMode === 'stream';
    const pal = this.biome.palette;

    const material = new THREE.ShaderMaterial({
      transparent: true,
      uniforms: {
        uTime: { value: 0 },
        uFlowSpeed: { value: isStream ? 2.4 : 0.0 },
        uSunDir: { value: new THREE.Vector3(0.2, 0.5, -0.8).normalize() },
        uSkyColor: { value: new THREE.Color(pal.daySkyHorizon) },
        uDeepColor: { value: new THREE.Color(pal.waterDeep) },
        uShallowColor: { value: new THREE.Color(pal.waterShallow) },
        uSpecColor: { value: new THREE.Color(0xfff4dc) },
        uNightFactor: { value: 0 },
        uFogColor: { value: new THREE.Color(pal.fogDay) },
        uFogDensity: { value: 0.0085 },
      },
      vertexShader: /* glsl */ `
        uniform float uTime;
        uniform float uFlowSpeed;
        varying vec3 vWorldPos;
        varying float vWave;

        void main() {
          vec3 pos = position;
          float flow = uTime * uFlowSpeed;
          float w1 = sin(pos.x * 0.55 - flow + uTime * 1.1) * 0.035;
          float w2 = cos(pos.z * 0.65 - uTime * 0.9) * 0.03;
          float w3 = sin((pos.x + pos.z) * 0.35 - flow * 0.7 + uTime * 1.4) * 0.025;
          pos.y += w1 + w2 + w3;
          vWave = w1 + w2 + w3;

          vec4 worldPosition = modelMatrix * vec4(pos, 1.0);
          vWorldPos = worldPosition.xyz;
          gl_Position = projectionMatrix * viewMatrix * worldPosition;
        }
      `,
      fragmentShader: /* glsl */ `
        uniform float uTime;
        uniform float uFlowSpeed;
        uniform vec3 uSunDir;
        uniform vec3 uSkyColor;
        uniform vec3 uDeepColor;
        uniform vec3 uShallowColor;
        uniform vec3 uSpecColor;
        uniform float uNightFactor;
        uniform vec3 uFogColor;
        uniform float uFogDensity;

        varying vec3 vWorldPos;
        varying float vWave;

        void main() {
          float flow = uTime * uFlowSpeed;
          float nx = cos(vWorldPos.x * 1.4 - flow + uTime * 1.5) * 0.06
                   + sin(vWorldPos.z * 2.2 - uTime * 2.0) * 0.04;
          float nz = sin(vWorldPos.z * 1.6 + uTime * 1.3) * 0.06
                   + cos(vWorldPos.x * 2.0 - flow * 0.8 + uTime * 1.9) * 0.04;
          vec3 normal = normalize(vec3(nx, 1.0, nz));

          vec3 viewDir = normalize(cameraPosition - vWorldPos);
          float fresnel = pow(1.0 - max(dot(viewDir, normal), 0.0), 2.8);

          vec3 baseWater = mix(uDeepColor, uShallowColor, 0.38 + 0.2 * sin(vWorldPos.x * 0.15 - flow * 0.2));
          vec3 waterCol = mix(baseWater, uSkyColor, clamp(fresnel * 0.72 + 0.18, 0.0, 0.88));

          vec3 halfVec = normalize(uSunDir + viewDir);
          float specPower = mix(85.0, 130.0, uNightFactor);
          float spec = pow(max(dot(normal, halfVec), 0.0), specPower);
          float broadSpec = pow(max(dot(normal, halfVec), 0.0), 16.0) * 0.18;
          waterCol += uSpecColor * (spec * 1.35 + broadSpec);

          // Flowing stream sparkle / foam ribbons
          if (uFlowSpeed > 0.1) {
            float ribbon = smoothstep(0.62, 0.92, sin(vWorldPos.x * 1.8 - flow * 2.1 + sin(vWorldPos.z * 2.5)));
            waterCol += vec3(0.24, 0.3, 0.34) * ribbon * 0.55;
          } else {
            waterCol += vec3(0.06, 0.08, 0.09) * smoothstep(0.03, 0.09, vWave);
          }

          float dist = length(cameraPosition - vWorldPos);
          float fogFactor = 1.0 - exp(-pow(dist * uFogDensity, 2.0));
          waterCol = mix(waterCol, uFogColor, clamp(fogFactor, 0.0, 1.0));

          gl_FragColor = vec4(waterCol, isStreamAlpha(uFlowSpeed));
        }

        float isStreamAlpha(float fs) {
          return fs > 0.1 ? 0.82 : 0.89;
        }
      `.replace(
        'gl_FragColor = vec4(waterCol, isStreamAlpha(uFlowSpeed));\n        }\n\n        float isStreamAlpha(float fs) {\n          return fs > 0.1 ? 0.82 : 0.89;\n        }',
        'float alpha = uFlowSpeed > 0.1 ? 0.82 : 0.89;\n          gl_FragColor = vec4(waterCol, alpha);\n        }'
      ),
    });

    this.waterMat = material;

    if (isStream) {
      // Winding ribbon mesh following the stream centerline
      const lengthSegs = 90;
      const widthSegs = 8;
      const geo = new THREE.PlaneGeometry(140, 6.2, lengthSegs, widthSegs);
      geo.rotateX(-Math.PI / 2);
      const pos = geo.attributes.position as THREE.BufferAttribute;
      for (let i = 0; i < pos.count; i++) {
        const x = pos.getX(i);
        const localZ = pos.getZ(i);
        pos.setZ(i, this.getStreamCenterZ(x) + localZ);
      }
      geo.computeVertexNormals();
      const mesh = new THREE.Mesh(geo, material);
      mesh.position.set(0, this.waterLevel, 0);
      this.group.add(mesh);
    } else {
      const geo = new THREE.PlaneGeometry(156, 98, 80, 60);
      geo.rotateX(-Math.PI / 2);
      const mesh = new THREE.Mesh(geo, material);
      mesh.position.set(0, this.waterLevel, -51);
      this.group.add(mesh);
    }
  }

  /** Cozy arched wooden footbridge over the mountain stream right in front of the cabin */
  private buildStreamBridge(): void {
    this.bridgeCenterZ = this.getStreamCenterZ(0);
    const textures = getProceduralTextures();
    const woodMat = new THREE.MeshStandardMaterial({
      map: textures.woodPlanks,
      color: 0xc2986b,
      roughness: 0.85,
    });
    const postMat = new THREE.MeshStandardMaterial({
      map: textures.bark,
      color: 0x7d593d,
      roughness: 0.9,
    });

    const bridge = new THREE.Group();
    bridge.position.set(0, 0, this.bridgeCenterZ);

    const planks = 15;
    const span = 5.6;
    for (let i = 0; i < planks; i++) {
      const u = i / (planks - 1); // 0..1
      const z = (u - 0.5) * span;
      const archY = 0.04 + Math.sin(u * Math.PI) * 0.42;
      const plank = new THREE.Mesh(new THREE.BoxGeometry(2.35, 0.09, 0.32), woodMat);
      plank.position.set(0, archY, z);
      plank.castShadow = true;
      plank.receiveShadow = true;
      bridge.add(plank);
    }

    // Side handrail posts & rails
    const postOffsets = [-2.5, -1.25, 0, 1.25, 2.5];
    for (const side of [-1.08, 1.08]) {
      for (const pz of postOffsets) {
        const u = (pz + span * 0.5) / span;
        const baseY = 0.04 + Math.sin(u * Math.PI) * 0.42;
        const post = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.95, 0.11), postMat);
        post.position.set(side, baseY + 0.45, pz);
        post.castShadow = true;
        bridge.add(post);
      }
      const rail = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.08, 5.2), woodMat);
      rail.position.set(side, 1.2, 0);
      rail.castShadow = true;
      bridge.add(rail);
    }

    // Warm little bridge lantern on the north post
    const lanternMat = new THREE.MeshStandardMaterial({
      color: 0xffe7b3,
      emissive: 0xffb347,
      emissiveIntensity: 1.5,
      roughness: 0.3,
    });
    const lantern = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.24, 0.18), lanternMat);
    lantern.position.set(1.08, 1.48, -2.5);
    bridge.add(lantern);

    this.group.add(bridge);
  }

  /** Scenic distant snow-capped / autumn mountain peaks framing the valley */
  private buildMountainRing(): void {
    const isSnow = this.biome.id === 'snowy_mountain';
    const rockMat = new THREE.MeshStandardMaterial({
      color: isSnow ? 0x7c8ea3 : 0x7d7a72,
      roughness: 0.94,
      flatShading: true,
    });
    const capMat = new THREE.MeshStandardMaterial({
      color: isSnow ? 0xf2f7fc : 0xc99c63,
      roughness: 0.85,
      flatShading: true,
    });

    const peakCount = 18;
    for (let i = 0; i < peakCount; i++) {
      const a = (i / peakCount) * Math.PI * 2;
      const dist = 74 + (i % 3) * 14;
      const px = Math.cos(a) * dist;
      const pz = Math.sin(a) * dist;
      const height = 24 + ((i * 7) % 16);
      const radius = 18 + ((i * 5) % 10);

      const peak = new THREE.Group();
      peak.position.set(px, -1, pz);

      const base = new THREE.Mesh(new THREE.ConeGeometry(radius, height, 6), rockMat);
      base.position.y = height * 0.5;
      base.rotation.y = i * 0.9;
      peak.add(base);

      const capH = height * 0.44;
      const cap = new THREE.Mesh(new THREE.ConeGeometry(radius * 0.46, capH, 6), capMat);
      cap.position.y = height - capH * 0.48;
      cap.rotation.y = i * 0.9;
      peak.add(cap);

      this.group.add(peak);
    }
  }

  private buildVegetation(): void {
    let seed = this.biome.id === 'snowy_mountain' ? 7331 : this.biome.id === 'autumn_valley' ? 5119 : 4219;
    const rand = (): number => {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    };

    const textures = getProceduralTextures();
    const trunkMat = new THREE.MeshStandardMaterial({
      map: textures.bark,
      color: this.biome.palette.trunkColor,
      roughness: 0.92,
    });
    const foliageMats = this.biome.palette.foliageColors.map(
      (hex) =>
        new THREE.MeshStandardMaterial({
          color: hex,
          roughness: 0.88,
          flatShading: true,
        })
    );
    const snowCapMat = new THREE.MeshStandardMaterial({
      color: 0xf4f8fc,
      roughness: 0.82,
      flatShading: true,
    });

    const clearZones: Array<{ x: number; z: number; r: number }> = [
      { x: 0, z: 0, r: 8.8 },
      { x: 0, z: -6, r: 6.8 },
      ...Object.values(this.biome.scavengeCoords).map(([sx, sz]) => ({
        x: sx,
        z: sz,
        r: 4.5,
      })),
    ];

    const isAutumn = this.biome.id === 'autumn_valley';
    const isSnow = this.biome.id === 'snowy_mountain';
    const treeAttempts = 105;

    for (let i = 0; i < treeAttempts; i++) {
      const x = (rand() - 0.5) * 96;
      const z =
        this.biome.waterMode === 'stream'
          ? (rand() - 0.5) * 86
          : -5 + rand() * 54;

      if (this.biome.waterMode === 'stream') {
        if (Math.abs(z - this.getStreamCenterZ(x)) < 4.3) continue;
      }

      const y = this.getHeightAt(x, z);
      if (y < this.waterLevel + 0.55) continue;

      let blocked = false;
      for (const zone of clearZones) {
        if (Math.hypot(x - zone.x, z - zone.z) < zone.r) {
          blocked = true;
          break;
        }
      }
      if (blocked) continue;

      const scale = 0.82 + rand() * 0.72;
      const tree = new THREE.Group();
      tree.position.set(x, y - 0.06, z);

      const trunk = new THREE.Mesh(
        new THREE.CylinderGeometry(0.14 * scale, 0.24 * scale, 1.85 * scale, 7),
        trunkMat
      );
      trunk.position.y = 0.92 * scale;
      trunk.castShadow = true;
      trunk.receiveShadow = true;
      tree.add(trunk);

      const fMat = foliageMats[i % foliageMats.length];

      if (isAutumn && i % 3 !== 0) {
        // Fluffy rounded golden/crimson maple canopy
        const clusters: Array<[number, number, number, number]> = [
          [0, 2.55, 0, 1.35],
          [-0.65, 2.15, 0.45, 0.95],
          [0.68, 2.2, -0.35, 1.0],
          [0.15, 3.3, -0.15, 0.9],
        ];
        for (const [cx, cy, cz, cr] of clusters) {
          const puff = new THREE.Mesh(
            new THREE.DodecahedronGeometry(cr * scale, 1),
            fMat
          );
          puff.position.set(cx * scale, cy * scale, cz * scale);
          puff.castShadow = true;
          puff.receiveShadow = true;
          tree.add(puff);
        }
      } else {
        // Layered alpine pine / snowy fir
        for (let t = 0; t < 3; t++) {
          const radius = (1.58 - t * 0.36) * scale;
          const height = (2.15 - t * 0.28) * scale;
          const cone = new THREE.Mesh(new THREE.ConeGeometry(radius, height, 7), fMat);
          cone.position.y = (2.0 + t * 1.15) * scale;
          cone.rotation.y = rand() * Math.PI;
          cone.castShadow = true;
          cone.receiveShadow = true;
          tree.add(cone);

          // Thick white snow cap on snowy mountain firs
          if (isSnow) {
            const cap = new THREE.Mesh(
              new THREE.ConeGeometry(radius * 0.82, height * 0.46, 7),
              snowCapMat
            );
            cap.position.y = cone.position.y + height * 0.29;
            cap.rotation.y = cone.rotation.y;
            cap.castShadow = true;
            tree.add(cap);
          }
        }
      }

      this.group.add(tree);

      const cr = 0.35 * scale;
      this.colliders.push({
        minX: x - cr,
        maxX: x + cr,
        minZ: z - cr,
        maxZ: z + cr,
      });
    }
  }

  private buildShoreRocks(): void {
    let seed = 9187;
    const rand = (): number => {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    };

    const textures = getProceduralTextures();
    const rockMat = new THREE.MeshStandardMaterial({
      map: textures.stoneWall,
      color: this.biome.palette.rockColor,
      roughness: 0.9,
      metalness: 0.04,
      flatShading: true,
    });

    const isStream = this.biome.waterMode === 'stream';

    for (let i = 0; i < 42; i++) {
      const x = (rand() - 0.5) * 68;
      const z = isStream
        ? this.getStreamCenterZ(x) + (rand() > 0.5 ? 1 : -1) * (1.8 + rand() * 1.9)
        : -9.0 + rand() * 7.5;

      if (Math.hypot(x, z) < 5.5) continue;
      if (isStream && Math.abs(x) < 2.2) continue; // Keep bridge approaches clear

      const y = this.getHeightAt(x, z);
      const sx = 0.42 + rand() * 0.88;
      const sy = 0.28 + rand() * 0.48;
      const sz = 0.42 + rand() * 0.78;

      const rock = new THREE.Mesh(new THREE.DodecahedronGeometry(0.62, 0), rockMat);
      rock.scale.set(sx, sy, sz);
      rock.position.set(x, y + sy * 0.22, z);
      rock.rotation.set(rand() * 2, rand() * 3, rand() * 2);
      rock.castShadow = true;
      rock.receiveShadow = true;
      this.group.add(rock);

      if (sx > 0.82) {
        const cr = sx * 0.42;
        this.colliders.push({
          minX: x - cr,
          maxX: x + cr,
          minZ: z - cr,
          maxZ: z + cr,
        });
      }
    }
  }

  public update(
    elapsedTime: number,
    sunPos: THREE.Vector3,
    skyColor: THREE.Color,
    fogColor: THREE.Color,
    fogDensity: number,
    nightFactor: number
  ): void {
    if (!this.waterMat) return;
    this.waterMat.uniforms.uTime.value = elapsedTime;
    this.waterMat.uniforms.uSunDir.value.copy(sunPos).normalize();
    this.waterMat.uniforms.uSkyColor.value.copy(skyColor);
    this.waterMat.uniforms.uFogColor.value.copy(fogColor);
    this.waterMat.uniforms.uFogDensity.value = fogDensity;
    this.waterMat.uniforms.uNightFactor.value = nightFactor;
    this.waterMat.uniforms.uSpecColor.value.setHex(
      nightFactor > 0.5 ? 0xdbeeff : 0xfff5dc
    );
  }
}
