import * as THREE from 'three';
import {
  BIOMES,
  WEATHER_LABELS,
  WEATHER_ORDER,
  type BiomeDefinition,
  type WeatherType,
} from '../world/BiomeConfig';
import { SceneManager } from './SceneManager';

export interface RoofBounds {
  minX: number;
  maxX: number;
  minZ: number;
  maxZ: number;
  roofY: number;
}

function createSoftCircleTexture(): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = 32;
  canvas.height = 32;
  const ctx = canvas.getContext('2d')!;
  const grad = ctx.createRadialGradient(16, 16, 1, 16, 16, 15);
  grad.addColorStop(0, 'rgba(255, 255, 255, 1)');
  grad.addColorStop(0.5, 'rgba(255, 255, 255, 0.72)');
  grad.addColorStop(1, 'rgba(255, 255, 255, 0)');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 32, 32);
  const tex = new THREE.CanvasTexture(canvas);
  tex.needsUpdate = true;
  return tex;
}

export class TimeWeather {
  /** Normalized time of day in [0, 1): 0.25 = sunrise, 0.5 = noon, 0.75 = sunset, 0.0 = midnight */
  public timeOfDay = 0.42;
  public weather: WeatherType = 'clear';

  private biome: BiomeDefinition = BIOMES.lakeside;
  private readonly sceneManager: SceneManager;

  // Rain streaks
  private readonly rainLines: THREE.LineSegments;
  private readonly rainCount = 2400;
  private readonly rainPositions: Float32Array;
  private readonly rainSpeeds: Float32Array;
  private readonly precipRadius = 26;
  private readonly precipHeight = 20;

  // Gentle falling snow
  private readonly snowPoints: THREE.Points;
  private readonly snowCount = 2200;
  private readonly snowPositions: Float32Array;
  private readonly snowSpeeds: Float32Array;
  private readonly snowPhases: Float32Array;

  // Warm ambient fireflies / sunlight motes for cozy lively atmosphere
  private readonly fireflies: THREE.Points;
  private readonly fireflyCount = 90;
  private readonly fireflyBase: Float32Array;
  private readonly fireflyPos: Float32Array;

  private readonly dayDurationSeconds = 480;

  private readonly daySunColor = new THREE.Color(0xfff4dc);
  private readonly duskSunColor = new THREE.Color(0xffb578);
  private readonly moonColor = new THREE.Color(0xa6c8f5);

  private readonly workingTop = new THREE.Color();
  private readonly workingHorizon = new THREE.Color();
  private readonly workingFog = new THREE.Color();
  private readonly workingSun = new THREE.Color();
  private readonly weatherTint = new THREE.Color();

  private readonly celestialDisc: THREE.Mesh;

