const icons = {
  home: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3.6 10.5 12 3.6l8.4 6.9v8.2a1.7 1.7 0 0 1-1.7 1.7h-4.1v-5.9H9.4v5.9H5.3a1.7 1.7 0 0 1-1.7-1.7v-8.2Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/></svg>',
  barcode: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M4 5v14M8 5v14M12 5v14M17 5v14M20 5v14" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><path d="M6 5v14M14.5 5v14" stroke="currentColor" stroke-width=".9" stroke-linecap="round"/></svg>',
  arrow: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M5 12h13M13 6l6 6-6 6" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  send: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="m4 12 15-7-4.4 14-3.1-5.8L4 12Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/><path d="m11.5 13.2 7.1-8" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>',
  back: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M15 5 8 12l7 7" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  spark: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 3l1.8 5 5.2 1.9-5.2 1.9L12 17l-1.8-5.2L5 9.9 10.2 8 12 3Z" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/></svg>'
  ,
  search: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.6" stroke="currentColor" stroke-width="2.2"/><path d="m16 16 4.4 4.4" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/></svg>',
  chevron: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="m9 5 7 7-7 7" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>'
};

const goals = ["Похудение", "Набор массы", "Здоровое питание", "Диабетическое питание"];

const products = [
  {
    id: "activia",
    name: "Activia натуральный йогурт",
    image: "yogurt",
    photo: "product/activia.jpg",
    category: "Йогурт",
    score: 82,
    calories: 73,
    protein: 4.5,
    fat: 2.9,
    carbs: 8.2,
    ingredients: ["молоко", "сливки", "закваска", "бифидобактерии", "сахар", "клубничное пюре"],
    pros: ["Есть белок и кальций", "Поддерживает микрофлору", "Умеренная калорийность"],
    cons: ["Есть добавленный сахар", "Не подходит при непереносимости лактозы"],
    explanation: "Этот йогурт выглядит хорошим повседневным вариантом: белок и живые культуры помогают сытости, но из-за сахара лучше брать его как десерт, а не как основной источник белка.",
    recommendation: "Выбирай натуральную версию без сахара и добавляй ягоды самостоятельно.",
    betterAlternative: "Греческий йогурт без сахара"
  },
  {
    id: "lays",
    name: "Lay's Сметана и зелень",
    image: "chips",
    photo: "product/lays.png",
    category: "Снеки",
    score: 45,
    calories: 510,
    protein: 6.3,
    fat: 31,
    carbs: 53,
    ingredients: ["картофель", "растительное масло", "соль", "ароматизатор", "усилитель вкуса"],
    pros: ["Быстрый перекус", "Понятный основной ингредиент"],
    cons: ["Много жира", "Высокая калорийность", "Много соли"],
    explanation: "Это продукт для редкого удовольствия. Он быстро добавляет калории, соль и жиры, но почти не дает длительной сытости.",
    recommendation: "Для похудения лучше заменить на запеченный нут, овощные палочки или попкорн без масла.",
    betterAlternative: "Запеченный нут с паприкой"
  },
  {
    id: "bombbar",
    name: "Bombbar",
    image: "bar",
    category: "Протеиновый батончик",
    score: 78,
    calories: 154,
    protein: 20,
    fat: 6.5,
    carbs: 5.8,
    ingredients: ["молочный белок", "изомальтоолигосахарид", "какао", "арахис", "подсластитель"],
    pros: ["Много белка", "Низкий сахар", "Удобно после тренировки"],
    cons: ["Есть подсластители", "Может вызывать дискомфорт ЖКТ"],
    explanation: "Хороший вариант, когда нужен белок в дороге. Для ежедневного питания лучше чередовать с обычной едой: творогом, яйцами или рыбой.",
    recommendation: "Используй как запасной перекус, а не замену полноценного приема пищи.",
    betterAlternative: "Творог 5% с ягодами"
  },
  {
    id: "uvelka",
    name: "Увелка",
    image: "grain",
    category: "Крупа",
    score: 91,
    calories: 335,
    protein: 12.6,
    fat: 2.6,
    carbs: 68,
    ingredients: ["гречневая крупа ядрица"],
    pros: ["Цельный продукт", "Много сложных углеводов", "Хорошая сытость"],
    cons: ["Нужно контролировать порцию"],
    explanation: "Гречка — сильный базовый продукт для здорового рациона. Она дает энергию, клетчатку и хорошо сочетается с белком и овощами.",
    recommendation: "Собери тарелку: гречка, курица или рыба, овощи и немного масла.",
    betterAlternative: "Киноа с овощами"
  },
  {
    id: "coca-zero",
    name: "Coca-Cola Zero",
    image: "drink",
    category: "Напиток",
    score: 58,
    calories: 1,
    protein: 0,
    fat: 0,
    carbs: 0,
    ingredients: ["вода", "краситель", "кислоты", "подсластители", "кофеин", "ароматизаторы"],
    pros: ["Почти нет калорий", "Нет сахара"],
    cons: ["Кислотность", "Кофеин", "Не заменяет воду"],
    explanation: "По калориям напиток не мешает похудению, но он не делает рацион полезнее. Лучше пить иногда и не заменять им воду.",
    recommendation: "Основной напиток — вода, чай или минералка без сахара.",
    betterAlternative: "Газированная вода с лаймом"
  },
  {
    id: "oat-milk",
    name: "Nemoloko Oat",
    image: "milk",
    category: "Растительный напиток",
    score: 74,
    calories: 60,
    protein: 1,
    fat: 1.5,
    carbs: 10,
    ingredients: ["вода", "овес", "растительное масло", "соль", "кальций"],
    pros: ["Без лактозы", "Мягкий вкус", "Есть кальций"],
    cons: ["Мало белка", "Больше углеводов, чем в молоке"],
    explanation: "Подходит, если ты не пьешь молоко. Но по белку это скорее напиток для вкуса, а не полноценная замена молочным продуктам.",
    recommendation: "Для белка добавь творог, яйца, рыбу или бобовые отдельно.",
    betterAlternative: "Соевый напиток без сахара"
  },
  {
    id: "tuna",
    name: "Fortuna Tuna",
    image: "can",
    category: "Рыба",
    score: 88,
    calories: 116,
    protein: 25,
    fat: 1.2,
    carbs: 0,
    ingredients: ["тунец", "вода", "соль"],
    pros: ["Очень много белка", "Мало жира", "Без сахара"],
    cons: ["Есть соль", "Не стоит есть слишком часто"],
    explanation: "Отличный белковый продукт для салата или боула. Хорошо подходит для похудения и набора белка без лишних калорий.",
    recommendation: "Сочетай с овощами, крупой и оливковым маслом.",
    betterAlternative: "Лосось на пару"
  },
  {
    id: "snickers",
    name: "Snickers",
    image: "candy",
    category: "Шоколадный батончик",
    score: 39,
    calories: 488,
    protein: 8.6,
    fat: 24,
    carbs: 60,
    ingredients: ["сахар", "арахис", "глюкозный сироп", "какао", "пальмовое масло", "соль"],
    pros: ["Есть арахис", "Быстро дает энергию"],
    cons: ["Много сахара", "Высокая калорийность", "Мало пользы на порцию"],
    explanation: "Это сладость, а не перекус для здоровья. Он быстро поднимает калории и сахар, поэтому лучше оставлять его для редких случаев.",
    recommendation: "Если хочется сладкого, возьми фрукт и йогурт или темный шоколад 20-30 г.",
    betterAlternative: "Яблоко с арахисовой пастой"
  },
  {
    id: "eggs",
    name: "Яйца С1",
    image: "eggs",
    category: "Белковый продукт",
    score: 89,
    calories: 157,
    protein: 12.7,
    fat: 10.9,
    carbs: 0.7,
    ingredients: ["куриные яйца"],
    pros: ["Полноценный белок", "Хорошая сытость", "Много микронутриентов"],
    cons: ["Есть жиры", "Нужна термообработка"],
    explanation: "Яйца — простой и полезный продукт. Они хорошо насыщают и помогают добрать белок, особенно на завтраке.",
    recommendation: "Сочетай с овощами и цельнозерновым хлебом.",
    betterAlternative: "Омлет с овощами"
  },
  {
    id: "cottage",
    name: "Творог 5%",
    image: "cottage",
    photo: "product/tvorog5.webp",
    category: "Молочный продукт",
    score: 86,
    calories: 121,
    protein: 17,
    fat: 5,
    carbs: 2,
    ingredients: ["молоко", "закваска"],
    pros: ["Много белка", "Мало углеводов", "Хорошо насыщает"],
    cons: ["Не подходит при непереносимости лактозы"],
    explanation: "Творог хорошо подходит для похудения и здорового питания: много белка, умеренно калорий и минимум сахара.",
    recommendation: "Добавь ягоды, корицу или орехи вместо сладкого топпинга.",
    betterAlternative: "Скир без сахара"
  }
];

