import {
  MATERIAL_IDS,
  MATERIAL_META,
  type CraftBlueprint,
  type CraftPart,
  type CraftRequirement,
  type MaterialId,
} from './types';

const MOCK_BLUEPRINTS: CraftBlueprint[] = [
  {
    id: 'mock_floor_lamp',
    name: '复古暖光落地灯',
    category: 'lighting',
    placement: 'floor',
    boundingSize: [0.55, 1.65, 0.55],
    quest: {
      title: '一隅暖灯',
      flavorText: '雨夜的湖畔需要一束柔和的琥珀色灯光，照亮木纹地板与窗外的细雨。',
      requirements: [
        { materialId: 'driftwood', count: 2, locationHint: '松林倒木堆' },
        { materialId: 'copper_wire', count: 1, locationHint: '树林废弃发电机棚' },
        { materialId: 'rough_fabric', count: 1, locationHint: '岸边旧帐篷' },
      ],
    },
    lightSource: {
      enabled: true,
      color: '#ffbe6b',
      intensity: 2.6,
      distance: 8.5,
      position: [0, 1.38, 0],
    },
    parts: [
      { shape: 'cylinder', args: [0.22, 0.26, 0.06, 16], position: [0, 0.03, 0], color: '#4c3a2b', roughness: 0.78 },
      { shape: 'cylinder', args: [0.15, 0.19, 0.05, 14], position: [0, 0.08, 0], color: '#705843', roughness: 0.65, metalness: 0.35 },
      { shape: 'cylinder', args: [0.028, 0.035, 1.24, 10], position: [0, 0.72, 0], color: '#5c432e', roughness: 0.8 },
      { shape: 'torus', args: [0.05, 0.014, 14], position: [0, 0.68, 0], rotation: [Math.PI / 2, 0, 0], color: '#b58d52', roughness: 0.38, metalness: 0.75 },
      { shape: 'cylinder', args: [0.02, 0.02, 0.14, 10], position: [0, 1.36, 0], color: '#b58d52', roughness: 0.38, metalness: 0.75 },
      { shape: 'cone', args: [0.28, 0.34, 16], position: [0, 1.48, 0], color: '#d8c39e', roughness: 0.9, emissive: '#94622b' },
      { shape: 'sphere', args: [0.075], position: [0, 1.38, 0], color: '#fff0cc', roughness: 0.2, emissive: '#ffbe66' },
      { shape: 'cylinder', args: [0.04, 0.04, 0.03, 12], position: [0, 1.65, 0], color: '#9c7844', roughness: 0.4, metalness: 0.7 },
    ],
  },
  {
    id: 'mock_rocking_chair',
    name: '靠窗木摇椅',
    category: 'furniture',
    placement: 'floor',
    boundingSize: [0.78, 1.05, 0.96],
    quest: {
      title: '观湖摇椅',
      flavorText: '把打磨好的松木与粗麻软垫拼成一把摇椅，摆在落地窗前听雨看湖。',
      requirements: [
        { materialId: 'driftwood', count: 3, locationHint: '松林倒木堆' },
        { materialId: 'rough_fabric', count: 2, locationHint: '岸边旧帐篷' },
      ],
    },
    parts: [
      // Curved-look rocker skids
      { shape: 'box', args: [0.06, 0.06, 0.96], position: [-0.31, 0.05, 0], color: '#5c3f28', roughness: 0.86 },
      { shape: 'box', args: [0.06, 0.06, 0.96], position: [0.31, 0.05, 0], color: '#5c3f28', roughness: 0.86 },
      // 4 legs
      { shape: 'cylinder', args: [0.028, 0.03, 0.42, 8], position: [-0.3, 0.27, 0.24], color: '#6d4c31', roughness: 0.85 },
      { shape: 'cylinder', args: [0.028, 0.03, 0.42, 8], position: [0.3, 0.27, 0.24], color: '#6d4c31', roughness: 0.85 },
      { shape: 'cylinder', args: [0.028, 0.03, 0.4, 8], position: [-0.3, 0.26, -0.24], color: '#6d4c31', roughness: 0.85 },
      { shape: 'cylinder', args: [0.028, 0.03, 0.4, 8], position: [0.3, 0.26, -0.24], color: '#6d4c31', roughness: 0.85 },
      // Seat & fabric cushion
      { shape: 'box', args: [0.68, 0.06, 0.6], position: [0, 0.47, 0], color: '#7a5638', roughness: 0.84 },
      { shape: 'box', args: [0.58, 0.07, 0.52], position: [0, 0.53, 0.01], color: '#9f8f76', roughness: 0.96 },
      // Armrests
      { shape: 'box', args: [0.08, 0.05, 0.56], position: [-0.32, 0.72, 0.02], color: '#6d4c31', roughness: 0.85 },
      { shape: 'box', args: [0.08, 0.05, 0.56], position: [0.32, 0.72, 0.02], color: '#6d4c31', roughness: 0.85 },
      // Backrest frame + pillow
      { shape: 'box', args: [0.64, 0.58, 0.06], position: [0, 0.78, -0.28], rotation: [-0.16, 0, 0], color: '#6d4c31', roughness: 0.86 },
      { shape: 'box', args: [0.52, 0.42, 0.07], position: [0, 0.79, -0.22], rotation: [-0.16, 0, 0], color: '#8f816a', roughness: 0.95 },
    ],
  },
  {
    id: 'mock_stone_fireplace',
    name: '复古石砌小壁炉',
    category: 'lighting',
    placement: 'floor',
    boundingSize: [1.3, 1.65, 0.72],
    quest: {
      title: '壁炉微火',
      flavorText: '用岸边的风化石块垒起一座温暖的小壁炉，让橘红色的炉火驱散湖面寒意。',
      requirements: [
        { materialId: 'weathered_stone', count: 3, locationHint: '岸边旧帐篷' },
        { materialId: 'scrap_metal', count: 2, locationHint: '湖边废弃船屋 / 发电机棚' },
        { materialId: 'driftwood', count: 2, locationHint: '松林倒木堆' },
      ],
    },
    lightSource: {
      enabled: true,
      color: '#ff8e3c',
      intensity: 3.4,
      distance: 10.5,
      position: [0, 0.45, 0.12],
    },
    parts: [
      // Hearth base
      { shape: 'box', args: [1.3, 0.14, 0.74], position: [0, 0.07, 0], color: '#686764', roughness: 0.94 },
      // Side stone pillars
      { shape: 'box', args: [0.28, 0.92, 0.62], position: [-0.46, 0.58, -0.02], color: '#787570', roughness: 0.93 },
      { shape: 'box', args: [0.28, 0.92, 0.62], position: [0.46, 0.58, -0.02], color: '#787570', roughness: 0.93 },
      // Firebox back wall
      { shape: 'box', args: [0.7, 0.9, 0.14], position: [0, 0.58, -0.26], color: '#454341', roughness: 0.96 },
      // Heavy timber mantel
      { shape: 'box', args: [1.36, 0.13, 0.72], position: [0, 1.09, 0.01], color: '#5b3f28', roughness: 0.85 },
      // Chimney hood
      { shape: 'box', args: [0.84, 0.52, 0.48], position: [0, 1.4, -0.06], color: '#6c6a66', roughness: 0.94 },
      // Cast iron grate
      { shape: 'box', args: [0.56, 0.04, 0.34], position: [0, 0.18, 0.02], color: '#2b2c2e', roughness: 0.65, metalness: 0.6 },
      // Firewood logs
      { shape: 'cylinder', args: [0.055, 0.06, 0.46, 8], position: [0, 0.25, 0.02], rotation: [0, 0.2, Math.PI / 2], color: '#4c3220', roughness: 0.95 },
      { shape: 'cylinder', args: [0.05, 0.055, 0.42, 8], position: [0.02, 0.31, -0.02], rotation: [0, -0.35, Math.PI / 2], color: '#3f281a', roughness: 0.95 },
      // Glowing embers & flame
      { shape: 'cone', args: [0.13, 0.28, 8], position: [0, 0.42, 0.02], color: '#ff8a2b', roughness: 0.3, emissive: '#ff6414' },
      { shape: 'sphere', args: [0.1], position: [-0.08, 0.34, 0.05], color: '#ffaa44', roughness: 0.3, emissive: '#ff7b1c' },
    ],
  },
  {
    id: 'mock_lake_desk',
    name: '湖景木书桌',
    category: 'furniture',
    placement: 'floor',
    boundingSize: [1.4, 0.82, 0.74],
    quest: {
      title: '临湖书案',
      flavorText: '造一张厚实的松木书桌，放上一盏小油灯和几本旧笔记，记录隐居湖畔的每一天。',
      requirements: [
        { materialId: 'driftwood', count: 3, locationHint: '松林倒木堆' },
        { materialId: 'salvaged_glass', count: 1, locationHint: '湖边废弃船屋' },
        { materialId: 'scrap_metal', count: 1, locationHint: '湖边废弃船屋 / 发电机棚' },
      ],
    },
    lightSource: {
      enabled: true,
      color: '#ffd28a',
      intensity: 1.5,
      distance: 5.5,
      position: [0.42, 1.02, -0.14],
    },
    parts: [
      // Tabletop
      { shape: 'box', args: [1.38, 0.07, 0.72], position: [0, 0.75, 0], color: '#7d5a3b', roughness: 0.82 },
      // 4 legs
      { shape: 'box', args: [0.07, 0.72, 0.07], position: [-0.6, 0.36, -0.28], color: '#5d4129', roughness: 0.88 },
      { shape: 'box', args: [0.07, 0.72, 0.07], position: [0.6, 0.36, -0.28], color: '#5d4129', roughness: 0.88 },
      { shape: 'box', args: [0.07, 0.72, 0.07], position: [-0.6, 0.36, 0.28], color: '#5d4129', roughness: 0.88 },
      { shape: 'box', args: [0.07, 0.72, 0.07], position: [0.6, 0.36, 0.28], color: '#5d4129', roughness: 0.88 },
      // Drawer box + brass knob
      { shape: 'box', args: [0.48, 0.16, 0.56], position: [-0.34, 0.62, 0], color: '#6b4c31', roughness: 0.86 },
      { shape: 'sphere', args: [0.025], position: [-0.34, 0.62, 0.3], color: '#c49b56', roughness: 0.35, metalness: 0.8 },
      // Decorative notebook & glass lantern on desk
      { shape: 'box', args: [0.26, 0.035, 0.19], position: [-0.12, 0.805, 0.06], rotation: [0, 0.18, 0], color: '#8f6c52', roughness: 0.9 },
      { shape: 'cylinder', args: [0.07, 0.08, 0.04, 12], position: [0.42, 0.805, -0.14], color: '#4e4842', roughness: 0.5, metalness: 0.65 },
      { shape: 'cylinder', args: [0.055, 0.06, 0.17, 12], position: [0.42, 0.91, -0.14], color: '#d9ecfa', roughness: 0.15, opacity: 0.55 },
      { shape: 'sphere', args: [0.038], position: [0.42, 0.89, -0.14], color: '#ffe6ad', roughness: 0.2, emissive: '#ffba52' },
    ],
  },
  {
    id: 'mock_pine_bed',
    name: '松木暖被单人床',
    category: 'furniture',
    placement: 'floor',
    boundingSize: [1.15, 0.86, 2.05],
    quest: {
      title: '安眠之榻',
      flavorText: '一张结实的原木床架与柔软麻布被褥，让雨声成为最好的催眠曲。',
      requirements: [
        { materialId: 'driftwood', count: 3, locationHint: '松林倒木堆' },
        { materialId: 'rough_fabric', count: 3, locationHint: '岸边旧帐篷' },
      ],
    },
    parts: [
      // Frame & headboard
      { shape: 'box', args: [1.12, 0.14, 2.02], position: [0, 0.28, 0], color: '#6b4b30', roughness: 0.86 },
      { shape: 'box', args: [1.14, 0.82, 0.09], position: [0, 0.45, -0.98], color: '#5c3f28', roughness: 0.88 },
      { shape: 'box', args: [1.14, 0.44, 0.08], position: [0, 0.24, 0.98], color: '#5c3f28', roughness: 0.88 },
      // Legs
      { shape: 'box', args: [0.09, 0.22, 0.09], position: [-0.5, 0.11, -0.94], color: '#4d3420', roughness: 0.9 },
      { shape: 'box', args: [0.09, 0.22, 0.09], position: [0.5, 0.11, -0.94], color: '#4d3420', roughness: 0.9 },
      { shape: 'box', args: [0.09, 0.22, 0.09], position: [-0.5, 0.11, 0.94], color: '#4d3420', roughness: 0.9 },
      { shape: 'box', args: [0.09, 0.22, 0.09], position: [0.5, 0.11, 0.94], color: '#4d3420', roughness: 0.9 },
      // Mattress, quilt, pillow
      { shape: 'box', args: [1.02, 0.18, 1.88], position: [0, 0.44, 0], color: '#cfc5b4', roughness: 0.96 },
      { shape: 'box', args: [1.04, 0.1, 1.25], position: [0, 0.55, 0.3], color: '#6c7c6e', roughness: 0.95 },
      { shape: 'box', args: [0.68, 0.13, 0.38], position: [0, 0.58, -0.68], color: '#dfd6c7', roughness: 0.95 },
    ],
  },
];

