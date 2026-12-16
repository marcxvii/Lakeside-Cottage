import { MATERIAL_IDS, MATERIAL_META, type Inventory, type MaterialId } from '../ai-craft/types';
import {
  BIOME_LIST,
  WEATHER_LABELS,
  WEATHER_ORDER,
  type BiomeId,
  type WeatherType,
} from '../world/BiomeConfig';

export interface QuestView {
  label: string;
  title: string;
  flavor: string;
  requirements: Array<{
    materialId: MaterialId;
    required: number;
    current: number;
    hint: string;
  }>;
  footerNote?: string;
}

export interface HudCallbacks {
  onStartClick: () => void;
  onSelectBiome: (biomeId: BiomeId) => void;
  onSelectWeather: (weather: WeatherType) => void;
}

export class Hud {
  private readonly crosshair: HTMLDivElement;
  private readonly promptEl: HTMLDivElement;
  private readonly statusTextEl: HTMLSpanElement;
  private readonly statusDotEl: HTMLSpanElement;
  private readonly inventoryEl: HTMLDivElement;
  private readonly questEl: HTMLDivElement;
  private readonly placementBanner: HTMLDivElement;
  private readonly toastEl: HTMLDivElement;
  private readonly startOverlay: HTMLDivElement;

  private toastTimer: number | null = null;