  constructor(sceneManager: SceneManager) {
    this.sceneManager = sceneManager;

    // Bright sun / gentle moon disc
    const discGeo = new THREE.SphereGeometry(2.8, 16, 16);
    const discMat = new THREE.MeshBasicMaterial({
      color: 0xfff5d6,
      fog: false,
    });
    this.celestialDisc = new THREE.Mesh(discGeo, discMat);
    this.sceneManager.scene.add(this.celestialDisc);

    // Rain particle system
    this.rainPositions = new Float32Array(this.rainCount * 2 * 3);
    this.rainSpeeds = new Float32Array(this.rainCount);
    for (let i = 0; i < this.rainCount; i++) {
      this.rainSpeeds[i] = 15 + Math.random() * 6;
      this.respawnRain(i, 0, 0, Math.random() * this.precipHeight);
    }
    const rainGeo = new THREE.BufferGeometry();
    rainGeo.setAttribute('position', new THREE.BufferAttribute(this.rainPositions, 3));
    const rainMat = new THREE.LineBasicMaterial({
      color: 0xd4e8f8,
      transparent: true,
      opacity: 0.4,
      depthWrite: false,
    });
    this.rainLines = new THREE.LineSegments(rainGeo, rainMat);
    this.rainLines.frustumCulled = false;
    this.sceneManager.scene.add(this.rainLines);

    // Snowfall particle system
    const circleTex = createSoftCircleTexture();
    this.snowPositions = new Float32Array(this.snowCount * 3);
    this.snowSpeeds = new Float32Array(this.snowCount);
    this.snowPhases = new Float32Array(this.snowCount);
    for (let i = 0; i < this.snowCount; i++) {
      this.snowSpeeds[i] = 1.35 + Math.random() * 1.45;
      this.snowPhases[i] = Math.random() * Math.PI * 2;
      this.respawnSnow(i, 0, 0, Math.random() * this.precipHeight);
    }
    const snowGeo = new THREE.BufferGeometry();
    snowGeo.setAttribute('position', new THREE.BufferAttribute(this.snowPositions, 3));
    const snowMat = new THREE.PointsMaterial({
      color: 0xffffff,
      size: 0.24,
      map: circleTex,
      transparent: true,
      opacity: 0.9,
      depthWrite: false,
    });
    this.snowPoints = new THREE.Points(snowGeo, snowMat);
    this.snowPoints.frustumCulled = false;
    this.sceneManager.scene.add(this.snowPoints);

    // Warm golden motes / fireflies around the yard & water
    this.fireflyBase = new Float32Array(this.fireflyCount * 3);
    this.fireflyPos = new Float32Array(this.fireflyCount * 3);
    for (let i = 0; i < this.fireflyCount; i++) {
      const angle = Math.random() * Math.PI * 2;
      const radius = 5 + Math.random() * 22;
      const fx = Math.cos(angle) * radius;
      const fy = 0.7 + Math.random() * 2.8;
      const fz = Math.sin(angle) * radius;
      this.fireflyBase[i * 3] = fx;
      this.fireflyBase[i * 3 + 1] = fy;
      this.fireflyBase[i * 3 + 2] = fz;
      this.fireflyPos[i * 3] = fx;
      this.fireflyPos[i * 3 + 1] = fy;
      this.fireflyPos[i * 3 + 2] = fz;
    }
    const ffGeo = new THREE.BufferGeometry();
    ffGeo.setAttribute('position', new THREE.BufferAttribute(this.fireflyPos, 3));
    const ffMat = new THREE.PointsMaterial({
      color: 0xffe494,
      size: 0.22,
      map: circleTex,
      transparent: true,
      opacity: 0.65,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
    });
    this.fireflies = new THREE.Points(ffGeo, ffMat);
    this.sceneManager.scene.add(this.fireflies);
  }

  public get isRaining(): boolean {
    return this.weather === 'rain';
  }

  public get isSnowing(): boolean {
    return this.weather === 'snow';
  }

  public setBiome(biome: BiomeDefinition, applyDefaults = false): void {
    this.biome = biome;
    if (applyDefaults) {
      this.weather = biome.defaultWeather;
      this.timeOfDay = biome.defaultTimeOfDay;
    }
  }

  public setWeather(weather: WeatherType): void {
    this.weather = weather;
  }

  public cycleWeather(): WeatherType {
    const idx = WEATHER_ORDER.indexOf(this.weather);
    this.weather = WEATHER_ORDER[(idx + 1) % WEATHER_ORDER.length];
    return this.weather;
  }

  public isNight(): boolean {
    return this.timeOfDay < 0.23 || this.timeOfDay > 0.77;
  }

  /** Returns 0 during full day, 1 during full night */
  public getNightFactor(): number {
    const raw = Math.cos(this.timeOfDay * Math.PI * 2);
    return THREE.MathUtils.clamp((raw + 0.16) / 0.64, 0, 1);
  }

  public toggleDayNight(): boolean {
    if (this.isNight()) {
      this.timeOfDay = 0.42; // Bright cozy late morning
    } else {
      this.timeOfDay = 0.91; // Clear starry lakeside/mountain night
    }
    return this.isNight();
  }