let state = {
  screen: "home",
  currentProductId: null,
  scanning: false,
  historyFilter: "all",
  answer: "",
  showGoalMenu: false,
  showAlternative: false
};

const app = document.querySelector("#app");

function init() {
  hydrateDefaults();
  injectIcons();
  bindTabs();
  render();
}

function hydrateDefaults() {
  if (!localStorage.getItem("freshlife_goal")) {
    localStorage.setItem("freshlife_goal", "Похудение");
  }
  if (!localStorage.getItem("freshlife_history")) {
    const seed = [
      historyRecord("activia", "12 мин назад"),
      historyRecord("lays", "34 мин назад"),
      historyRecord("cottage", "Сегодня")
    ];
    localStorage.setItem("freshlife_history", JSON.stringify(seed));
  }
  prunePhotoLessHistory();
}

function historyRecord(productId, timeLabel) {
  return {
    productId,
    timeLabel,
    scannedAt: Date.now() - Math.floor(Math.random() * 900000)
  };
}

function injectIcons() {
  document.querySelectorAll("[data-icon]").forEach((node) => {
    node.innerHTML = icons[node.dataset.icon] || "";
  });
}

function bindTabs() {
  document.querySelectorAll(".tab").forEach((button) => {
    button.addEventListener("click", () => {
      navigate(button.dataset.screen);
    });
  });
}