  constructor(
    container: HTMLElement,
    initialBiome: BiomeId,
    initialWeather: WeatherType,
    callbacks: HudCallbacks
  ) {
    // Crosshair
    this.crosshair = document.createElement('div');
    this.crosshair.className = 'hud-crosshair';
    container.appendChild(this.crosshair);

    // Center interaction prompt
    this.promptEl = document.createElement('div');
    this.promptEl.className = 'hud-prompt';
    container.appendChild(this.promptEl);

    // Top-left status + inventory
    const statusWrap = document.createElement('div');
    statusWrap.className = 'hud-status';

    const pill = document.createElement('div');
    pill.className = 'hud-status-pill';
    this.statusDotEl = document.createElement('span');
    this.statusDotEl.className = 'dot';
    this.statusTextEl = document.createElement('span');
    pill.append(this.statusDotEl, this.statusTextEl);

    this.inventoryEl = document.createElement('div');
    this.inventoryEl.className = 'hud-inventory';

    statusWrap.append(pill, this.inventoryEl);
    container.appendChild(statusWrap);

    // Top-right quest tracker
    this.questEl = document.createElement('div');
    this.questEl.className = 'hud-quest';
    container.appendChild(this.questEl);

    // Bottom-left controls
    const controls = document.createElement('div');
    controls.className = 'hud-controls';
    controls.innerHTML = `
      <div><kbd>WASD</kbd> 移动 · <kbd>Shift</kbd> 疾走 · <kbd>E</kbd> 交互/拾荒/建造</div>
      <div><kbd>T</kbd> 晴昼/星夜 · <kbd>R</kbd> 切换天气(晴/雨/雪/雾) · <kbd>B</kbd> 切换地形包</div>
      <div><kbd>Tab</kbd> AI 许愿造物 · <kbd>Shift</kbd>+<kbd>Backspace</kbd> 重置存档</div>
    `;
    container.appendChild(controls);

    // Placement banner
    this.placementBanner = document.createElement('div');
    this.placementBanner.className = 'hud-placement-banner';
    this.placementBanner.innerHTML =
      '摆放模式：准星对准位置 · <b>Q / E</b> 旋转 45° · <b>左键</b> 确认摆放 · <b>右键</b> 取消';
    container.appendChild(this.placementBanner);

    // Toast
    this.toastEl = document.createElement('div');
    this.toastEl.className = 'hud-toast';
    container.appendChild(this.toastEl);

    // Start overlay with Biome & Weather pack selector
    this.startOverlay = document.createElement('div');
    this.startOverlay.className = 'start-overlay';

    const biomeCardsHtml = BIOME_LIST.map(
      (b) => `
      <button type="button" class="biome-card ${b.id === initialBiome ? 'selected' : ''}" data-biome="${b.id}">
        <div class="biome-card-top">
          <span class="biome-name">${b.name}</span>
          <span class="biome-badge">${b.badge}</span>
        </div>
        <div class="biome-sub">${b.subtitle}</div>
        <div class="biome-desc">${b.description}</div>
      </button>
    `
    ).join('');

    const weatherChipsHtml = WEATHER_ORDER.map(
      (w) => `
      <button type="button" class="weather-chip ${w === initialWeather ? 'selected' : ''}" data-weather="${w}">
        ${WEATHER_LABELS[w]}
      </button>
    `
    ).join('');

    this.startOverlay.innerHTML = `
      <div class="start-card start-card-wide">
        <h1>Lakeside Cottage</h1>
        <p>挑选一处心仪的隐居地形包与天气组合，亲手修好木屋与落地窗，关上门享受温暖静谧的自然时光。</p>
        <div class="selector-label">选择初始地形包（实时预览背景）</div>
        <div class="biome-grid">${biomeCardsHtml}</div>
        <div class="selector-label">搭配天气氛围</div>
        <div class="weather-row">${weatherChipsHtml}</div>
        <button type="button" class="cta start-enter-btn">进入第一人称视角</button>
      </div>
    `;

    this.startOverlay.querySelectorAll<HTMLButtonElement>('.biome-card').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const id = btn.dataset.biome as BiomeId;
        this.highlightBiome(id);
        callbacks.onSelectBiome(id);
      });
    });

    this.startOverlay.querySelectorAll<HTMLButtonElement>('.weather-chip').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const w = btn.dataset.weather as WeatherType;
        this.highlightWeather(w);
        callbacks.onSelectWeather(w);
      });
    });

    const enterBtn = this.startOverlay.querySelector('.start-enter-btn') as HTMLButtonElement;
    enterBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      callbacks.onStartClick();
    });

    container.appendChild(this.startOverlay);
  }

  public highlightBiome(biomeId: BiomeId): void {
    this.startOverlay.querySelectorAll<HTMLButtonElement>('.biome-card').forEach((btn) => {
      btn.classList.toggle('selected', btn.dataset.biome === biomeId);
    });
  }

  public highlightWeather(weather: WeatherType): void {
    this.startOverlay.querySelectorAll<HTMLButtonElement>('.weather-chip').forEach((btn) => {
      btn.classList.toggle('selected', btn.dataset.weather === weather);
    });
  }

  public setStartOverlayVisible(visible: boolean): void {
    this.startOverlay.classList.toggle('hidden', !visible);
  }

  public setPrompt(keyLabel: string | null, text?: string): void {
    if (!keyLabel || !text) {
      this.promptEl.classList.remove('visible');
      this.crosshair.classList.remove('active');
      return;
    }
    this.promptEl.innerHTML = `<span class="key-badge">${keyLabel}</span>${text}`;
    this.promptEl.classList.add('visible');
    this.crosshair.classList.add('active');
  }

  public setPlacementMode(active: boolean, itemName?: string): void {
    this.placementBanner.classList.toggle('visible', active);
    if (active && itemName) {
      this.placementBanner.innerHTML = `正在摆放「${itemName}」：<b>Q / E</b> 旋转 45° · <b>左键</b> 确认 · <b>右键</b> 取消`;
    }
  }

  public updateStatus(timeWeatherLabel: string, sheltered: boolean): void {
    const shelterTag = sheltered ? '屋内暖光庇护' : '户外微风';
    this.statusTextEl.textContent = `${timeWeatherLabel} · ${shelterTag}`;
    this.statusDotEl.classList.toggle('sheltered', sheltered);
  }

  public updateInventory(inv: Inventory): void {
    const chips: string[] = [];
    for (const id of MATERIAL_IDS) {
      const count = inv[id] || 0;
      if (count > 0) {
        chips.push(
          `<span class="hud-inv-chip">${MATERIAL_META[id].name}<strong>×${count}</strong></span>`
        );
      }
    }
    this.inventoryEl.innerHTML =
      chips.length > 0
        ? chips.join('')
        : '<span class="hud-inv-chip">背包空空如也 · 去周边光圈拾荒</span>';
  }

  public updateQuest(quest: QuestView): void {
    const reqHtml = quest.requirements
      .map((r) => {
        const done = r.current >= r.required;
        const name = MATERIAL_META[r.materialId].name;
        return `
          <div class="hud-quest-req ${done ? 'done' : ''}">
            <span>${name}<span class="hint">(${r.hint})</span></span>
            <span>${Math.min(r.current, r.required)} / ${r.required}</span>
          </div>
        `;
      })
      .join('');

    const footer = quest.footerNote
      ? `<div style="margin-top:9px;font-size:12px;color:#f0be74;">${quest.footerNote}</div>`
      : '';

    this.questEl.innerHTML = `
      <div class="hud-quest-label">${quest.label}</div>
      <div class="hud-quest-title">${quest.title}</div>
      <div class="hud-quest-flavor">${quest.flavor}</div>
      <div class="hud-quest-reqs">${reqHtml}</div>
      ${footer}
    `;
  }

  public showToast(message: string): void {
    this.toastEl.textContent = message;
    this.toastEl.classList.add('visible');
    if (this.toastTimer !== null) {
      window.clearTimeout(this.toastTimer);
    }
    this.toastTimer = window.setTimeout(() => {
      this.toastEl.classList.remove('visible');
      this.toastTimer = null;
    }, 2800);
  }
}
