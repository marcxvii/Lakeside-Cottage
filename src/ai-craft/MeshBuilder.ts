import * as THREE from 'three';
import type { CraftBlueprint, CraftPart } from './types';

function createPartGeometry(part: CraftPart): THREE.BufferGeometry {
  const a = part.args;
  switch (part.shape) {
    case 'box':
      return new THREE.BoxGeometry(a[0] ?? 0.4, a[1] ?? 0.4, a[2] ?? 0.4);
    case 'cylinder':
      return new THREE.CylinderGeometry(
        a[0] ?? 0.15,
        a[1] ?? a[0] ?? 0.15,
        a[2] ?? 0.5,
        a[3] ?? 12
      );
    case 'sphere':
      return new THREE.SphereGeometry(a[0] ?? 0.2, 14, 12);
    case 'cone':
      return new THREE.ConeGeometry(a[0] ?? 0.25, a[1] ?? 0.4, a[2] ?? 12);
    case 'torus':
      return new THREE.TorusGeometry(
        a[0] ?? 0.22,
        a[1] ?? 0.05,
        10,
        a[2] ?? 18
      );
    default:
      return new THREE.BoxGeometry(0.3, 0.3, 0.3);
  }
}

export interface BuildMeshOptions {
  previewMode?: boolean;
}

/**
 * Builds a THREE.Group from a CraftBlueprint.
 * - Enables castShadow & receiveShadow on all parts
 * - Computes bounding box and shifts children so lowest point rests precisely at y = 0
 * - Attaches a real THREE.PointLight when lightSource.enabled is true (outside previewMode)
 */
export function buildBlueprintMesh(
  blueprint: CraftBlueprint,
  options: BuildMeshOptions = {}
): THREE.Group {
  const root = new THREE.Group();
  root.name = `craft_${blueprint.id}`;

  const contentGroup = new THREE.Group();
  root.add(contentGroup);

  for (const part of blueprint.parts) {
    const geometry = createPartGeometry(part);

    const material = options.previewMode
      ? new THREE.MeshStandardMaterial({
          color: 0x5be08c,
          emissive: 0x258a4d,
          emissiveIntensity: 0.45,
          transparent: true,
          opacity: 0.48,
          roughness: 0.5,
          depthWrite: false,
        })
      : new THREE.MeshStandardMaterial({
          color: new THREE.Color(part.color || '#8c6d53'),
          roughness: part.roughness ?? 0.78,
          metalness: part.metalness ?? 0.12,
          transparent: (part.opacity ?? 1) < 0.99,
          opacity: part.opacity ?? 1,
          emissive: part.emissive ? new THREE.Color(part.emissive) : new THREE.Color(0x000000),
          emissiveIntensity: part.emissive ? 1.15 : 0,
        });

    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.set(
      part.position[0] ?? 0,
      part.position[1] ?? 0,
      part.position[2] ?? 0
    );

    if (part.rotation) {
      mesh.rotation.set(
        part.rotation[0] ?? 0,
        part.rotation[1] ?? 0,
        part.rotation[2] ?? 0
      );
    }

    if (!options.previewMode) {
      mesh.castShadow = true;
      mesh.receiveShadow = true;
    }

    contentGroup.add(mesh);
  }

  // Align lowest point to y = 0 (never floating or sunken)
  contentGroup.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(contentGroup);
  let yShift = 0;
  if (isFinite(box.min.y)) {
    yShift = -box.min.y;
    contentGroup.position.y += yShift;
  }

  // Mount real PointLight for lamps, fireplaces, candles, etc.
  if (!options.previewMode && blueprint.lightSource?.enabled) {
    const ls = blueprint.lightSource;
    const light = new THREE.PointLight(
      new THREE.Color(ls.color || '#ffb86b'),
      THREE.MathUtils.clamp(ls.intensity ?? 2.2, 0.3, 6),
      THREE.MathUtils.clamp(ls.distance ?? 7.5, 2, 16),
      1.6
    );
    light.position.set(
      ls.position[0] ?? 0,
      (ls.position[1] ?? 0.8) + yShift,
      ls.position[2] ?? 0
    );
    light.castShadow = false; // Keep framerate smooth when placing multiple lights
    root.add(light);
  }

  return root;
}