function navigate(screen, payload = {}) {
  state = {
    ...state,
    screen,
    scanning: false,
    showGoalMenu: false,
    showAlternative: false,
    ...payload
  };
  updateTabs(screen === "scanner" ? "scanner" : "home");
  render();
}

function updateTabs(active) {
  document.querySelectorAll(".tab").forEach((button) => {
    button.classList.toggle("active", button.dataset.screen === active);
  });
}

function getGoal() {
  return localStorage.getItem("freshlife_goal") || "Похудение";
}

function getHistory() {
  try {
    return JSON.parse(localStorage.getItem("freshlife_history")) || [];
  } catch {
    return [];
  }
}

function saveHistory(records) {
  localStorage.setItem("freshlife_history", JSON.stringify(records));
}

function prunePhotoLessHistory() {
  const onlyWithPhotos = getHistory().filter((record) => productById(record.productId).photo);
  saveHistory(onlyWithPhotos);
}

function productById(id) {
  return products.find((product) => product.id === id) || products[0];
}

function addScan(productId) {
  const product = productById(productId);
  if (!product.photo) return;
  const records = getHistory().filter((item) => item.productId !== product.id);
  records.unshift(historyRecord(product.id, "Только что"));
  saveHistory(records.slice(0, 24));
}

function render() {
  const views = {
    home: renderHome,
    scanner: renderScanner,
    product: renderProduct,
    history: renderHistory
  };
  app.innerHTML = views[state.screen]();
  attachViewHandlers();
  injectIcons();
}