let mockRotationCursor = 0;

function pickMockBlueprint(prompt: string): CraftBlueprint {
  const p = prompt.toLowerCase();
  let chosen: CraftBlueprint;

  if (/灯|光|烛|lamp|light|lantern/.test(p)) {
    chosen = MOCK_BLUEPRINTS[0];
  } else if (/椅|凳|沙发|chair|sofa|seat/.test(p)) {
    chosen = MOCK_BLUEPRINTS[1];
  } else if (/炉|火|炭|fire|hearth|stove/.test(p)) {
    chosen = MOCK_BLUEPRINTS[2];
  } else if (/桌|案|柜|架|desk|table|shelf/.test(p)) {
    chosen = MOCK_BLUEPRINTS[3];
  } else if (/床|榻|被|bed/.test(p)) {
    chosen = MOCK_BLUEPRINTS[4];
  } else {
    chosen = MOCK_BLUEPRINTS[mockRotationCursor % MOCK_BLUEPRINTS.length];
    mockRotationCursor += 1;
  }

  // Deep clone with unique id and custom display name if user typed a specific phrase
  const clone: CraftBlueprint = JSON.parse(JSON.stringify(chosen));
  clone.id = `${chosen.id}_${Date.now()}`;
  const trimmed = prompt.trim();
  if (trimmed.length >= 2 && trimmed.length <= 16) {
    clone.name = trimmed;
  }
  return clone;
}

