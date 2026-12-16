import * as THREE from 'three';

export interface TextureBundle {
  woodPlanks: THREE.CanvasTexture;
  woodPlanksBump: THREE.CanvasTexture;
  woodFloor: THREE.CanvasTexture;
  roofShingles: THREE.CanvasTexture;
  stoneWall: THREE.CanvasTexture;
  stoneWallBump: THREE.CanvasTexture;
  bark: THREE.CanvasTexture;
  groundDetail: THREE.CanvasTexture;
}

let cachedBundle: TextureBundle | null = null;

function createCanvas(size = 256): {
  canvas: HTMLCanvasElement;
  ctx: CanvasRenderingContext2D;
} {
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d')!;
  return { canvas, ctx };
}

function finalizeTexture(
  canvas: HTMLCanvasElement,
  repeatX: number,
  repeatY: number,
  isColor = true
): THREE.CanvasTexture {
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  if (isColor) {
    tex.colorSpace = THREE.SRGBColorSpace;
  }
  tex.anisotropy = 4;
  tex.needsUpdate = true;
  return tex;
}

/** Deterministic pseudo-random helper */
function makeRand(seedInit: number): () => number {
  let seed = seedInit;
  return () => {
    seed = (seed * 16807) % 2147483647;
    return (seed - 1) / 2147483646;
  };
}