function renderHome() {
  const recent = getHistory().slice(0, 4);
  const goal = getGoal();
  return `
    <section class="view">
      <div class="top-row">
        <div>
          <h1 class="home-title">Привет, Айдар!</h1>
          <p class="home-subtitle">Давай разберём, что в твоём продукте</p>
        </div>
        <div class="goal-wrap">
          <button class="goal-button" type="button" data-action="toggle-goal">Цель: ${goal}</button>
          ${state.showGoalMenu ? `
            <div class="goal-menu" role="menu">
              ${goals.map((item) => `<button type="button" class="${item === goal ? "active" : ""}" data-goal="${item}">${item}</button>`).join("")}
            </div>
          ` : ""}
        </div>
      </div>

      <article class="ai-card">
        <h2>Спроси что угодно о продуктах</h2>
        <p class="muted">AI-ассистент подскажет, что выбрать</p>
        <img class="assistant-bot-img" src="imagesreferens/airobo-robot.png" alt="AI-помощник FreshLife">
        <form class="ask-form" data-action="ask">
          <span class="input-search">${icons.search}</span>
          <input type="text" inputmode="text" aria-label="Вопрос AI-ассистенту" placeholder="Можно ли это на диете?">
          <button class="send-btn" type="submit" aria-label="Отправить вопрос">${icons.send}</button>
        </form>
        ${state.answer ? `<div class="ai-answer">${state.answer}</div>` : ""}
      </article>

      <button class="scan-card" type="button" data-action="open-scanner">
        <span class="icon-tile">${icons.barcode}</span>
        <span class="copy">
          <h3>Сканировать продукт</h3>
          <span class="muted">Наведи камеру на штрихкод</span>
        </span>
          <span class="round-btn">${icons.chevron}</span>
      </button>

      <div class="section-title">
        <h3>Недавние сканирования</h3>
        <button class="glass-button" type="button" data-action="history">История</button>
      </div>
      <div class="recent-list">
        ${recent.length ? recent.map(renderProductRow).join("") : `<div class="empty-state">Пока нет сканирований. Начни со сканера.</div>`}
      </div>
    </section>
  `;
}

function renderScanner() {
  return `
    <section class="view">
      <div class="header-line scanner-title">
        <div>
          <p class="eyebrow">FreshLife Scanner</p>
          <h1>Наведи камеру на штрихкод</h1>
        </div>
        <button class="glass-button" type="button" data-action="history">История</button>
      </div>
      <div class="camera-card">
        <div class="camera-feed">
          <div class="barcode-ghost">${icons.barcode}</div>
          <div class="scan-frame">
            <div class="scan-line"></div>
          </div>
        </div>
      </div>
      <button class="scan-main-button" type="button" data-action="scan" ${state.scanning ? "disabled" : ""}>
        ${state.scanning ? `<span class="spinner"></span><span>AI анализирует продукт</span>` : `${icons.spark}<span>Сканировать</span>`}
      </button>
      ${state.scanning ? `<div class="loading-panel"><span class="spinner"></span><span>Сверяем состав, КБЖУ и рейтинг...</span></div>` : ""}
    </section>
  `;
}

