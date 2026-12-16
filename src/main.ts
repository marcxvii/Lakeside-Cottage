import './style.css';
import * as THREE from 'three';
import { generateBlueprint } from './ai-craft/CraftApi';
import {
  MATERIAL_META,
  type CraftBlueprint,
  type CraftRequirement,
  type GameSaveData,
  type Inventory,
  type PlacedItemSave,
} from './ai-craft/types';
import { AmbientAudio } from './audio/AmbientAudio';
import { InputCollision, type AABB, type CollisionProvider } from './core/InputCollision';
import { SceneManager } from './core/SceneManager';
import { TimeWeather } from './core/TimeWeather';
import { Hud, type QuestView } from './ui/Hud';
import { WishUI } from './ui/WishUI';
import {
  BIOMES,
  BIOME_LIST,
  WEATHER_LABELS,
  WEATHER_ORDER,
  type BiomeId,
  type WeatherType,
} from './world/BiomeConfig';
import { CABIN_FLOOR_Y, Cabin } from './world/Cabin';
import { PlacementSystem } from './world/PlacementSystem';
import { ScavengePoints, type ScavengeNode } from './world/ScavengePoints';
import { TerrainLake } from './world/TerrainLake';

const SAVE_KEY = 'lakeside_cottage_save_v1';

const MAIN_QUEST_1_REQS: CraftRequirement[] = [
  { materialId: 'driftwood', count: 4, locationHint: '松林倒木堆' },
];

const MAIN_QUEST_2_REQS: CraftRequirement[] = [
  { materialId: 'salvaged_glass', count: 2, locationHint: '湖边船屋 / 溪畔木棚' },
  { materialId: 'driftwood', count: 2, locationHint: '松林倒木堆' },
];

function createEmptyInventory(): Inventory {
  return {
    driftwood: 0,
    scrap_metal: 0,
    salvaged_glass: 0,
    weathered_stone: 0,
    rough_fabric: 0,
    copper_wire: 0,
  };
}

function isValidBiomeId(value: unknown): value is BiomeId {
  return value === 'lakeside' || value === 'snowy_mountain' || value === 'autumn_valley';
}

function isValidWeather(value: unknown): value is WeatherType {
  return WEATHER_ORDER.includes(value as WeatherType);
}

function loadSaveData(): GameSaveData | null {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<GameSaveData>;
    if (parsed.version !== 1) return null;
    const biomeId: BiomeId = isValidBiomeId(parsed.biomeId) ? parsed.biomeId : 'lakeside';
    const weather: WeatherType = isValidWeather(parsed.weather)
      ? parsed.weather
      : parsed.isRaining
        ? 'rain'
        : BIOMES[biomeId].defaultWeather;

    return {
      version: 1,
      biomeId,
      weather,
      cabinStage: parsed.cabinStage === 1 || parsed.cabinStage === 2 ? parsed.cabinStage : 0,
      doorOpen: Boolean(parsed.doorOpen),
      inventory: { ...createEmptyInventory(), ...(parsed.inventory || {}) },
      activeWish: parsed.activeWish ?? null,
      placedItems: Array.isArray(parsed.placedItems) ? parsed.placedItems : [],
      timeOfDay:
        typeof parsed.timeOfDay === 'number'
          ? parsed.timeOfDay
          : BIOMES[biomeId].defaultTimeOfDay,
      isRaining: weather === 'rain',
    };
  } catch {
    return null;
  }
}

type InteractTarget =
  | { kind: 'door' }
  | { kind: 'workbench' }
  | { kind: 'scavenge'; node: ScavengeNode };

