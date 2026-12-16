export class WishUI {
  public isOpen = false;

  private readonly overlay: HTMLDivElement;
  private readonly input: HTMLInputElement;
  private readonly submitBtn: HTMLButtonElement;
  private readonly statusEl: HTMLDivElement;
  private readonly onSubmitWish: (wishText: string) => Promise<void>;
  private readonly onCloseCallback: () => void;

  constructor(
    container: HTMLElement,
    onSubmitWish: (wishText: string) => Promise<void>,
    onClose: () => void
  ) {
    this.onSubmitWish = onSubmitWish;
    this.onCloseCallback = onClose;

    this.overlay = document.createElement('div');
    this.overlay.className = 'wish-overlay';
    this.overlay.innerHTML = `
      <div class="wish-panel">
        <div class="wish-header">
          <h2>AI 许愿造物</h2>
          <button type="button" class="wish-close">ESC / Tab 关闭</button>
        </div>
        <p class="wish-desc">写下任何想为湖畔木屋添置的家具或灯饰，系统会为你生成专属建造蓝图与拾荒清单。</p>
        <form class="wish-form">
          <input class="wish-input" type="text" maxlength="40" placeholder="例如：暖光落地灯、靠窗木摇椅、复古小壁炉..." />
          <button class="wish-submit" type="submit">生成蓝图</button>
        </form>
        <div class="wish-presets">
          <button type="button" class="wish-preset">暖光落地灯</button>
          <button type="button" class="wish-preset">靠窗木摇椅</button>
          <button type="button" class="wish-preset">复古石砌小壁炉</button>
          <button type="button" class="wish-preset">湖景木书桌</button>
          <button type="button" class="wish-preset">松木暖被单人床</button>
        </div>
        <div class="wish-status"></div>
      </div>
    `;

    container.appendChild(this.overlay);

    this.input = this.overlay.querySelector('.wish-input') as HTMLInputElement;
    this.submitBtn = this.overlay.querySelector('.wish-submit') as HTMLButtonElement;
    this.statusEl = this.overlay.querySelector('.wish-status') as HTMLDivElement;

    const closeBtn = this.overlay.querySelector('.wish-close') as HTMLButtonElement;
    closeBtn.addEventListener('click', () => this.close());

    const form = this.overlay.querySelector('.wish-form') as HTMLFormElement;
    form.addEventListener('submit', (e) => {
      e.preventDefault();
      void this.handleSubmit();
    });

    this.overlay.querySelectorAll('.wish-preset').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.input.value = btn.textContent || '';
        this.input.focus();
      });
    });

    // Prevent clicks inside modal from propagating to canvas
    this.overlay.addEventListener('mousedown', (e) => e.stopPropagation());
    this.overlay.addEventListener('keydown', (e) => e.stopPropagation());
  }

  public open(): void {
    this.isOpen = true;
    this.overlay.classList.add('open');
    this.statusEl.textContent = '';
    this.statusEl.classList.remove('error');
    window.setTimeout(() => this.input.focus(), 20);
  }

  public close(): void {
    if (!this.isOpen) return;
    this.isOpen = false;
    this.overlay.classList.remove('open');
    this.input.blur();
    this.onCloseCallback();
  }

  private async handleSubmit(): Promise<void> {
    const text = this.input.value.trim();
    if (!text) {
      this.statusEl.textContent = '请先输入你想制作的家具或装饰名称。';
      this.statusEl.classList.add('error');
      return;
    }

    this.submitBtn.disabled = true;
    this.statusEl.classList.remove('error');
    this.statusEl.textContent = '正在构思蓝图与所需材料...';

    try {
      await this.onSubmitWish(text);
      this.input.value = '';
      this.close();
    } catch (err) {
      this.statusEl.classList.add('error');
      this.statusEl.textContent = `生成失败：${err instanceof Error ? err.message : '未知错误'}`;
    } finally {
      this.submitBtn.disabled = false;
    }
  }
}
