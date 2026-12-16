import * as THREE from 'three';
import type { AABB } from '../core/InputCollision';

export class TerrainLake {
  public readonly group = new THREE.Group();
  public readonly waterLevel = -0.55;
  public readonly colliders: AABB[] = [];

  private readonly waterMesh: THREE.Mesh;
  private readonly waterMat: THREE.ShaderMaterial;

  constructor(scene: THREE.Scene) {
    this.buildTerrain();
    const { mesh, material } = this.buildLake();
    this.waterMesh = mesh;
    this.waterMat = material;
    this.group.add(this.waterMesh);

    this.buildPineForest();
    this.buildShoreRocks();

    scene.add(this.group);
  }

  /** Shoreline Z boundary as a function of X */
  public getLakeEdgeZ(x: number): number {
    const shorelineCurve = Math.sin(x * 0.09) * 1.1 + Math.cos(x * 0.045) * 0.7;
    return -6.5 + shorelineCurve;
  }

  /** Deterministic height function for lakeside terrain */
  public getHeightAt(x: number, z: number): number {
    // Keep cabin yard & door approach flat around y = 0
    const cabinDist = Math.hypot(x * 0.85, (z - 0.5) * 0.95);
    const cabinFlat = THREE.MathUtils.smoothstep(cabinDist, 4.8, 10.5);

    // Gentle rolling hills (strictly non-negative on land so inland never dips below lake water)
    const rawHill =
      (Math.sin(x * 0.085) * Math.cos(z * 0.08) + 1) * 0.65 +
      (Math.sin(x * 0.19 + 1.2) * Math.sin(z * 0.16) + 1) * 0.24;

    // Slope upward toward the back forest (+Z)
    const backSlope = Math.max(0, (z - 8) * 0.08);

    // Flatten slightly around the 4 scavenge landmarks so glow rings sit cleanly on ground
    const scavengeSpots: Array<[number, number]> = [
      [-13, 9],
      [14, -4.4],
      [-12.5, -3.4],
      [15, 11.5],
    ];
    let landmarkFlat = 1;
    for (const [sx, sz] of scavengeSpots) {
      const d = Math.hypot(x - sx, z - sz);
      landmarkFlat = Math.min(landmarkFlat, THREE.MathUtils.smoothstep(d, 2.2, 5.2));
    }

    // Lake basin slopes smoothly down for z < lakeEdgeZ
    const lakeEdgeZ = this.getLakeEdgeZ(x);
    let lakeDrop = 0;
    if (z < lakeEdgeZ) {
      const d = lakeEdgeZ - z;
      lakeDrop = -Math.min(3.2, d * 0.3 + d * d * 0.012);
    }

    const landElevation = (rawHill + backSlope) * cabinFlat * landmarkFlat;
    // Smoothly taper land elevation to 0 as it reaches the shoreline
    const shoreFade = THREE.MathUtils.smoothstep(z, lakeEdgeZ - 1.0, lakeEdgeZ + 2.5);
    return landElevation * shoreFade + lakeDrop;
  }

  public isWaterBlocked(x: number, z: number): boolean {
    // Only block walking into deep water beyond the shoreline
    return z < this.getLakeEdgeZ(x) - 0.8 && this.getHeightAt(x, z) < this.waterLevel + 0.08;
  }

  private buildTerrain(): void {
    const size = 140;
    const segments = 110;
    const geo = new THREE.PlaneGeometry(size, size, segments, segments);
    geo.rotateX(-Math.PI / 2);

    const pos = geo.attributes.position as THREE.BufferAttribute;
    const colors = new Float32Array(pos.count * 3);

    const grassColor = new THREE.Color(0x465b3f);
    const mossColor = new THREE.Color(0x3a4d36);
    const shoreColor = new THREE.Color(0x7c7462);
    const lakebedColor = new THREE.Color(0x2c383a);
    const tmp = new THREE.Color();

    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i);
      const z = pos.getZ(i);
      const y = this.getHeightAt(x, z);
      pos.setY(i, y);

      if (y < this.waterLevel - 0.15) {
        tmp.copy(lakebedColor);
      } else if (y < this.waterLevel + 0.35) {
        const t = THREE.MathUtils.clamp((y - (this.waterLevel - 0.15)) / 0.5, 0, 1);
        tmp.copy(lakebedColor).lerp(shoreColor, t);
      } else if (y < 0.25) {
        const t = THREE.MathUtils.clamp((y - (this.waterLevel + 0.35)) / 0.45, 0, 1);
        tmp.copy(shoreColor).lerp(grassColor, t);
      } else {
        const n = 0.5 + 0.5 * Math.sin(x * 0.25 + z * 0.21);
        tmp.copy(grassColor).lerp(mossColor, n * 0.65);
      }