  public getTimeLabel(): string {
    const hours = Math.floor(this.timeOfDay * 24) % 24;
    const mins = Math.floor((this.timeOfDay * 24 - Math.floor(this.timeOfDay * 24)) * 60);
    const hh = String(hours).padStart(2, '0');
    const mm = String(mins).padStart(2, '0');
    const period = this.isNight() ? '星夜' : '晴昼';
    return `${this.biome.name} · ${period} ${hh}:${mm} · ${WEATHER_LABELS[this.weather]}`;
  }

  public update(
    dt: number,
    elapsed: number,
    playerPos: THREE.Vector3,
    hasRoof: boolean,
    roofBounds: RoofBounds
  ): void {
    this.timeOfDay = (this.timeOfDay + dt / this.dayDurationSeconds) % 1;

    const nightFactor = this.getNightFactor();
    const angle = (this.timeOfDay - 0.25) * Math.PI * 2;
    const sunHeight = Math.sin(angle);
    const isNight = nightFactor > 0.55;

    const elev = isNight ? Math.max(0.32, -sunHeight * 0.7 + 0.28) : Math.max(0.24, sunHeight);
    const orbitX = Math.cos(angle) * 44;
    const orbitY = elev * 46;
    const orbitZ = -26;

    this.sceneManager.sunLight.position.set(orbitX, orbitY, orbitZ);
    this.celestialDisc.position.set(orbitX * 2.2, orbitY * 2.2, orbitZ * 2.4);

    const pal = this.biome.palette;
    const twilightFactor = Math.exp(-Math.pow((nightFactor - 0.5) * 4.0, 2));

    // Sky dome gradient colors (bright & cheerful during day, deep clear blue at night)
    this.workingTop
      .setHex(pal.daySkyTop)
      .lerp(new THREE.Color(pal.nightSkyTop), nightFactor);
    this.workingHorizon
      .setHex(pal.daySkyHorizon)
      .lerp(new THREE.Color(pal.nightSkyHorizon), nightFactor);

    if (twilightFactor > 0.05) {
      this.workingHorizon.lerp(new THREE.Color(0xf7b98b), twilightFactor * 0.45);
    }

    // Weather softening (gentle, never gloomy/scary)
    if (this.weather === 'rain') {
      this.weatherTint.setHex(isNight ? 0x2a3b52 : 0x9cb4c7);
      this.workingTop.lerp(this.weatherTint, 0.36);
      this.workingHorizon.lerp(this.weatherTint, 0.28);
    } else if (this.weather === 'snow') {
      this.weatherTint.setHex(isNight ? 0x354d6e : 0xdce9f5);
      this.workingTop.lerp(this.weatherTint, 0.26);
      this.workingHorizon.lerp(this.weatherTint, 0.24);
    } else if (this.weather === 'mist') {
      this.weatherTint.setHex(isNight ? 0x2d4261 : 0xf4eadb);
      this.workingHorizon.lerp(this.weatherTint, 0.35);
    }

    this.sceneManager.skyDomeMat.uniforms.uTopColor.value.copy(this.workingTop);
    this.sceneManager.skyDomeMat.uniforms.uHorizonColor.value.copy(this.workingHorizon);
    this.sceneManager.scene.background = this.workingHorizon;

    // Gentle fog matching horizon
    this.workingFog
      .setHex(pal.fogDay)
      .lerp(new THREE.Color(pal.fogNight), nightFactor);
    this.workingFog.lerp(this.workingHorizon, 0.45);
    this.sceneManager.fog.color.copy(this.workingFog);

    const baseFog =
      this.weather === 'mist'
        ? 0.0145
        : this.weather === 'rain'
          ? 0.0125
          : this.weather === 'snow'
            ? 0.0115
            : 0.0075;
    this.sceneManager.fog.density = baseFog * THREE.MathUtils.lerp(1, 1.18, nightFactor);

    // Clouds & stars visibility
    this.sceneManager.cloudsGroup.rotation.y += dt * 0.006;
    this.sceneManager.cloudsGroup.visible = nightFactor < 0.85;
    const starMat = this.sceneManager.starsPoints.material as THREE.PointsMaterial;
    starMat.opacity = THREE.MathUtils.clamp((nightFactor - 0.35) * 1.4, 0, 0.85);

    // Bright, warm, welcoming lighting rig
    this.workingSun.copy(this.daySunColor).lerp(this.moonColor, nightFactor);
    this.workingSun.lerp(this.duskSunColor, twilightFactor * 0.55);
    this.sceneManager.sunLight.color.copy(this.workingSun);

    const weatherSunScale =
      this.weather === 'rain' ? 0.78 : this.weather === 'snow' ? 0.88 : 1.0;
    this.sceneManager.sunLight.intensity =
      THREE.MathUtils.lerp(2.25, 0.72, nightFactor) * weatherSunScale;

    this.sceneManager.hemiLight.intensity = THREE.MathUtils.lerp(1.02, 0.46, nightFactor);
    this.sceneManager.hemiLight.color.setHex(isNight ? 0x5c7ea8 : 0xe3f2ff);
    this.sceneManager.hemiLight.groundColor.setHex(
      isNight ? 0x2b3642 : this.biome.id === 'snowy_mountain' ? 0xb5c4d1 : 0x7a8568
    );
    this.sceneManager.ambientLight.intensity = THREE.MathUtils.lerp(0.46, 0.28, nightFactor);

    const discMat = this.celestialDisc.material as THREE.MeshBasicMaterial;
    discMat.color.setHex(isNight ? 0xe6f0ff : 0xfff5d4);

    // Precipitation updates
    this.rainLines.visible = this.weather === 'rain';
    if (this.rainLines.visible) {
      this.updateRain(dt, playerPos, hasRoof, roofBounds, nightFactor);
    }

    this.snowPoints.visible = this.weather === 'snow';
    if (this.snowPoints.visible) {
      this.updateSnow(dt, elapsed, playerPos, hasRoof, roofBounds);
    }

    // Gentle fireflies / sun motes
    this.updateFireflies(elapsed, nightFactor);
  }

