import * as THREE from 'three';

export class SceneManager {
  public readonly scene: THREE.Scene;
  public readonly camera: THREE.PerspectiveCamera;
  public readonly renderer: THREE.WebGLRenderer;
  public readonly fog: THREE.FogExp2;

  public readonly sunLight: THREE.DirectionalLight;
  public readonly hemiLight: THREE.HemisphereLight;
  public readonly ambientLight: THREE.AmbientLight;

  public readonly skyDomeMat: THREE.ShaderMaterial;
  public readonly cloudsGroup = new THREE.Group();
  public readonly starsPoints: THREE.Points;

  constructor(container: HTMLElement) {
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0xc8e3f2);

    // Lighter, clearer atmospheric fog so the world feels airy & inviting
    this.fog = new THREE.FogExp2(0xc8e3f2, 0.0085);
    this.scene.fog = this.fog;

    this.camera = new THREE.PerspectiveCamera(
      70,
      window.innerWidth / window.innerHeight,
      0.08,
      260
    );
    this.camera.rotation.order = 'YXZ';

    this.renderer = new THREE.WebGLRenderer({
      antialias: true,
      powerPreference: 'high-performance',
    });
    this.renderer.setSize(window.innerWidth, window.innerHeight);
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.18;

    container.appendChild(this.renderer.domElement);

    // Gradient sky dome for bright daytime blue skies & serene starry nights
    this.skyDomeMat = new THREE.ShaderMaterial({
      side: THREE.BackSide,
      depthWrite: false,
      fog: false,
      uniforms: {
        uTopColor: { value: new THREE.Color(0x5da4e8) },
        uHorizonColor: { value: new THREE.Color(0xd5ecfa) },
      },
      vertexShader: /* glsl */ `
        varying vec3 vWorldPosition;
        void main() {
          vec4 worldPosition = modelMatrix * vec4(position, 1.0);
          vWorldPosition = worldPosition.xyz;
          gl_Position = projectionMatrix * viewMatrix * worldPosition;
        }
      `,
      fragmentShader: /* glsl */ `
        uniform vec3 uTopColor;
        uniform vec3 uHorizonColor;
        varying vec3 vWorldPosition;
        void main() {
          float h = normalize(vWorldPosition).y;
          float t = pow(clamp(h, 0.0, 1.0), 0.58);
          vec3 col = mix(uHorizonColor, uTopColor, t);
          gl_FragColor = vec4(col, 1.0);
        }
      `,
    });
    const skyDome = new THREE.Mesh(new THREE.SphereGeometry(180, 24, 16), this.skyDomeMat);
    this.scene.add(skyDome);

    // Soft fluffy drifting clouds
    this.buildClouds();
    this.scene.add(this.cloudsGroup);

    // Gentle starry night sky
    this.starsPoints = this.buildStars();
    this.scene.add(this.starsPoints);

    // Warm directional sun / moon light with soft shadows
    this.sunLight = new THREE.DirectionalLight(0xfff5e0, 2.15);
    this.sunLight.position.set(24, 34, 18);
    this.sunLight.castShadow = true;
    this.sunLight.shadow.mapSize.width = 2048;
    this.sunLight.shadow.mapSize.height = 2048;
    this.sunLight.shadow.camera.near = 2;
    this.sunLight.shadow.camera.far = 115;
    const d = 34;
    this.sunLight.shadow.camera.left = -d;
    this.sunLight.shadow.camera.right = d;
    this.sunLight.shadow.camera.top = d;
    this.sunLight.shadow.camera.bottom = -d;
    this.sunLight.shadow.bias = -0.0005;
    this.sunLight.shadow.normalBias = 0.025;
    this.scene.add(this.sunLight);
    this.scene.add(this.sunLight.target);

    // Bright cheerful hemisphere fill
    this.hemiLight = new THREE.HemisphereLight(0xd9efff, 0x6b7a62, 0.96);
    this.scene.add(this.hemiLight);

    // Warm ambient fill to keep shadows gentle and inviting
    this.ambientLight = new THREE.AmbientLight(0xb8c8d8, 0.42);
    this.scene.add(this.ambientLight);

    window.addEventListener('resize', this.handleResize);
  }

  private buildClouds(): void {
    const cloudMat = new THREE.MeshStandardMaterial({
      color: 0xffffff,
      roughness: 1,
      metalness: 0,
      transparent: true,
      opacity: 0.88,
      fog: false,
    });

    const positions: Array<[number, number, number, number]> = [
      [-45, 36, -55, 1.3],
      [18, 40, -68, 1.6],
      [62, 34, -35, 1.15],
      [-68, 38, 10, 1.25],
      [35, 42, 40, 1.4],
      [-20, 39, 55, 1.1],
      [0, 44, -90, 1.8],
    ];

    for (const [cx, cy, cz, s] of positions) {
      const cluster = new THREE.Group();
      cluster.position.set(cx, cy, cz);

      const puffs: Array<[number, number, number, number]> = [
        [0, 0, 0, 5.2],
        [-4.2, -0.6, 0.8, 3.8],
        [4.5, -0.5, -0.5, 4.1],
        [1.4, 1.5, -0.9, 3.4],
      ];
      for (const [px, py, pz, r] of puffs) {
        const puff = new THREE.Mesh(new THREE.DodecahedronGeometry(r * s, 1), cloudMat);
        puff.scale.set(1.25, 0.58, 0.9);
        puff.position.set(px * s, py * s, pz * s);
        cluster.add(puff);
      }
      this.cloudsGroup.add(cluster);
    }
  }

  private buildStars(): THREE.Points {
    const count = 420;
    const pos = new Float32Array(count * 3);
    for (let i = 0; i < count; i++) {
      const theta = Math.random() * Math.PI * 2;
      const phi = Math.acos(0.15 + Math.random() * 0.85);
      const r = 155;
      pos[i * 3] = r * Math.sin(phi) * Math.cos(theta);
      pos[i * 3 + 1] = r * Math.cos(phi);
      pos[i * 3 + 2] = r * Math.sin(phi) * Math.sin(theta);
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    const mat = new THREE.PointsMaterial({
      color: 0xfff6dc,
      size: 1.4,
      transparent: true,
      opacity: 0,
      fog: false,
      depthWrite: false,
    });
    return new THREE.Points(geo, mat);
  }

  private readonly handleResize = (): void => {
    this.camera.aspect = window.innerWidth / window.innerHeight;
    this.camera.updateProjectionMatrix();
    this.renderer.setSize(window.innerWidth, window.innerHeight);
  };

  public render(): void {
    this.renderer.render(this.scene, this.camera);
  }

  public dispose(): void {
    window.removeEventListener('resize', this.handleResize);
    this.renderer.dispose();
  }
}