function renderProduct() {
  const product = productById(state.currentProductId);
  const scoreClass = product.score >= 75 ? "good" : product.score >= 55 ? "mid" : "bad";
  const color = scoreClass === "good" ? "#8ed842" : scoreClass === "mid" ? "#f3b233" : "#ff746b";
  const deg = Math.round(product.score * 3.6);
  const alternative = findAlternative(product);
  return `
    <section class="view">
      <div class="header-line">
        <button class="back-btn" type="button" data-action="back">${icons.back}</button>
        <button class="glass-button" type="button" data-action="open-scanner">Сканер</button>
      </div>
      <article class="product-hero">
        <p class="eyebrow">${product.category}</p>
        <h1>${product.name}</h1>
        <div class="product-summary">
          <div class="product-photo">${productVisual(product)}</div>
          <div class="score-ring" style="--score-color: ${color}; --score-deg: ${deg}deg">
            <div><strong>${product.score}</strong><span>из 100</span></div>
          </div>
        </div>
      </article>

      <section class="glass-card">
        <h3>КБЖУ</h3>
        <div class="metrics-grid">
          ${metric("Калории", `${product.calories} ккал`)}
          ${metric("Белки", `${product.protein} г`)}
          ${metric("Жиры", `${product.fat} г`)}
          ${metric("Углеводы", `${product.carbs} г`)}
        </div>
      </section>

      <section class="glass-card">
        <h3>Состав</h3>
        <div class="chip-list">${product.ingredients.map((item) => `<span class="chip">${item}</span>`).join("")}</div>
      </section>

      <section class="glass-card">
        <h3>Плюсы</h3>
        <div class="bullet-list">${product.pros.map((item) => `<div class="bullet">${item}</div>`).join("")}</div>
      </section>

      <section class="glass-card">
        <h3>Минусы</h3>
        <div class="bullet-list">${product.cons.map((item) => `<div class="bullet warn">${item}</div>`).join("")}</div>
      </section>

      <section class="glass-card">
        <h3>AI-анализ</h3>
        <p class="muted" style="margin-top:10px">${product.explanation}</p>
        <p class="muted" style="margin-top:10px"><strong>Рекомендация:</strong> ${product.recommendation}</p>
      </section>

      <section class="glass-card">
        <h3>Более полезный аналог</h3>
        <button class="primary-action" type="button" data-action="alternative">Найти аналог</button>
        <div class="alternative ${state.showAlternative ? "visible" : ""}">
          <div class="product-img">${productVisual(alternative)}</div>
          <div>
            <h3>${product.betterAlternative}</h3>
            <p class="muted">${alternative.category}</p>
          </div>
          <span class="rating-pill ${ratingClass(alternative.score)}">${alternative.score}</span>
        </div>
      </section>
    </section>
  `;
}

function renderHistory() {
  const filters = [
    ["all", "Все"],
    ["good", "Хорошие"],
    ["mid", "Средние"],
    ["bad", "Плохие"]
  ];
  const rows = getHistory().filter((record) => {
    if (state.historyFilter === "all") return true;
    return ratingClass(productById(record.productId).score) === state.historyFilter;
  });
  return `
    <section class="view">
      <div class="header-line">
        <div>
          <p class="eyebrow">История</p>
          <h1>Все сканирования</h1>
        </div>
        <button class="back-btn" type="button" data-action="back">${icons.back}</button>
      </div>
      <div class="filters">
        ${filters.map(([id, label]) => `<button class="filter ${state.historyFilter === id ? "active" : ""}" type="button" data-filter="${id}">${label}</button>`).join("")}
      </div>
      <div class="history-list">
        ${rows.length ? rows.map(renderProductRow).join("") : `<div class="empty-state">В этом фильтре пока нет продуктов.</div>`}
      </div>
    </section>
  `;
}

function renderProductRow(record) {
  const product = productById(record.productId);
  return `
    <button class="recent-item history-item" type="button" data-product="${product.id}">
      <span class="product-img">${productVisual(product)}</span>
      <span>
        <h3>${product.name}</h3>
        <span class="muted">${product.category} · ${record.timeLabel}</span>
      </span>
      <span class="rating-pill ${ratingClass(product.score)}">${product.score}</span>
    </button>
  `;
}

function metric(label, value) {
  return `<div class="metric"><span>${label}</span><strong>${value}</strong></div>`;
}

function ratingClass(score) {
  if (score >= 75) return "good";
  if (score >= 55) return "mid";
  return "bad";
}

function findAlternative(product) {
  if (product.score < 60) return products.find((item) => item.score > 84) || products[0];
  return products.find((item) => item.name !== product.name && item.score >= product.score) || products.find((item) => item.name !== product.name) || product;
}

function productVisual(product) {
  if (product.photo) {
    return `<img src="${product.photo}" alt="${product.name}" loading="lazy">`;
  }
  return productSvg(product);
}