  private respawnRain(
    index: number,
    centerX: number,
    centerZ: number,
    startY?: number
  ): void {
    const x = centerX + (Math.random() - 0.5) * this.precipRadius * 2;
    const z = centerZ + (Math.random() - 0.5) * this.precipRadius * 2;
    const y = startY !== undefined ? startY : this.precipHeight + Math.random() * 4;
    this.writeRain(index, x, y, z);
  }

  private writeRain(index: number, x: number, y: number, z: number): void {
    const i6 = index * 6;
    this.rainPositions[i6] = x;
    this.rainPositions[i6 + 1] = y;
    this.rainPositions[i6 + 2] = z;
    this.rainPositions[i6 + 3] = x + 0.16;
    this.rainPositions[i6 + 4] = y - 0.78;
    this.rainPositions[i6 + 5] = z + 0.11;
  }

  private updateRain(
    dt: number,
    playerPos: THREE.Vector3,
    hasRoof: boolean,
    roof: RoofBounds,
    nightFactor: number
  ): void {
    const mat = this.rainLines.material as THREE.LineBasicMaterial;
    mat.opacity = THREE.MathUtils.lerp(0.42, 0.32, nightFactor);

    for (let i = 0; i < this.rainCount; i++) {
      const i6 = i * 6;
      let x = this.rainPositions[i6] + 2.8 * dt;
      let y = this.rainPositions[i6 + 1] - this.rainSpeeds[i] * dt;
      let z = this.rainPositions[i6 + 2] + 1.8 * dt;

      const dx = x - playerPos.x;
      const dz = z - playerPos.z;
      if (dx > this.precipRadius) x -= this.precipRadius * 2;
      if (dx < -this.precipRadius) x += this.precipRadius * 2;
      if (dz > this.precipRadius) z -= this.precipRadius * 2;
      if (dz < -this.precipRadius) z += this.precipRadius * 2;

      const insideFootprint =
        hasRoof &&
        x >= roof.minX &&
        x <= roof.maxX &&
        z >= roof.minZ &&
        z <= roof.maxZ;

      if ((insideFootprint && y <= roof.roofY) || y < -0.6) {
        this.respawnRain(i, playerPos.x, playerPos.z);
        continue;
      }

      this.writeRain(i, x, y, z);
    }

    (this.rainLines.geometry.attributes.position as THREE.BufferAttribute).needsUpdate =
      true;
  }

