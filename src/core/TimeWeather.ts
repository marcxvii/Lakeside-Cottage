import * as THREE from 'three';
import { SceneManager } from './SceneManager';

export interface RoofBounds {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
  roofY: number;
}

export class TimeWeather {
  /** Normalized time of day in [0, 1): 0.25 = sunrise, 0.5 = noon, 0.75 = sunset, 0.0 = midnight */
  public timeOfDay = 0.36;
  public isRaining = true;

  private readonly sceneManager: SceneManager;
  private readonly rainLines: THREE.LineSegments;
  private readonly rainCount = 2600;
  private readonly rainPositions: Float32Array;
  private readonly rainSpeeds: Float32Array;
  private readonly rainRadius = 26;
  private readonly rainHeight = 20;

  // Cycle duration in seconds for a full 24h day (slow, relaxing)
  private readonly dayDurationSeconds = 420;

  private readonly daySky = new THREE.Color(0x90b4c8);
  private readonly duskSky = new THREE.Color(0x4c4d66);
  private readonly nightSky = new THREE.Color(0x0c1522);
  private readonly rainTint = new THREE.Color(0x4a5968);

  private readonly daySunColor = new THREE.Color(0xfff0d4);
  private readonly duskSunColor = new THREE.Color(0xf09d62);
  private readonly moonColor = new THREE.Color(0x88a8d8);

  private readonly workingSky = new THREE.Color();
  private readonly workingSun = new THREE.Color();

  // Moon / Sun visual disc in the sky over the lake
  private readonly celestialDisc: THREE.Mesh;

  constructor(sceneManager: SceneManager) {
    this.sceneManager = sceneManager;

    // Celestial disc
    const discGeo = new THREE.SphereGeometry(2.6, 16, 16);
    const discMat = new THREE.MeshBasicMaterial({
      color: 0xfff3d8,
      fog: false,
    });
    this.celestialDisc = new THREE.Mesh(discGeo, discMat);
    this.sceneManager.scene.add(this.celestialDisc);

    // Slanted rain streaks
    this.rainPositions = new Float32Array(this.rainCount * 2 * 3);
    this.rainSpeeds = new Float32Array(this.rainCount);

    for (let i = 0; i < this.rainCount; i++) {
      this.rainSpeeds[i] = 15 + Math.random() * 7;
      this.respawnDrop(i, 0, 0, Math.random() * this.rainHeight);
    }

    const rainGeo = new THREE.BufferGeometry();
    rainGeo.setAttribute(
      'position',
      new THREE.BufferAttribute(this.rainPositions, 3)
    );
    const rainMat = new THREE.LineBasicMaterial({
      color: 0xc8dced,
      transparent: true,
      opacity: 0.42,
      depthWrite: false,
    });

    this.rainLines = new THREE.LineSegments(rainGeo, rainMat);
    this.rainLines.frustumCulled = false;
    this.sceneManager.scene.add(this.rainLines);
  }

  public isNight(): boolean {
    return this.timeOfDay < 0.24 || this.timeOfDay > 0.76;
  }

  /** Returns 0 during full day, 1 during full night */
  public getNightFactor(): number {
    // Cosine wave: noon (0.5) => -1, midnight (0.0/1.0) => +1
    const raw = Math.cos(this.timeOfDay * Math.PI * 2);
    return THREE.MathUtils.clamp((raw + 0.15) / 0.65, 0, 1);
  }

  public toggleDayNight(): boolean {
    if (this.isNight()) {
      this.timeOfDay = 0.38; // Pleasant late morning
    } else {
      this.timeOfDay = 0.92; // Deep cozy lakeside night
    }
    return this.isNight();
  }

  public toggleRain(): boolean {
    this.isRaining = !this.isRaining;
    this.rainLines.visible = this.isRaining;
    return this.isRaining;
  }

  public getTimeLabel(): string {
    const hours = Math.floor(this.timeOfDay * 24) % 24;
    const mins = Math.floor((this.timeOfDay * 24 - Math.floor(this.timeOfDay * 24)) * 60);
    const hh = String(hours).padStart(2, '0');
    const mm = String(mins).padStart(2, '0');
    const period = this.isNight() ? '夜晚' : '白天';
    const weather = this.isRaining ? '细雨' : '晴朗';
    return `${period} ${hh}:${mm} · ${weather}`;
  }