function attachViewHandlers() {
  app.querySelectorAll("[data-action]").forEach((node) => {
    const action = node.dataset.action;
    if (action === "toggle-goal") node.addEventListener("click", toggleGoal);
    if (action === "open-scanner") node.addEventListener("click", () => navigate("scanner"));
    if (action === "history") node.addEventListener("click", () => navigate("history"));
    if (action === "back") node.addEventListener("click", () => navigate("home"));
    if (action === "scan") node.addEventListener("click", scanProduct);
    if (action === "alternative") node.addEventListener("click", () => {
      state.showAlternative = true;
      render();
    });
  });

  app.querySelectorAll("[data-goal]").forEach((button) => {
    button.addEventListener("click", () => {
      localStorage.setItem("freshlife_goal", button.dataset.goal);
      state.showGoalMenu = false;
      render();
    });
  });

  app.querySelectorAll("[data-product]").forEach((button) => {
    button.addEventListener("click", () => navigate("product", { currentProductId: button.dataset.product }));
  });

  app.querySelectorAll("[data-filter]").forEach((button) => {
    button.addEventListener("click", () => {
      state.historyFilter = button.dataset.filter;
      render();
    });
  });

  const form = app.querySelector("[data-action='ask']");
  if (form) {
    form.addEventListener("submit", (event) => {
      event.preventDefault();
      const input = form.querySelector("input");
      state.answer = aiAnswer(input.value);
      input.value = "";
      render();
    });
  }
}

function toggleGoal() {
  state.showGoalMenu = !state.showGoalMenu;
  render();
}

function scanProduct() {
  state.scanning = true;
  render();
  window.setTimeout(() => {
    const scannableProducts = products.filter((product) => product.photo);
    const product = scannableProducts[Math.floor(Math.random() * scannableProducts.length)];
    addScan(product.id);
    navigate("product", { currentProductId: product.id, scanning: false });
  }, 1000);
}

function aiAnswer(question) {
  const text = question.toLowerCase();
  if (text.includes("сах") || text.includes("слад")) return "В составе слишком много сахара. Для ежедневного рациона лучше выбрать продукт без добавленного сахара.";
  if (text.includes("диет") || text.includes("похуд")) return "Да, продукт может подойти для похудения, если в порции достаточно белка и нет избытка сахара или масла.";
  if (text.includes("альтернатив")) return "Лучше выбрать альтернативу с коротким составом, высоким белком и клетчаткой.";
  const answers = [
    "Да, этот продукт подходит для похудения, если держать порцию под контролем.",
    "В составе слишком много сахара. Лучше сравнить с вариантом без сиропов.",
    "Лучше выбрать альтернативу с большим количеством белка и меньшей калорийностью."
  ];
  return answers[Math.floor(Math.random() * answers.length)];
}

function productSvg(product) {
  const palette = {
    yogurt: ["#f7fbff", "#d84278", "#f8b8cf"],
    chips: ["#ffe28a", "#e74032", "#fff2b8"],
    bar: ["#2c2025", "#c8f56a", "#ffffff"],
    grain: ["#efe2c5", "#8b6b37", "#ffffff"],
    drink: ["#151515", "#e43d35", "#ffffff"],
    milk: ["#edf7ff", "#9bc7dd", "#ffffff"],
    can: ["#d8e4ee", "#58a7c4", "#ffffff"],
    candy: ["#7b3f20", "#f6d16f", "#ffffff"],
    eggs: ["#f2ead8", "#d6b984", "#ffffff"],
    cottage: ["#f7fbff", "#8ed842", "#ffffff"]
  };
  const [a, b, c] = palette[product.image] || palette.yogurt;
  return `
    <svg viewBox="0 0 120 120" fill="none" aria-label="${product.name}">
      <rect x="24" y="18" width="72" height="84" rx="22" fill="${a}" stroke="rgba(16,17,19,.12)" stroke-width="2"/>
      <path d="M32 38c15-9 41-9 56 0v32c-16 10-41 10-56 0V38Z" fill="${b}"/>
      <rect x="40" y="50" width="40" height="22" rx="8" fill="${c}" opacity=".92"/>
      <path d="M42 86h36" stroke="rgba(16,17,19,.24)" stroke-width="5" stroke-linecap="round"/>
      <circle cx="78" cy="31" r="8" fill="${c}" opacity=".75"/>
    </svg>
  `;
}

init();