const SYSTEM_PROMPT = `你是一个 3D 湖边木屋生存装修游戏的程序化蓝图设计师。
根据玩家的许愿描述，输出严格符合以下 TypeScript 接口的纯 JSON（不要包含 markdown 代码块或任何额外解释文字）：
- id: string
- name: string (中文物品名)
- category: "furniture" | "decor" | "lighting" | "structure"
- placement: "floor" | "wall" | "surface" | "ceiling"
- boundingSize: [width, height, depth] (真实米制)
- quest: { title: string, flavorText: string, requirements: Array<{ materialId: MaterialId, count: number, locationHint: string }> }
  * MaterialId 只能从以下 6 个值中选择，严禁编造：
    "driftwood" | "scrap_metal" | "salvaged_glass" | "weathered_stone" | "rough_fabric" | "copper_wire"
  * requirements 数量 1~3 项，每项 count 必须在 1~4 之间。
- lightSource?: { enabled: boolean, color: string, intensity: number, distance: number, position: [number, number, number] }
  * 如果是灯具、壁炉、蜡烛等发光物，必须设置 enabled: true 并给出暖色灯光参数。
- parts: 5~18 个基础几何体拼装：
  { shape: "box"|"cylinder"|"sphere"|"cone"|"torus", args: number[], position: [x,y,z], rotation?: [rx,ry,rz], color: "#rrggbb", roughness?: number, metalness?: number, opacity?: number, emissive?: "#rrggbb" }
  * 配色采用低饱和度自然复古风格，坐标以米为单位，y 从 0 往上构建。`;

