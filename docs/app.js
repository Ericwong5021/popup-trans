const demos = {
  translate: {
    label: "翻译",
    text: "上下文应该决定下一步操作，而不是让你再去翻找菜单。"
  },
  explain: {
    label: "解释",
    text: "这句话强调工具应该理解当前情境，并在需要时直接提供合适的操作。"
  },
  ask: {
    label: "问答",
    text: "它想减少应用切换，让用户保持思路连贯，并更快完成当前任务。"
  },
  polish: {
    label: "润色",
    text: "Let context surface the next action, so you never have to break focus to search through menus."
  }
};

const actions = [...document.querySelectorAll(".demo-action")];
const panel = document.querySelector(".result-panel");
const mode = document.querySelector(".result-mode");
const result = document.querySelector(".result-text");
const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
let activeIndex = 0;
let rotation;

const activate = (index) => {
  activeIndex = index;
  const action = actions[index];
  const demo = demos[action.dataset.action];
  actions.forEach((item, itemIndex) => item.classList.toggle("is-active", itemIndex === index));
  panel.classList.add("is-refreshing");
  window.setTimeout(() => {
    mode.textContent = `· ${demo.label}`;
    result.textContent = demo.text;
    panel.classList.remove("is-refreshing");
  }, reduceMotion ? 0 : 150);
};

const startRotation = () => {
  if (reduceMotion) return;
  window.clearInterval(rotation);
  rotation = window.setInterval(() => activate((activeIndex + 1) % actions.length), 3200);
};

actions.forEach((action, index) => {
  action.addEventListener("click", () => {
    activate(index);
    startRotation();
  });
});

const revealItems = document.querySelectorAll("[data-reveal]");
if (reduceMotion || !("IntersectionObserver" in window)) {
  revealItems.forEach((item) => item.classList.add("is-visible"));
} else {
  const observer = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return;
      entry.target.classList.add("is-visible");
      observer.unobserve(entry.target);
    });
  }, { threshold: 0.14 });
  revealItems.forEach((item) => observer.observe(item));
}

startRotation();
