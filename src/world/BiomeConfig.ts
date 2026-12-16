export type BiomeId = 'lakeside' | 'snowy_mountain' | 'autumn_valley';

export type WeatherType = 'clear' | 'rain' | 'snow' | 'mist';

export const WEATHER_ORDER: readonly WeatherType[] = [
  'clear',
  'rain',
  'snow',
  'mist',
] as const;

export const WEATHER_LABELS: Record<WeatherType, string> = {
  clear: '晴朗',
  rain: '细雨',
  snow: '飘雪',
  mist: '暖雾',
};

export interface BiomeDefinition {
  id: BiomeId;
  name: string;
  subtitle: string;
  description: string;
  badge: string;
  defaultWeather: WeatherType;
  defaultTimeOfDay: number;
  waterMode: 'lake' | 'stream';
  hasRoofSnow: boolean;
  palette: {
    daySkyTop: number;
    daySkyHorizon: number;
    nightSkyTop: number;
    nightSkyHorizon: number;
    groundPrimary: number;
    groundSecondary: number;
    shoreColor: number;
    waterDeep: number;
    waterShallow: number;
    foliageColors: number[];
    trunkColor: number;
    rockColor: number;
    fogDay: number;
    fogNight: number;
  };
  scavengeCoords: {
    pineLogs: [number, number];
    boathouse: [number, number];
    oldTent: [number, number];
    generatorShed: [number, number];
  };
}

export const BIOMES: Record<BiomeId, BiomeDefinition> = {
  lakeside: {
    id: 'lakeside',
    name: '晴雨湖畔',
    subtitle: '开阔湖景 · 葱郁松林',
    description: '波光粼粼的开阔湖面与青翠松林，适合听雨观湖、享受宁静水岸时光。',
    badge: '湖景经典',
    defaultWeather: 'clear',
    defaultTimeOfDay: 0.42,
    waterMode: 'lake',
    hasRoofSnow: false,
    palette: {
      daySkyTop: 0x5da4e8,
      daySkyHorizon: 0xd5ecfa,
      nightSkyTop: 0x10203b,
      nightSkyHorizon: 0x263f63,
      groundPrimary: 0x6f9659,
      groundSecondary: 0x5c824a,
      shoreColor: 0xc2b395,
      waterDeep: 0x226282,
      waterShallow: 0x62aac4,
      foliageColors: [0x3c6e47, 0x4b7e50, 0x2f5e3e],
      trunkColor: 0x6b4c35,
      rockColor: 0x8e918e,
      fogDay: 0xc8e3f2,
      fogNight: 0x1e324d,
    },
    scavengeCoords: {
      pineLogs: [-13, 9],
      boathouse: [14, -4.4],
      oldTent: [-12.5, -3.4],
      generatorShed: [15, 11.5],
    },
  },
  snowy_mountain: {
    id: 'snowy_mountain',
    name: '雪山溪畔',
    subtitle: '银装山谷 · 潺潺雪溪',
    description: '被明亮雪峰环抱的山中小屋，一条清澈小溪从门前蜿蜒流过，伴随轻柔飘雪与暖黄门灯。',
    badge: '全新雪景',
    defaultWeather: 'snow',
    defaultTimeOfDay: 0.44,
    waterMode: 'stream',
    hasRoofSnow: true,
    palette: {
      daySkyTop: 0x6cb0ec,
      daySkyHorizon: 0xe6f2fb,
      nightSkyTop: 0x162847,
      nightSkyHorizon: 0x355078,
      groundPrimary: 0xeef3f7,
      groundSecondary: 0xdce6f0,
      shoreColor: 0x9aa4ad,
      waterDeep: 0x2c789c,
      waterShallow: 0x86cde3,
      foliageColors: [0x325e49, 0x3d6e57, 0x284f3d],
      trunkColor: 0x5c4230,
      rockColor: 0x8f98a1,
      fogDay: 0xdfedf8,
      fogNight: 0x273c5c,
    },
    scavengeCoords: {
      pineLogs: [-13.5, 8.5],
      boathouse: [13.5, -9.2],
      oldTent: [-12.5, -9.5],
      generatorShed: [14.5, 10.5],
    },
  },
  autumn_valley: {
    id: 'autumn_valley',
    name: '秋日枫谷',
    subtitle: '金红林海 · 澄澈山溪',
    description: '阳光洒满金黄与暖红的枫林山谷，清溪绕屋而过，氛围明快温暖而治愈。',
    badge: '暖秋山谷',
    defaultWeather: 'mist',
    defaultTimeOfDay: 0.46,
    waterMode: 'stream',
    hasRoofSnow: false,
    palette: {
      daySkyTop: 0x62a4e2,
      daySkyHorizon: 0xf6dfc2,
      nightSkyTop: 0x182542,
      nightSkyHorizon: 0x384a6b,
      groundPrimary: 0xb68d4c,
      groundSecondary: 0x9d7a42,
      shoreColor: 0xb8a384,
      waterDeep: 0x2b6e84,
      waterShallow: 0x76b8c4,
      foliageColors: [0xd96b38, 0xe8a43a, 0xc94f32, 0x8a9c46],
      trunkColor: 0x7d6552,
      rockColor: 0x938d84,
      fogDay: 0xf0dec6,
      fogNight: 0x253552,
    },
    scavengeCoords: {
      pineLogs: [-13.5, 8.5],
      boathouse: [13.5, -9.2],
      oldTent: [-12.5, -9.5],
      generatorShed: [14.5, 10.5],
    },
  },
};

export const BIOME_LIST: BiomeDefinition[] = [
  BIOMES.lakeside,
  BIOMES.snowy_mountain,
  BIOMES.autumn_valley,
];