function sanitizeBlueprint(raw: unknown, fallbackPrompt: string): CraftBlueprint {
  const obj = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const validShapes = new Set(['box', 'cylinder', 'sphere', 'cone', 'torus']);
  const validCategories = new Set(['furniture', 'decor', 'lighting', 'structure']);
  const validPlacements = new Set(['floor', 'wall', 'surface', 'ceiling']);

  const rawParts = Array.isArray(obj.parts) ? obj.parts : [];
  const parts: CraftPart[] = [];

  for (const item of rawParts.slice(0, 18)) {
    if (!item || typeof item !== 'object') continue;
    const p = item as Record<string, unknown>;
    const shape = validShapes.has(String(p.shape))
      ? (p.shape as CraftPart['shape'])
      : 'box';
    const args = Array.isArray(p.args)
      ? p.args.map((n) => Math.max(0.01, Math.min(4, Number(n) || 0.2)))
      : [0.4, 0.4, 0.4];
    const pos = Array.isArray(p.position) ? p.position : [0, 0.2, 0];
    const position: [number, number, number] = [
      Number(pos[0]) || 0,
      Number(pos[1]) || 0,
      Number(pos[2]) || 0,
    ];
    const rot = Array.isArray(p.rotation)
      ? ([Number(p.rotation[0]) || 0, Number(p.rotation[1]) || 0, Number(p.rotation[2]) || 0] as [
          number,
          number,
          number,
        ])
      : undefined;

    parts.push({
      shape,
      args,
      position,
      rotation: rot,
      color: typeof p.color === 'string' && p.color.startsWith('#') ? p.color : '#8b6d52',
      roughness: typeof p.roughness === 'number' ? p.roughness : 0.82,
      metalness: typeof p.metalness === 'number' ? p.metalness : 0.1,
      opacity: typeof p.opacity === 'number' ? p.opacity : 1,
      emissive: typeof p.emissive === 'string' && p.emissive.startsWith('#') ? p.emissive : undefined,
    });
  }

  if (parts.length < 5) {
    return pickMockBlueprint(fallbackPrompt);
  }

  const rawQuest = (obj.quest && typeof obj.quest === 'object' ? obj.quest : {}) as Record<
    string,
    unknown
  >;
  const rawReqs = Array.isArray(rawQuest.requirements) ? rawQuest.requirements : [];
  const reqMap = new Map<MaterialId, CraftRequirement>();

  for (const r of rawReqs) {
    if (!r || typeof r !== 'object') continue;
    const rec = r as Record<string, unknown>;
    const matId = String(rec.materialId) as MaterialId;
    if (!MATERIAL_IDS.includes(matId)) continue;
    const count = Math.max(1, Math.min(4, Math.round(Number(rec.count) || 1)));
    reqMap.set(matId, {
      materialId: matId,
      count,
      locationHint:
        typeof rec.locationHint === 'string' && rec.locationHint.trim()
          ? rec.locationHint.trim()
          : MATERIAL_META[matId].locationHint,
    });
  }

  if (reqMap.size === 0) {
    reqMap.set('driftwood', {
      materialId: 'driftwood',
      count: 2,
      locationHint: MATERIAL_META.driftwood.locationHint,
    });
  }

  const bs = Array.isArray(obj.boundingSize) ? obj.boundingSize : [0.8, 0.9, 0.8];
  const rawLight = obj.lightSource as Record<string, unknown> | undefined;
  const lightSource =
    rawLight && typeof rawLight === 'object' && rawLight.enabled
      ? {
          enabled: true,
          color:
            typeof rawLight.color === 'string' && rawLight.color.startsWith('#')
              ? rawLight.color
              : '#ffbe6b',
          intensity: Math.max(0.5, Math.min(5, Number(rawLight.intensity) || 2.2)),
          distance: Math.max(3, Math.min(14, Number(rawLight.distance) || 8)),
          position: (Array.isArray(rawLight.position)
            ? [
                Number(rawLight.position[0]) || 0,
                Number(rawLight.position[1]) || 0.8,
                Number(rawLight.position[2]) || 0,
              ]
            : [0, 0.8, 0]) as [number, number, number],
        }
      : undefined;

  return {
    id: typeof obj.id === 'string' && obj.id ? `${obj.id}_${Date.now()}` : `ai_${Date.now()}`,
    name: typeof obj.name === 'string' && obj.name.trim() ? obj.name.trim() : fallbackPrompt.trim(),
    category: validCategories.has(String(obj.category))
      ? (obj.category as CraftBlueprint['category'])
      : 'furniture',
    placement: validPlacements.has(String(obj.placement))
      ? (obj.placement as CraftBlueprint['placement'])
      : 'floor',
    boundingSize: [Number(bs[0]) || 0.8, Number(bs[1]) || 0.9, Number(bs[2]) || 0.8],
    quest: {
      title:
        typeof rawQuest.title === 'string' && rawQuest.title.trim()
          ? rawQuest.title.trim()
          : `制作「${fallbackPrompt.trim()}」`,
      flavorText:
        typeof rawQuest.flavorText === 'string' && rawQuest.flavorText.trim()
          ? rawQuest.flavorText.trim()
          : '在湖畔收集旧物，把心中的构想一点点安放进木屋。',
      requirements: Array.from(reqMap.values()),
    },
    lightSource,
    parts,
  };
}

