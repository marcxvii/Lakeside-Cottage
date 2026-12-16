import type { BiomeId, WeatherType } from '../world/BiomeConfig';

export type MaterialId =
  | 'driftwood'
  | 'scrap_metal'
  | 'salvaged_glass'
  | 'weathered_stone'
  | 'rough_fabric'
  | 'copper_wire';

export const MATERIAL_IDS: readonly MaterialId[] = [
  'driftwood',
  'scrap_metal',
  'salvaged_glass',
  'weathered_stone',
  'rough_fabric',
  'copper_wire',
] as const;

export const MATERIAL_META: Record<
  MaterialId,
  { name: string; locationHint: string }
> = {
  driftwood: { name: '浮木', locationHint: '松林倒木堆' },
  scrap_metal: { name: '废金属', locationHint: '湖边废弃船屋 / 发电机棚' },
  salvaged_glass: { name: '完整旧玻璃', locationHint: '湖边废弃船屋' },
  weathered_stone: { name: '风化石块', locationHint: '岸边旧帐篷' },
  rough_fabric: { name: '粗麻布', locationHint: '岸边旧帐篷' },
  copper_wire: { name: '旧铜线', locationHint: '树林废弃发电机棚' },
};

export interface CraftRequirement {
  materialId: MaterialId;
  count: number;
  locationHint: string;
}

export interface CraftLightSource {
  enabled: boolean;
  color: string;
  intensity: number;
  distance: number;
  position: [number, number, number];
}

export interface CraftPart {
  shape: 'box' | 'cylinder' | 'sphere' | 'cone' | 'torus';
  args: number[];
  position: [number, number, number];
  rotation?: [number, number, number];
  color: string;
  roughness?: number;
  metalness?: number;
  opacity?: number;
  emissive?: string;
}

export interface CraftBlueprint {
  id: string;
  name: string;
  category: 'furniture' | 'decor' | 'lighting' | 'structure';
  placement: 'floor' | 'wall' | 'surface' | 'ceiling';
  boundingSize: [number, number, number];
  quest: {
    title: string;
    flavorText: string;
    requirements: CraftRequirement[];
  };
  lightSource?: CraftLightSource;
  parts: CraftPart[];
}

export interface PlacedItemSave {
  instanceId: string;
  blueprint: CraftBlueprint;
  position: [number, number, number];
  rotationY: number;
}

export type Inventory = Record<MaterialId, number>;

export interface GameSaveData {
  version: number;
  biomeId: BiomeId;
  weather: WeatherType;
  cabinStage: 0 | 1 | 2;
  doorOpen: boolean;
  inventory: Inventory;
  activeWish: CraftBlueprint | null;
  placedItems: PlacedItemSave[];
  timeOfDay: number;
  isRaining: boolean;
}
