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
    text: "Let context surface the next action, so you can stay focused instead of searching through menus."
  }
};

const actions = [...document.querySelectorAll(".demo-action")];
const panel = document.querySelector(".demo-result");
const mode = document.querySelector(".result-mode");
const result = document.querySelector(".result-text");
const popover = document.querySelector(".live-popover");
const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
let activeIndex = 0;
let rotation;

const activate = (index) => {
  activeIndex = index;
  const action = actions[index];
  const demo = demos[action.dataset.action];
  actions.forEach((item, itemIndex) => {
    const isActive = itemIndex === index;
    item.classList.toggle("is-active", isActive);
    item.setAttribute("aria-pressed", String(isActive));
  });
  panel.classList.add("is-refreshing");
  window.setTimeout(() => {
    mode.textContent = `· ${demo.label}`;
    result.textContent = demo.text;
    panel.classList.remove("is-refreshing");
  }, reduceMotion ? 0 : 150);
};

const stopRotation = () => window.clearInterval(rotation);

const startRotation = () => {
  if (reduceMotion || document.hidden) return;
  stopRotation();
  rotation = window.setInterval(() => activate((activeIndex + 1) % actions.length), 3400);
};

actions.forEach((action, index) => {
  action.addEventListener("click", () => {
    activate(index);
    startRotation();
  });
});

popover.addEventListener("mouseenter", stopRotation);
popover.addEventListener("mouseleave", startRotation);
popover.addEventListener("focusin", stopRotation);
popover.addEventListener("focusout", startRotation);

document.addEventListener("visibilitychange", () => {
  if (document.hidden) stopRotation();
  else startRotation();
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
  }, { threshold: 0.12 });
  revealItems.forEach((item) => observer.observe(item));
}

startRotation();