export interface CraftApiResult {
  blueprint: CraftBlueprint;
  source: 'llm' | 'mock';
}

export async function generateBlueprint(wishText: string): Promise<CraftApiResult> {
  const apiBase = (import.meta.env.VITE_LLM_API_BASE as string | undefined)?.trim();
  const apiKey = (import.meta.env.VITE_LLM_API_KEY as string | undefined)?.trim();
  const model =
    (import.meta.env.VITE_LLM_MODEL as string | undefined)?.trim() || 'gpt-4o-mini';

  if (!apiKey) {
    // Small simulated delay for natural crafting feel
    await new Promise((r) => setTimeout(r, 320));
    return {
      blueprint: pickMockBlueprint(wishText),
      source: 'mock',
    };
  }

  try {
    const endpoint = `${(apiBase || 'https://api.openai.com/v1').replace(/\/$/, '')}/chat/completions`;
    const response = await fetch(endpoint, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model,
        temperature: 0.7,
        response_format: { type: 'json_object' },
        messages: [
          { role: 'system', content: SYSTEM_PROMPT },
          { role: 'user', content: `我想在湖边木屋里制作：${wishText}` },
        ],
      }),
    });

    if (!response.ok) {
      throw new Error(`HTTP ${response.status}`);
    }

    const data = (await response.json()) as {
      choices?: Array<{ message?: { content?: string } }>;
    };
    const content = data.choices?.[0]?.message?.content?.trim();
    if (!content) {
      throw new Error('Empty LLM response');
    }

    const jsonText = content.replace(/^```json\s*/i, '').replace(/```$/, '').trim();
    const parsed: unknown = JSON.parse(jsonText);

    return {
      blueprint: sanitizeBlueprint(parsed, wishText),
      source: 'llm',
    };
  } catch (err) {
    console.warn('[CraftApi] Falling back to offline mock blueprint:', err);
    return {
      blueprint: pickMockBlueprint(wishText),
      source: 'mock',
    };
  }
}