      colors[i * 3] = tmp.r;
      colors[i * 3 + 1] = tmp.g;
      colors[i * 3 + 2] = tmp.b;
    }

    geo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    geo.computeVertexNormals();

    const mat = new THREE.MeshStandardMaterial({
      vertexColors: true,
      roughness: 0.94,
      metalness: 0.02,
      flatShading: true,
    });

    const terrain = new THREE.Mesh(geo, mat);
    terrain.receiveShadow = true;
    this.group.add(terrain);
  }

  private buildLake(): { mesh: THREE.Mesh; material: THREE.ShaderMaterial } {
    const geo = new THREE.PlaneGeometry(150, 96, 80, 60);
    geo.rotateX(-Math.PI / 2);

    const material = new THREE.ShaderMaterial({
      transparent: true,
      uniforms: {
        uTime: { value: 0 },
        uSunDir: { value: new THREE.Vector3(0.2, 0.5, -0.8).normalize() },
        uSkyColor: { value: new THREE.Color(0x7ca2ba) },
        uDeepColor: { value: new THREE.Color(0x142836) },
        uSpecColor: { value: new THREE.Color(0xfff0d4) },
        uNightFactor: { value: 0 },
        uFogColor: { value: new THREE.Color(0x90b4c8) },
        uFogDensity: { value: 0.015 },
      },
      vertexShader: /* glsl */ `
        uniform float uTime;
        varying vec3 vWorldPos;
        varying float vWave;

        void main() {
          vec3 pos = position;
          float w1 = sin(pos.x * 0.45 + uTime * 1.15) * 0.045;
          float w2 = cos(pos.z * 0.55 - uTime * 0.95) * 0.04;
          float w3 = sin((pos.x + pos.z) * 0.28 + uTime * 1.55) * 0.03;
          pos.y += w1 + w2 + w3;
          vWave = w1 + w2 + w3;

          vec4 worldPosition = modelMatrix * vec4(pos, 1.0);
          vWorldPos = worldPosition.xyz;
          gl_Position = projectionMatrix * viewMatrix * worldPosition;
        }
      `,
      fragmentShader: /* glsl */ `
        uniform float uTime;
        uniform vec3 uSunDir;
        uniform vec3 uSkyColor;
        uniform vec3 uDeepColor;
        uniform vec3 uSpecColor;
        uniform float uNightFactor;
        uniform vec3 uFogColor;
        uniform float uFogDensity;

        varying vec3 vWorldPos;
        varying float vWave;

        void main() {
          // Procedural animated normal perturbation for shimmering ripples
          float nx = cos(vWorldPos.x * 1.3 + uTime * 1.6) * 0.06
                   + sin(vWorldPos.z * 2.1 - uTime * 2.2) * 0.04;
          float nz = sin(vWorldPos.z * 1.5 + uTime * 1.3) * 0.06
                   + cos(vWorldPos.x * 1.9 + uTime * 2.0) * 0.04;
          vec3 normal = normalize(vec3(nx, 1.0, nz));

          vec3 viewDir = normalize(cameraPosition - vWorldPos);
          float fresnel = pow(1.0 - max(dot(viewDir, normal), 0.0), 3.0);

          vec3 waterCol = mix(uDeepColor, uSkyColor, clamp(fresnel * 0.78 + 0.14, 0.0, 0.92));

          // Sun / Moon glitter path reflection across the lake
          vec3 halfVec = normalize(uSunDir + viewDir);
          float specPower = mix(90.0, 140.0, uNightFactor);
          float spec = pow(max(dot(normal, halfVec), 0.0), specPower);
          float broadSpec = pow(max(dot(normal, halfVec), 0.0), 18.0) * 0.16;
          waterCol += uSpecColor * (spec * 1.35 + broadSpec);

          // Subtle foam highlight on crests
          waterCol += vec3(0.05, 0.07, 0.08) * smoothstep(0.04, 0.11, vWave);

          // Exponential squared fog matching SceneManager FogExp2
          float dist = length(cameraPosition - vWorldPos);
          float fogFactor = 1.0 - exp(-pow(dist * uFogDensity, 2.0));
          waterCol = mix(waterCol, uFogColor, clamp(fogFactor, 0.0, 1.0));

          gl_FragColor = vec4(waterCol, 0.91);
        }
      `,
    });

    const mesh = new THREE.Mesh(geo, material);
    mesh.position.set(0, this.waterLevel, -50);
    return { mesh, material };
  }

  private buildPineForest(): void {
    // Seeded pseudo-random for deterministic layout
    let seed = 4219;
    const rand = (): number => {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    };

    const trunkMat = new THREE.MeshStandardMaterial({
      color: 0x4b3828,
      roughness: 0.95,
      flatShading: true,
    });
    const foliageMats = [
      new THREE.MeshStandardMaterial({
        color: 0x263f2e,
        roughness: 0.9,
        flatShading: true,
      }),
      new THREE.MeshStandardMaterial({
        color: 0x2f4b34,
        roughness: 0.9,
        flatShading: true,
      }),
      new THREE.MeshStandardMaterial({
        color: 0x1e3528,
        roughness: 0.92,
        flatShading: true,
      }),
    ];

    // Keep clear zones around cabin, lakefront view, and 4 scavenge points
    const clearZones: Array<{ x: number; z: number; r: number }> = [
      { x: 0, z: 0, r: 9.2 }, // Cabin & yard
      { x: 0, z: -6, r: 7.5 }, // Lake view corridor
      { x: -13, z: 9, r: 4.5 }, // Pine logs scavenge
      { x: 14, z: -4.4, r: 5.0 }, // Boathouse scavenge
      { x: -12.5, z: -3.4, r: 4.5 }, // Old tent scavenge
      { x: 15, z: 11.5, r: 4.8 }, // Generator shed scavenge
    ];

    for (let i = 0; i < 88; i++) {
      const x = (rand() - 0.5) * 96;
      const z = -6 + rand() * 54;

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

      const scale = 0.8 + rand() * 0.75;
      const tree = new THREE.Group();
      tree.position.set(x, y - 0.08, z);

      const trunk = new THREE.Mesh(
        new THREE.CylinderGeometry(0.14 * scale, 0.24 * scale, 1.8 * scale, 6),
        trunkMat
      );
      trunk.position.y = 0.9 * scale;
      trunk.castShadow = true;
      trunk.receiveShadow = true;
      tree.add(trunk);

      const foliageMat = foliageMats[i % foliageMats.length];
      const tiers = 3;
      for (let t = 0; t < tiers; t++) {
        const radius = (1.55 - t * 0.36) * scale;
        const height = (2.1 - t * 0.28) * scale;
        const cone = new THREE.Mesh(
          new THREE.ConeGeometry(radius, height, 7),
          foliageMat
        );
        cone.position.y = (2.0 + t * 1.15) * scale;
        cone.rotation.y = rand() * Math.PI;
        cone.castShadow = true;
        cone.receiveShadow = true;
        tree.add(cone);
      }

      this.group.add(tree);

      // Trunk collider
      const r = 0.35 * scale;
      this.colliders.push({
        minX: x - r,
        maxX: x + r,
        minZ: z - r,
        maxZ: z + r,
      });
    }
  }

  private buildShoreRocks(): void {
    let seed = 9187;
    const rand = (): number => {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    };

    const rockMat = new THREE.MeshStandardMaterial({
      color: 0x6b6d6b,
      roughness: 0.92,
      metalness: 0.04,
      flatShading: true,
    });

    for (let i = 0; i < 36; i++) {
      const x = (rand() - 0.5) * 68;
      const z = -9.5 + rand() * 8.5;
      if (Math.hypot(x, z) < 5.5) continue;

      const y = this.getHeightAt(x, z);
      if (y < this.waterLevel - 0.5 || y > 0.7) continue;

      const sx = 0.45 + rand() * 0.95;
      const sy = 0.3 + rand() * 0.55;
      const sz = 0.45 + rand() * 0.85;

      const rock = new THREE.Mesh(new THREE.DodecahedronGeometry(0.65, 0), rockMat);
      rock.scale.set(sx, sy, sz);
      rock.position.set(x, y + sy * 0.25, z);
      rock.rotation.set(rand() * 2, rand() * 3, rand() * 2);
      rock.castShadow = true;
      rock.receiveShadow = true;
      this.group.add(rock);

      if (sx > 0.8) {
        const cr = sx * 0.45;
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
    this.waterMat.uniforms.uTime.value = elapsedTime;
    this.waterMat.uniforms.uSunDir.value.copy(sunPos).normalize();
    this.waterMat.uniforms.uSkyColor.value.copy(skyColor);
    this.waterMat.uniforms.uFogColor.value.copy(fogColor);
    this.waterMat.uniforms.uFogDensity.value = fogDensity;
    this.waterMat.uniforms.uNightFactor.value = nightFactor;
    this.waterMat.uniforms.uSpecColor.value.setHex(
      nightFactor > 0.5 ? 0xdbe9ff : 0xfff0d4
    );
  }
}