function bootstrap(): void {
  const app = document.getElementById('app');
  if (!app) return;

  const saved = loadSaveData();
  let currentBiomeId: BiomeId = saved?.biomeId ?? 'snowy_mountain';
  let currentBiome = BIOMES[currentBiomeId];

  const sceneManager = new SceneManager(app);
  const timeWeather = new TimeWeather(sceneManager);
  timeWeather.setBiome(currentBiome, true);

  const terrain = new TerrainLake(sceneManager.scene, currentBiome);
  const cabin = new Cabin(sceneManager.scene);
  cabin.setRoofSnow(currentBiome.hasRoofSnow);

  const scavenge = new ScavengePoints(sceneManager.scene, terrain, currentBiome);
  const placement = new PlacementSystem(sceneManager.scene, sceneManager.camera, cabin);
  const audio = new AmbientAudio();

  // Game state
  let inventory: Inventory = createEmptyInventory();
  let activeWish: CraftBlueprint | null = null;
  let placedItems: PlacedItemSave[] = [];

  if (saved) {
    cabin.setStage(saved.cabinStage);
    cabin.doorOpen = saved.doorOpen;
    inventory = saved.inventory;
    activeWish = saved.activeWish;
    placedItems = saved.placedItems;
    timeWeather.timeOfDay = saved.timeOfDay;
    timeWeather.setWeather(saved.weather);
    for (const item of placedItems) {
      placement.spawnPlacedItem(item);
    }
  }

  const persistState = (): void => {
    const data: GameSaveData = {
      version: 1,
      biomeId: currentBiomeId,
      weather: timeWeather.weather,
      cabinStage: cabin.stage,
      doorOpen: cabin.doorOpen,
      inventory,
      activeWish,
      placedItems,
      timeOfDay: timeWeather.timeOfDay,
      isRaining: timeWeather.isRaining,
    };
    try {
      localStorage.setItem(SAVE_KEY, JSON.stringify(data));
    } catch {
      // Ignore storage quota errors
    }
  };

  const hasRequirements = (reqs: CraftRequirement[]): boolean =>
    reqs.every((r) => (inventory[r.materialId] || 0) >= r.count);

  const consumeRequirements = (reqs: CraftRequirement[]): void => {
    for (const r of reqs) {
      inventory[r.materialId] = Math.max(0, (inventory[r.materialId] || 0) - r.count);
    }
  };

  let hud!: Hud;
  let wishUI!: WishUI;

  const applyBiome = (biomeId: BiomeId, resetWeatherToDefault = true): void => {
    currentBiomeId = biomeId;
    currentBiome = BIOMES[biomeId];
    terrain.setBiome(currentBiome);
    cabin.setRoofSnow(currentBiome.hasRoofSnow);
    scavenge.rebuild(terrain, currentBiome);
    timeWeather.setBiome(currentBiome, resetWeatherToDefault);
    hud.highlightBiome(biomeId);
    hud.highlightWeather(timeWeather.weather);
    persistState();
    refreshQuestAndInventory();
  };

  const input = new InputCollision(
    sceneManager.camera,
    sceneManager.renderer.domElement,
    new THREE.Vector3(0, CABIN_FLOOR_Y, 0.35),
    (locked) => {
      if (!wishUI.isOpen) {
        hud.setStartOverlayVisible(!locked);
      }
      if (locked) {
        audio.start();
      }
    }
  );

  hud = new Hud(app, currentBiomeId, timeWeather.weather, {
    onStartClick: () => {
      audio.start();
      input.requestPointerLock();
    },
    onSelectBiome: (biomeId) => {
      applyBiome(biomeId, true);
      hud.showToast(`已切换地形包：「${BIOMES[biomeId].name}」`);
    },
    onSelectWeather: (weather) => {
      timeWeather.setWeather(weather);
      persistState();
      hud.showToast(`天气已切换为：${WEATHER_LABELS[weather]}`);
    },
  });

  wishUI = new WishUI(
    app,
    async (wishText) => {
      const result = await generateBlueprint(wishText);
      activeWish = result.blueprint;
      persistState();
      refreshQuestAndInventory();
      const modeTag = result.source === 'llm' ? 'AI 蓝图' : '离线精选蓝图';
      hud.showToast(`已生成${modeTag}：「${result.blueprint.name}」，快去收集材料吧`);
    },
    () => {
      input.movementEnabled = true;
      hud.setStartOverlayVisible(false);
      input.requestPointerLock();
    }
  );

  const refreshQuestAndInventory = (): void => {
    hud.updateInventory(inventory);

    const waterViewWord = currentBiome.waterMode === 'stream' ? '山间小溪' : '开阔湖面';
    const glassHint = currentBiome.waterMode === 'stream' ? '溪畔旧木棚' : '湖边废弃船屋';

    let view: QuestView;
    if (cabin.stage === 0) {
      const ready = hasRequirements(MAIN_QUEST_1_REQS);
      view = {
        label: '主线任务 1 / 2',
        title: '遮风挡雨',
        flavor: `你身处「${currentBiome.name}」的木屋骨架中。去松林倒木堆收集浮木，回工作台补齐外墙与斜坡屋顶。`,
        requirements: MAIN_QUEST_1_REQS.map((r) => ({
          materialId: r.materialId,
          required: r.count,
          current: inventory[r.materialId] || 0,
          hint: r.locationHint,
        })),
        footerNote: ready ? '材料已齐备！回到室内角落工作台按 [E] 建造' : undefined,
      };
    } else if (cabin.stage === 1) {
      const ready = hasRequirements(MAIN_QUEST_2_REQS);
      view = {
        label: '主线任务 2 / 2',
        title: `面朝${waterViewWord}`,
        flavor: `外墙与屋顶已经立起。去${glassHint}找些完整旧玻璃和浮木，装上正对${waterViewWord}的巨幅落地窗。`,
        requirements: MAIN_QUEST_2_REQS.map((r) => ({
          materialId: r.materialId,
          required: r.count,
          current: inventory[r.materialId] || 0,
          hint: r.materialId === 'salvaged_glass' ? glassHint : r.locationHint,
        })),
        footerNote: ready ? '材料已齐备！回到工作台按 [E] 安装落地窗' : undefined,
      };
    } else if (activeWish) {
      const ready = hasRequirements(activeWish.quest.requirements);
      view = {
        label: 'AI 许愿造物',
        title: `${activeWish.quest.title} · ${activeWish.name}`,
        flavor: activeWish.quest.flavorText,
        requirements: activeWish.quest.requirements.map((r) => ({
          materialId: r.materialId,
          required: r.count,
          current: inventory[r.materialId] || 0,
          hint: r.locationHint,
        })),
        footerNote: ready
          ? '材料已齐备！回工作台按 [E] 合成并进入摆放模式'
          : '也可随时按 [Tab] 更换新的许愿蓝图',
      };
    } else {
      view = {
        label: '自由装修模式',
        title: `打造你的${currentBiome.name}小屋`,
        flavor:
          '落地窗已完工！关上木门感受屋内暖光与隔音包裹感，按 [Tab] 许愿家具，或按 [R]/[B] 自由搭配天气与地形。',
        requirements: [],
        footerNote: `已摆放家具：${placedItems.length} 件 · 按 [Tab] 发起新许愿`,
      };
    }

    hud.updateQuest(view);
  };

  refreshQuestAndInventory();

  const collisionProvider: CollisionProvider = {
    getColliders: (): AABB[] => [...cabin.getColliders(), ...terrain.colliders],
    getGroundHeight: (x: number, z: number): number => {
      if (cabin.isOnCabinFloor(x, z)) {
        return CABIN_FLOOR_Y;
      }
      return terrain.getHeightAt(x, z);
    },
    isWaterBlocked: (x: number, z: number): boolean => terrain.isWaterBlocked(x, z),
  };

  const getCurrentInteractTarget = (): InteractTarget | null => {
    const playerPos = input.position;

    const doorDist = Math.hypot(
      playerPos.x - cabin.doorHitboxPos.x,
      playerPos.z - cabin.doorHitboxPos.z
    );
    if (doorDist < 2.25) {
      return { kind: 'door' };
    }

    const benchDist = Math.hypot(
      playerPos.x - cabin.workbenchPos.x,
      playerPos.z - cabin.workbenchPos.z
    );
    if (benchDist < 2.35) {
      return { kind: 'workbench' };
    }

    const node = scavenge.getNearestInteractable(playerPos);
    if (node) {
      return { kind: 'scavenge', node };
    }

    return null;
  };

  const handleWorkbenchInteract = (): void => {
    if (cabin.stage === 0) {
      if (!hasRequirements(MAIN_QUEST_1_REQS)) {
        hud.showToast('材料不足：去松林倒木堆收集 4 份浮木');
        return;
      }
      consumeRequirements(MAIN_QUEST_1_REQS);
      cabin.setStage(1);
      audio.playBuild();
      persistState();
      refreshQuestAndInventory();
      hud.showToast('外墙与斜坡屋顶完工！雨雪不再落入屋内');
      return;
    }

    if (cabin.stage === 1) {
      if (!hasRequirements(MAIN_QUEST_2_REQS)) {
        hud.showToast('材料不足：需要 2 份完整旧玻璃与 2 份浮木');
        return;
      }
      consumeRequirements(MAIN_QUEST_2_REQS);
      cabin.setStage(2);
      audio.playBuild();
      persistState();
      refreshQuestAndInventory();
      hud.showToast('巨幅落地窗完工！关上木门听雨看雪，或按 [Tab] 许愿造物');
      return;
    }

    if (!activeWish) {
      hud.showToast('按 [Tab] 输入想造的家具，生成蓝图后再来工作台合成');
      return;
    }

    if (!hasRequirements(activeWish.quest.requirements)) {
      hud.showToast('当前许愿蓝图材料尚未集齐，请查看右上角清单');
      return;
    }

    const blueprintToPlace = activeWish;
    audio.playPickup();
    hud.setPlacementMode(true, blueprintToPlace.name);

    placement.startPlacement(
      blueprintToPlace,
      (savedItem) => {
        consumeRequirements(blueprintToPlace.quest.requirements);
        placedItems.push(savedItem);
        activeWish = null;
        audio.playBuild();
        hud.setPlacementMode(false);
        persistState();
        refreshQuestAndInventory();
        hud.showToast(`已将「${blueprintToPlace.name}」摆进木屋并自动存档`);
      },
      () => {
        hud.setPlacementMode(false);
        hud.showToast('已取消摆放，材料未消耗');
      }
    );
  };

  const resetSave = (): void => {
    localStorage.removeItem(SAVE_KEY);
    cabin.setStage(0);
    cabin.doorOpen = false;
    inventory = createEmptyInventory();
    activeWish = null;
    placedItems = [];
    placement.cancel(false);
    placement.clearAllPlaced();
    applyBiome(currentBiomeId, true);
    input.position.set(0, CABIN_FLOOR_Y, 0.35);
    input.yaw = 0;
    input.pitch = -0.05;
    hud.setPlacementMode(false);
    refreshQuestAndInventory();
    hud.showToast('存档已重置，回到木屋骨架开局');
  };

  window.addEventListener('keydown', (e) => {
    if (e.shiftKey && e.code === 'Backspace') {
      e.preventDefault();
      resetSave();
      return;
    }

    if (e.code === 'Tab') {
      e.preventDefault();
      if (placement.isActive) {
        placement.cancel(true);
      }
      if (wishUI.isOpen) {
        wishUI.close();
      } else {
        input.movementEnabled = false;
        input.clearKeys();
        input.exitPointerLock();
        hud.setStartOverlayVisible(false);
        wishUI.open();
      }
      return;
    }

    if (wishUI.isOpen) {
      if (e.code === 'Escape') {
        wishUI.close();
      }
      return;
    }

    if (!input.isPointerLocked) return;

    if (placement.isActive) {
      if (e.code === 'KeyQ') {
        placement.rotateLeft();
      } else if (e.code === 'KeyE') {
        placement.rotateRight();
      } else if (e.code === 'Escape') {
        placement.cancel(true);
      }
      return;
    }

    // T: toggle day/night
    if (e.code === 'KeyT') {
      const nowNight = timeWeather.toggleDayNight();
      persistState();
      hud.showToast(nowNight ? '星夜降临，门廊与室内暖灯亮起' : '阳光洒满山谷与水岸');
      return;
    }

    // R: cycle weather (clear -> rain -> snow -> mist)
    if (e.code === 'KeyR') {
      const nextWeather = timeWeather.cycleWeather();
      hud.highlightWeather(nextWeather);
      persistState();
      hud.showToast(`天气已切换为：${WEATHER_LABELS[nextWeather]}`);
      return;
    }

    // B: cycle biome pack live!
    if (e.code === 'KeyB') {
      const idx = BIOME_LIST.findIndex((b) => b.id === currentBiomeId);
      const nextBiome = BIOME_LIST[(idx + 1) % BIOME_LIST.length];
      applyBiome(nextBiome.id, true);
      // Keep player safely positioned if standing outside near stream
      if (!cabin.isInside(input.position)) {
        input.position.set(0, CABIN_FLOOR_Y, 0.35);
      }
      hud.showToast(`已切换地形包：「${nextBiome.name}」· ${WEATHER_LABELS[timeWeather.weather]}`);
      return;
    }

    // E: interact
    if (e.code === 'KeyE') {
      const target = getCurrentInteractTarget();
      if (!target) return;

      if (target.kind === 'door') {
        const opened = cabin.toggleDoor();
        audio.playDoorCreak(opened);
        persistState();
        if (!opened && cabin.stage === 2 && cabin.isInside(input.position)) {
          hud.showToast('木门合上，屋内暖灯轻摇，屋外风声瞬间温柔下来');
        }
      } else if (target.kind === 'workbench') {
        handleWorkbenchInteract();
      } else if (target.kind === 'scavenge') {
        const drop = scavenge.scavenge(target.node);
        if (drop) {
          inventory[drop.materialId] = (inventory[drop.materialId] || 0) + 1;
          audio.playPickup();
          persistState();
          refreshQuestAndInventory();
          hud.showToast(`获得 ${drop.label} +1`);
        }
      }
    }
  });

  window.addEventListener('mousedown', (e) => {
    if (!input.isPointerLocked || wishUI.isOpen) return;
    if (!placement.isActive) return;

    if (e.button === 0) {
      placement.confirm();
    } else if (e.button === 2) {
      placement.cancel(true);
    }
  });

  window.addEventListener('contextmenu', (e) => {
    if (placement.isActive || input.isPointerLocked) {
      e.preventDefault();
    }
  });

  let saveTimer = 0;

  const clock = new THREE.Clock();
  const animate = (): void => {
    requestAnimationFrame(animate);
    const dt = Math.min(clock.getDelta(), 0.05);
    const elapsed = clock.elapsedTime;

    input.update(dt, collisionProvider);

    const hasRoof = cabin.stage >= 1;
    timeWeather.update(dt, elapsed, input.position, hasRoof, cabin.getRoofBounds());

    const inside = cabin.isInside(input.position);
    const isSheltered = inside && cabin.stage === 2 && !cabin.doorOpen;
    const isPartiallySheltered = inside && cabin.stage >= 1 && !isSheltered;

    const nightFactor = timeWeather.getNightFactor();
    cabin.update(dt, elapsed, nightFactor, isSheltered);
    scavenge.update(dt, elapsed);

    terrain.update(
      elapsed,
      sceneManager.sunLight.position,
      sceneManager.scene.background as THREE.Color,
      sceneManager.fog.color,
      sceneManager.fog.density,
      nightFactor
    );

    audio.updateAcoustics(
      isSheltered,
      isPartiallySheltered,
      timeWeather.weather,
      currentBiome.waterMode === 'stream'
    );

    if (placement.isActive) {
      placement.update();
      hud.setPrompt(null);
    } else if (input.isPointerLocked && !wishUI.isOpen) {
      const target = getCurrentInteractTarget();
      if (!target) {
        hud.setPrompt(null);
      } else if (target.kind === 'door') {
        hud.setPrompt('E', cabin.doorOpen ? '关上木门' : '打开木门');
      } else if (target.kind === 'workbench') {
        if (cabin.stage === 0) {
          hud.setPrompt(
            'E',
            hasRequirements(MAIN_QUEST_1_REQS)
              ? '建造外墙与斜坡屋顶'
              : '工作台（需 4 浮木建造外墙）'
          );
        } else if (cabin.stage === 1) {
          hud.setPrompt(
            'E',
            hasRequirements(MAIN_QUEST_2_REQS)
              ? '安装巨幅落地窗'
              : '工作台（需 2 旧玻璃 + 2 浮木）'
          );
        } else if (activeWish) {
          hud.setPrompt(
            'E',
            hasRequirements(activeWish.quest.requirements)
              ? `合成并摆放「${activeWish.name}」`
              : `工作台（「${activeWish.name}」材料未齐）`
          );
        } else {
          hud.setPrompt('Tab', '工作台已就绪 · 按 Tab 许愿新家具');
        }
      } else {
        const dropNames = target.node.drops.map((id) => MATERIAL_META[id].name).join(' / ');
        hud.setPrompt('E', `搜寻 ${target.node.name}（${dropNames}）`);
      }
    } else {
      hud.setPrompt(null);
    }

    hud.updateStatus(timeWeather.getTimeLabel(), isSheltered);

    saveTimer += dt;
    if (saveTimer > 8) {
      saveTimer = 0;
      persistState();
    }

    sceneManager.render();
  };

  animate();
}

bootstrap();
