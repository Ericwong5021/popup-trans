<div align="center">
  <br>
  <h1>smart-popup</h1>
  <p><strong>让选中的文字，直接变成下一步。</strong></p>
  <p>一款可自定义的 macOS 浮窗工具。翻译、解释、问答已经准备好，你也可以把自己的提示词放进来。</p>
  <p><sub>macOS 14+ · 原生 SwiftUI · 自备 API</sub></p>
</div>

<p align="center">
  <img src="docs/smart-popup-hero.svg" alt="smart-popup 在选中文字旁显示可自定义功能栏" width="100%">
</p>

## 文字选中之后，就在原地完成

阅读邮件时碰到一句英文，文档里有个陌生概念，或者想针对一段内容继续追问。选中文字，smart-popup 会出现在光标附近。选一个动作，结果仍然留在原来的视线里，不用来回切换应用。

结果浮窗支持复制、重试和展开阅读。处理完继续做手上的事，smart-popup 会安静地回到菜单栏。

## 三个常用动作，打开就有

### 翻译，语言判断交给它

smart-popup 会自动识别原文语言。原文与目标语言不同时，翻译成目标语言；原文已经是目标语言时，自动切换到备用语言。

### 解释，读懂概念和上下文

选中术语、句子或一整段内容，直接查看概念、语义和上下文。结果会按照内容调整详略，重要事实仍然保留。

### 问答，沿着选中的内容继续问

点一下问答，输入真正想问的问题。选中的文字会成为回答的上下文，信息不够时，结果会说明还缺什么。

## 你的提示词，也能成为一个按钮

给功能起个名字，选一个图标，写下平时常用的提示词。下次选中文字时，它会和翻译、解释、问答一起出现。

润色、摘要、改写、提取行动项，都可以按自己的习惯设置。自定义功能支持编辑、排序、显示和隐藏，最多可以添加 8 个。

## 随时出现，也随时安静

- 选中文字，功能栏自动出现在光标附近
- 功能栏出现后按 `Option`，直接翻译
- 连续按两次 `⌘C`，翻译刚刚复制的内容
- 按 `⌘⌥T`，随时翻译当前选中的文字
- 从 macOS 右键菜单的「服务」中调用 smart-popup

弹出延迟可以在设置中调整，自动功能栏和双击 `⌘C` 也能分别关闭。smart-popup 不显示 Dock 图标，只在菜单栏留一个入口。

## 用自己的模型

smart-popup 支持兼容 OpenAI Chat Completions API 的服务。API 地址、模型 ID、目标语言和备用语言都可以在设置中更改。

API Key 默认保存在 `~/.smart-popup/setting.json`，文件权限为 `0600`。也可以通过 `SMARTPOPUP_API_KEY` 环境变量提供。选中文字和提问内容会发送到你配置的 API 服务，请按对应服务的隐私政策处理敏感内容。

## 开始使用

```bash
git clone https://github.com/Ericwong5021/smart-popup.git
cd smart-popup
./scripts/build-app.sh
open .build/smart-popup.app
```

脚本会在 `.build/smart-popup.app` 生成一个本地签名应用。第一次启动时，填好 API 配置，并按提示开启 macOS 辅助功能权限，即可在其他应用中读取选中文字。

<div align="center">
  <sub>MIT License · © 2026 smart-popup contributors</sub>
</div>