function buildWoodPlanks(
  baseHex: string,
  grainHex: string,
  seamHex: string,
  planksCount: number,
  seed: number
): { color: THREE.CanvasTexture; bump: THREE.CanvasTexture } {
  const size = 256;
  const { canvas, ctx } = createCanvas(size);
  const { canvas: bumpCanvas, ctx: bctx } = createCanvas(size);
  const rand = makeRand(seed);

  ctx.fillStyle = baseHex;
  ctx.fillRect(0, 0, size, size);
  bctx.fillStyle = '#a0a0a0';
  bctx.fillRect(0, 0, size, size);

  const plankH = size / planksCount;

  for (let i = 0; i < planksCount; i++) {
    const y0 = i * plankH;
    // Slight warm brightness variation per plank
    const shade = (rand() - 0.5) * 18;
    ctx.fillStyle =
      shade > 0
        ? `rgba(255, 238, 210, ${shade / 255})`
        : `rgba(45, 25, 10, ${-shade / 255})`;
    ctx.fillRect(0, y0, size, plankH);

    // Wood grain streaks
    for (let g = 0; g < 14; g++) {
      const gy = y0 + rand() * plankH;
      ctx.strokeStyle = grainHex;
      ctx.globalAlpha = 0.14 + rand() * 0.16;
      ctx.lineWidth = 1 + rand() * 1.4;
      ctx.beginPath();
      ctx.moveTo(0, gy);
      const wave = (rand() - 0.5) * 4;
      ctx.bezierCurveTo(size * 0.33, gy + wave, size * 0.66, gy - wave, size, gy);
      ctx.stroke();

      bctx.strokeStyle = '#c8c8c8';
      bctx.globalAlpha = 0.18;
      bctx.beginPath();
      bctx.moveTo(0, gy);
      bctx.lineTo(size, gy);
      bctx.stroke();
    }
    ctx.globalAlpha = 1;
    bctx.globalAlpha = 1;

    // Subtle knot on some planks
    if (rand() > 0.58) {
      const kx = 24 + rand() * (size - 48);
      const ky = y0 + plankH * (0.3 + rand() * 0.4);
      ctx.fillStyle = seamHex;
      ctx.globalAlpha = 0.28;
      ctx.beginPath();
      ctx.ellipse(kx, ky, 6 + rand() * 5, 2.5 + rand() * 2, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalAlpha = 1;
    }

    // Horizontal plank seam
    ctx.fillStyle = seamHex;
    ctx.fillRect(0, y0, size, 2.2);
    bctx.fillStyle = '#262626';
    bctx.fillRect(0, y0, size, 3);

    // Staggered vertical joint
    const vx = Math.floor(((i * 97 + 40) % (size - 40)) + 20);
    ctx.fillStyle = seamHex;
    ctx.globalAlpha = 0.65;
    ctx.fillRect(vx, y0, 1.8, plankH);
    ctx.globalAlpha = 1;
    bctx.fillStyle = '#383838';
    bctx.fillRect(vx, y0, 2, plankH);
  }

  return {
    color: finalizeTexture(canvas, 2, 2, true),
    bump: finalizeTexture(bumpCanvas, 2, 2, false),
  };
}

function buildRoofShingles(): THREE.CanvasTexture {
  const size = 256;
  const { canvas, ctx } = createCanvas(size);
  const rand = makeRand(312);

  ctx.fillStyle = '#5c4b42';
  ctx.fillRect(0, 0, size, size);

  const rows = 8;
  const cols = 6;
  const rh = size / rows;
  const cw = size / cols;

  for (let r = 0; r < rows; r++) {
    const offsetX = (r % 2) * (cw * 0.5);
    for (let c = -1; c <= cols; c++) {
      const x = c * cw + offsetX;
      const y = r * rh;
      const tone = 72 + Math.floor(rand() * 28);
      ctx.fillStyle = `rgb(${tone + 14}, ${tone + 2}, ${tone - 4})`;
      ctx.fillRect(x + 1, y + 1, cw - 2, rh - 2);

      // Bottom shadow lip of each shingle
      ctx.fillStyle = 'rgba(20, 14, 10, 0.45)';
      ctx.fillRect(x, y + rh - 3, cw, 3);
    }
  }

  return finalizeTexture(canvas, 3, 3, true);
}

function buildStoneWall(): { color: THREE.CanvasTexture; bump: THREE.CanvasTexture } {
  const size = 256;
  const { canvas, ctx } = createCanvas(size);
  const { canvas: bumpCanvas, ctx: bctx } = createCanvas(size);
  const rand = makeRand(719);

  // Mortar background
  ctx.fillStyle = '#8b877f';
  ctx.fillRect(0, 0, size, size);
  bctx.fillStyle = '#2d2d2d';
  bctx.fillRect(0, 0, size, size);

  const rows = 6;
  const rh = size / rows;

  for (let r = 0; r < rows; r++) {
    let x = -((r % 2) * 26);
    while (x < size) {
      const w = 36 + rand() * 34;
      const v = 138 + Math.floor(rand() * 36);
      const warm = Math.floor((rand() - 0.5) * 14);
      ctx.fillStyle = `rgb(${v + warm}, ${v + Math.floor(warm * 0.5)}, ${v - warm})`;
      ctx.beginPath();
      ctx.roundRect(x + 2, r * rh + 2, w - 4, rh - 4, 5);
      ctx.fill();

      bctx.fillStyle = `rgb(${180 + Math.floor(rand() * 55)}, ${180 + Math.floor(rand() * 55)}, ${180 + Math.floor(rand() * 55)})`;
      bctx.beginPath();
      bctx.roundRect(x + 3, r * rh + 3, w - 6, rh - 6, 5);
      bctx.fill();

      x += w;
    }
  }

  return {
    color: finalizeTexture(canvas, 2, 1, true),
    bump: finalizeTexture(bumpCanvas, 2, 1, false),
  };
}

function buildBarkTexture(): THREE.CanvasTexture {
  const size = 128;
  const { canvas, ctx } = createCanvas(size);
  const rand = makeRand(991);

  ctx.fillStyle = '#6c503a';
  ctx.fillRect(0, 0, size, size);

  for (let i = 0; i < 65; i++) {
    const x = rand() * size;
    const w = 2 + rand() * 4;
    ctx.fillStyle = rand() > 0.5 ? 'rgba(42, 27, 16, 0.35)' : 'rgba(150, 120, 92, 0.22)';
    ctx.fillRect(x, 0, w, size);
  }
  return finalizeTexture(canvas, 1, 2, true);
}

function buildGroundDetailTexture(): THREE.CanvasTexture {
  const size = 256;
  const { canvas, ctx } = createCanvas(size);
  const rand = makeRand(555);

  // Neutral white-ish base so vertexColors multiply cleanly without darkening
  ctx.fillStyle = '#f2f2f0';
  ctx.fillRect(0, 0, size, size);

  for (let i = 0; i < 1600; i++) {
    const x = rand() * size;
    const y = rand() * size;
    const r = 1 + rand() * 2.6;
    ctx.fillStyle =
      rand() > 0.5 ? 'rgba(255, 255, 255, 0.16)' : 'rgba(130, 130, 125, 0.14)';
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  }

  return finalizeTexture(canvas, 26, 26, true);
}

export function getProceduralTextures(): TextureBundle {
  if (cachedBundle) return cachedBundle;

  const planks = buildWoodPlanks('#a87c52', '#5b3c22', '#4c321c', 7, 101);
  const floor = buildWoodPlanks('#b98c5f', '#6b472a', '#593b22', 8, 202);
  const stone = buildStoneWall();

  cachedBundle = {
    woodPlanks: planks.color,
    woodPlanksBump: planks.bump,
    woodFloor: floor.color,
    roofShingles: buildRoofShingles(),
    stoneWall: stone.color,
    stoneWallBump: stone.bump,
    bark: buildBarkTexture(),
    groundDetail: buildGroundDetailTexture(),
  };

  return cachedBundle;
}
