(() => {
  const REPO = "marcxvii/Lakeside-Cottage";
  const RELEASE_BASE = `https://github.com/${REPO}/releases/download/latest`;

  const ROUTES = {
    ghproxy: {
      label: "国内高速节点 1",
      wrap: (url) => `https://gh-proxy.org/${url}`,
    },
    hkproxy: {
      label: "香港高速节点",
      wrap: (url) => `https://hk.gh-proxy.org/${url}`,
    },
    ghfast: {
      label: "国内备用节点",
      wrap: (url) => `https://ghfast.top/${url}`,
    },
    github: {
      label: "GitHub 官方直连",
      wrap: (url) => url,
    },
  };

  let activeRoute = "ghproxy";
  let manifest = null;

  const els = {
    versionText: document.getElementById("versionText"),
    releaseDate: document.getElementById("releaseDate"),
    releaseNotes: document.getElementById("releaseNotes"),
    buildSha: document.getElementById("buildSha"),
    btnWin: document.getElementById("btnWin"),
    btnMac: document.getElementById("btnMac"),
    // 手机网页版入口已注释，保留 null 引用并做好空值保护，后续恢复时自动生效
    btnMobile: document.getElementById("btnMobile"),
    cardWin: document.getElementById("cardWin"),
    cardMac: document.getElementById("cardMac"),
    cardMobile: document.getElementById("cardMobile"),
    pillWin: document.getElementById("pillWin"),
    pillMac: document.getElementById("pillMac"),
    pillMobile: document.getElementById("pillMobile"),
    routeBtns: document.querySelectorAll(".route-btn"),
    copyMacCmd: document.getElementById("copyMacCmd"),
    macCmd: document.getElementById("macCmd"),
  };

  function detectOS() {
    const ua = (navigator.userAgent || "").toLowerCase();
    const plat = (navigator.platform || "").toLowerCase();
    if (/iphone|ipad|ipod|android|mobile/.test(ua) || (plat.includes("mac") && navigator.maxTouchPoints > 1)) return "mobile";
    if (ua.includes("mac") || plat.includes("mac")) return "mac";
    return "win";
  }

  function applyOSHighlight() {
    const os = detectOS();
    [els.cardWin, els.cardMac, els.cardMobile].forEach((c) => c && c.classList.remove("recommended"));
    [els.pillWin, els.pillMac, els.pillMobile].forEach((p) => { if (p) p.hidden = true; });
    [els.btnWin, els.btnMac, els.btnMobile].forEach((b) => b && b.classList.remove("primary"));

    // 手机网页版入口已暂停支持：移动端访问时不再推荐 Web 版，仅展示桌面客户端下载
    if (os === "mobile" && els.cardMobile) {
      els.cardMobile.classList.add("recommended");
      if (els.pillMobile) els.pillMobile.hidden = false;
      if (els.btnMobile) els.btnMobile.classList.add("primary");
    } else if (os === "mac") {
      els.cardMac.classList.add("recommended");
      els.pillMac.hidden = false;
      els.btnMac.classList.add("primary");
    } else {
      els.cardWin.classList.add("recommended");
      els.pillWin.hidden = false;
      els.btnWin.classList.add("primary");
    }
  }

  function updateDownloadLinks() {
    const route = ROUTES[activeRoute] || ROUTES.ghproxy;
    for (const [button, field] of [[els.btnWin, "winFile"], [els.btnMac, "macFile"]]) {
      if (manifest) {
        button.href = route.wrap(`${RELEASE_BASE}/${manifest[field]}`);
        button.removeAttribute("aria-disabled");
      } else {
        button.removeAttribute("href");
        button.setAttribute("aria-disabled", "true");
      }
    }
  }

  function renderManifest() {
    updateDownloadLinks();
    document.getElementById("winFile").textContent = manifest?.winFile || ".zip 安装包";
    document.getElementById("macFile").textContent = manifest?.macFile || ".dmg 安装包";
    if (!manifest) {
      els.versionText.textContent = "暂时无法确认最新版本，请刷新重试";
      els.releaseDate.textContent = "—";
      els.releaseNotes.textContent = "构建信息不可用，下载已暂停。";
      els.buildSha.textContent = "Commit: —";
      return;
    }
    const build = `v${manifest.version} · Build ${manifest.buildId}`;
    els.versionText.textContent = `最新测试版 ${build} · Godot ${manifest.engine} · 支持游戏内热更新`;
    els.releaseDate.textContent = `${build} · ${manifest.date}`;
    els.releaseNotes.textContent = manifest.notes;
    els.buildSha.textContent = `Commit: ${manifest.commit}`;
  }

  async function fetchLatestManifest() {
    try {
      // 线路只影响大文件下载，版本和说明始终来自本次官网部署。
      const res = await fetch(`./version.json?t=${Date.now()}`, { cache: "no-store", signal: AbortSignal.timeout(8000) });
      if (!res.ok) throw new Error("Manifest unavailable");
      const data = await res.json();
      const prefix = `LakesideCottage-v${data.version}-build${data.buildId}`;
      if (!/^\d+\.\d+\.\d+$/.test(data.version) || !/^\d+\.\d+$/.test(data.buildId) ||
          data.buildId.split(".")[0] !== String(data.buildNumber) || !data.notes?.trim() ||
          data.winFile !== `${prefix}-Windows.zip` || data.macFile !== `${prefix}-macOS.dmg`) {
        throw new Error("Inconsistent release");
      }
      manifest = data;
    } catch {
      manifest = null;
    }
    renderManifest();
  }

  for (const button of [els.btnWin, els.btnMac]) {
    button.addEventListener("click", async (event) => {
      event.preventDefault();
      if (!manifest) return;
      await fetchLatestManifest();
      if (manifest) window.location.assign(button.href);
    });
  }

  els.routeBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      activeRoute = btn.dataset.route || "ghproxy";
      els.routeBtns.forEach((b) => b.classList.toggle("active", b === btn));
      updateDownloadLinks();
    });
  });

  if (els.copyMacCmd && els.macCmd) {
    els.copyMacCmd.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(els.macCmd.textContent.trim());
        els.copyMacCmd.textContent = "已复制 ✓";
        setTimeout(() => {
          els.copyMacCmd.textContent = "复制";
        }, 2000);
      } catch (_err) {
        els.copyMacCmd.textContent = "请手动复制";
      }
    });
  }

  // Subtle ambient snowfall / starlight canvas
  function initSnow() {
    const canvas = document.getElementById("snowCanvas");
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    let w = 0;
    let h = 0;
    const flakes = Array.from({ length: 65 }, () => ({
      x: Math.random(),
      y: Math.random(),
      r: 0.9 + Math.random() * 1.9,
      vy: 0.00025 + Math.random() * 0.00055,
      vx: (Math.random() - 0.5) * 0.00022,
      a: 0.2 + Math.random() * 0.55,
    }));

    function resize() {
      w = canvas.width = window.innerWidth;
      h = canvas.height = window.innerHeight;
    }
    resize();
    window.addEventListener("resize", resize);

    function tick() {
      ctx.clearRect(0, 0, w, h);
      for (const f of flakes) {
        f.y += f.vy;
        f.x += f.vx;
        if (f.y > 1.02) {
          f.y = -0.02;
          f.x = Math.random();
        }
        if (f.x < 0) f.x = 1;
        if (f.x > 1) f.x = 0;
        ctx.beginPath();
        ctx.arc(f.x * w, f.y * h, f.r, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(235, 244, 255, ${f.a})`;
        ctx.fill();
      }
      requestAnimationFrame(tick);
    }
    requestAnimationFrame(tick);
  }

  applyOSHighlight();
  fetchLatestManifest();
  initSnow();
})();