  private respawnSnow(
    index: number,
    centerX: number,
    centerZ: number,
    startY?: number
  ): void {
    const i3 = index * 3;
    this.snowPositions[i3] = centerX + (Math.random() - 0.5) * this.precipRadius * 2;
    this.snowPositions[i3 + 1] =
      startY !== undefined ? startY : this.precipHeight + Math.random() * 3;
    this.snowPositions[i3 + 2] = centerZ + (Math.random() - 0.5) * this.precipRadius * 2;
  }

  private updateSnow(
    dt: number,
    elapsed: number,
    playerPos: THREE.Vector3,
    hasRoof: boolean,
    roof: RoofBounds
  ): void {
    for (let i = 0; i < this.snowCount; i++) {
      const i3 = i * 3;
      const phase = this.snowPhases[i];
      let x = this.snowPositions[i3] + (Math.sin(elapsed * 0.9 + phase) * 0.55 + 0.35) * dt;
      let y = this.snowPositions[i3 + 1] - this.snowSpeeds[i] * dt;
      let z = this.snowPositions[i3 + 2] + Math.cos(elapsed * 0.75 + phase) * 0.45 * dt;

      const dx = x - playerPos.x;
      const dz = z - playerPos.z;
      if (dx > this.precipRadius) x -= this.precipRadius * 2;
      if (dx < -this.precipRadius) x += this.precipRadius * 2;
      if (dz > this.precipRadius) z -= this.precipRadius * 2;
      if (dz < -this.precipRadius) z += this.precipRadius * 2;

      const insideFootprint =
        hasRoof &&
        x >= roof.minX &&
        x <= roof.maxX &&
        z >= roof.minZ &&
        z <= roof.maxZ;

      if ((insideFootprint && y <= roof.roofY) || y < -0.4) {
        this.respawnSnow(i, playerPos.x, playerPos.z);
        continue;
      }

      this.snowPositions[i3] = x;
      this.snowPositions[i3 + 1] = y;
      this.snowPositions[i3 + 2] = z;
    }

    (this.snowPoints.geometry.attributes.position as THREE.BufferAttribute).needsUpdate =
      true;
  }

  private updateFireflies(elapsed: number, nightFactor: number): void {
    const mat = this.fireflies.material as THREE.PointsMaterial;
    mat.opacity = THREE.MathUtils.lerp(0.28, 0.85, nightFactor);
    mat.size = THREE.MathUtils.lerp(0.16, 0.28, nightFactor);

    for (let i = 0; i < this.fireflyCount; i++) {
      const i3 = i * 3;
      this.fireflyPos[i3] = this.fireflyBase[i3] + Math.sin(elapsed * 0.65 + i) * 0.85;
      this.fireflyPos[i3 + 1] =
        this.fireflyBase[i3 + 1] + Math.sin(elapsed * 1.1 + i * 1.7) * 0.38;
      this.fireflyPos[i3 + 2] =
        this.fireflyBase[i3 + 2] + Math.cos(elapsed * 0.58 + i * 0.9) * 0.85;
    }
    (this.fireflies.geometry.attributes.position as THREE.BufferAttribute).needsUpdate =
      true;
  }
}