  public update(
    dt: number,
    playerPos: THREE.Vector3,
    hasRoof: boolean,
    roofBounds: RoofBounds
  ): void {
    this.timeOfDay = (this.timeOfDay + dt / this.dayDurationSeconds) % 1;

    const nightFactor = this.getNightFactor();
    const angle = (this.timeOfDay - 0.25) * Math.PI * 2;
    const sunHeight = Math.sin(angle);

    // Position sun during day, moon during night (keep over lake side for reflections)
    const isNight = nightFactor > 0.55;
    const elev = isNight ? Math.max(0.28, -sunHeight * 0.7 + 0.25) : Math.max(0.18, sunHeight);
    const orbitX = Math.cos(angle) * 44;
    const orbitY = elev * 46;
    const orbitZ = -26;

    this.sceneManager.sunLight.position.set(orbitX, orbitY, orbitZ);
    this.celestialDisc.position.set(orbitX * 2.1, orbitY * 2.1, orbitZ * 2.4);

    // Sky & fog colors
    const twilightFactor = Math.exp(-Math.pow((nightFactor - 0.5) * 4.2, 2));
    this.workingSky.copy(this.daySky).lerp(this.nightSky, nightFactor);
    this.workingSky.lerp(this.duskSky, twilightFactor * 0.55);
    if (this.isRaining) {
      this.workingSky.lerp(this.rainTint, isNight ? 0.22 : 0.48);
    }

    this.sceneManager.scene.background = this.workingSky;
    this.sceneManager.fog.color.copy(this.workingSky);
    this.sceneManager.fog.density = this.isRaining
      ? THREE.MathUtils.lerp(0.022, 0.027, nightFactor)
      : THREE.MathUtils.lerp(0.012, 0.017, nightFactor);

    // Light colors & intensities
    this.workingSun.copy(this.daySunColor).lerp(this.moonColor, nightFactor);
    this.workingSun.lerp(this.duskSunColor, twilightFactor * 0.65);
    this.sceneManager.sunLight.color.copy(this.workingSun);

    const rainDim = this.isRaining ? 0.65 : 1.0;
    this.sceneManager.sunLight.intensity =
      THREE.MathUtils.lerp(1.9, 0.42, nightFactor) * rainDim;

    this.sceneManager.hemiLight.intensity =
      THREE.MathUtils.lerp(0.76, 0.26, nightFactor) * (this.isRaining ? 0.85 : 1);
    this.sceneManager.hemiLight.color.setHex(isNight ? 0x2c4464 : 0xb8d4e8);
    this.sceneManager.hemiLight.groundColor.setHex(isNight ? 0x141a20 : 0x3f4c3a);
    this.sceneManager.ambientLight.intensity = THREE.MathUtils.lerp(0.28, 0.14, nightFactor);

    const discMat = this.celestialDisc.material as THREE.MeshBasicMaterial;
    discMat.color.setHex(isNight ? 0xd9e8ff : 0xfff1cc);

    // Update rain particles
    this.rainLines.visible = this.isRaining;
    if (this.isRaining) {
      this.updateRain(dt, playerPos, hasRoof, roofBounds, nightFactor);
    }
  }

  private respawnDrop(
    index: number,
    centerX: number,
    centerZ: number,
    startY?: number
  ): void {
    const x = centerX + (Math.random() - 0.5) * this.rainRadius * 2;
    const z = centerZ + (Math.random() - 0.5) * this.rainRadius * 2;
    const y = startY !== undefined ? startY : this.rainHeight + Math.random() * 4;
    this.writeDrop(index, x, y, z);
  }

  private writeDrop(index: number, x: number, y: number, z: number): void {
    const i6 = index * 6;
    // Slanted streak (wind blowing slightly from -X / -Z toward +X / +Z)
    const slantX = 0.18;
    const slantY = 0.82;
    const slantZ = 0.12;
    this.rainPositions[i6] = x;
    this.rainPositions[i6 + 1] = y;
    this.rainPositions[i6 + 2] = z;
    this.rainPositions[i6 + 3] = x + slantX;
    this.rainPositions[i6 + 4] = y - slantY;
    this.rainPositions[i6 + 5] = z + slantZ;
  }

  private updateRain(
    dt: number,
    playerPos: THREE.Vector3,
    hasRoof: boolean,
    roof: RoofBounds,
    nightFactor: number
  ): void {
    const mat = this.rainLines.material as THREE.LineBasicMaterial;
    mat.opacity = THREE.MathUtils.lerp(0.42, 0.3, nightFactor);

    const windX = 3.2;
    const windZ = 2.0;

    for (let i = 0; i < this.rainCount; i++) {
      const i6 = i * 6;
      let x = this.rainPositions[i6] + windX * dt;
      let y = this.rainPositions[i6 + 1] - this.rainSpeeds[i] * dt;
      let z = this.rainPositions[i6 + 2] + windZ * dt;

      // Wrap around player horizontally
      const dx = x - playerPos.x;
      const dz = z - playerPos.z;
      if (dx > this.rainRadius) x -= this.rainRadius * 2;
      if (dx < -this.rainRadius) x += this.rainRadius * 2;
      if (dz > this.rainRadius) z -= this.rainRadius * 2;
      if (dz < -this.rainRadius) z += this.rainRadius * 2;

      // If cabin roof is built, rain cannot fall inside the cabin footprint
      const insideFootprint =
        hasRoof &&
        x >= roof.minX &&
        x <= roof.maxX &&
        z >= roof.minZ &&
        z <= roof.maxZ;

      if (insideFootprint && y <= roof.roofY) {
        this.respawnDrop(i, playerPos.x, playerPos.z);
        continue;
      }

      if (y < -0.6) {
        this.respawnDrop(i, playerPos.x, playerPos.z);
        continue;
      }

      this.writeDrop(i, x, y, z);
    }

    (this.rainLines.geometry.attributes.position as THREE.BufferAttribute).needsUpdate =
      true;
  }
}
