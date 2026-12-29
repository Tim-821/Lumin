---
brand: "流明 LUMIN"
style-personality: "Apple Photos macOS Sequoia / Tahoe Liquid Glass — restrained, minimal, content-first"
spacing:
  unit: 4
  xs: 4
  sm: 8
  md: 12
  lg: 16
  xl: 20
  xxl: 24
  page-x-desktop: 20
  page-x-mobile: 12
  grid-gap-desktop: 8
  grid-gap-mobile: 4
  topbar-height: 60
  sidebar-width: 226
radii:
  sm: 8
  tile: 10
  control: 10
  card: 16
  sidebar: 18
  pill: 999
typography:
  page-title: { size: 15, weight: 600, tracking: -0.2 }
  section-title: { size: 16, weight: 600, tracking: -0.2 }
  nav-item: { size: 13, weight: 500 }
  body: { size: 13, weight: 400 }
  caption: { size: 11, weight: 500 }
colors:
  accent-light: "#007AFF"
  accent-dark: "#3B9EFF"
  canvas-light: "#FFFFFF"
  canvas-dark: "#1B1B1D"
  card-light: "#F5F5F7"
  card-dark: "#252528"
  danger-light: "#FF3B30"
  danger-dark: "#FF453A"
---

# 流明 LUMIN 统一设计规范

所有前端页面、弹层、移动端适配与自检必须严格引用本文件与 `lib/theme/lumin_theme.dart` 中的 `LuminColors` / `LuminSpace` / `LuminRadius`。

## 1. 间距与对齐铁律（4px 网格）
- **全局水平边距统一**：桌面端一律使用 `LuminSpace.pageX`（`20px`），窄屏手机（`< 600px`）使用 `12px`，严禁在不同页面混用 `16` / `24` / `28`。
- **顶栏净空统一**：所有内容页顶部内边距一律使用 `LuminSpace.pageTop(context)`（`statusBarTop + topbarHeight + 12`），绝不出现内容或标题钻入悬浮顶栏之下。
- **网格间距统一**：桌面端网格间距 `8px`，窄屏手机 `4px`。

## 2. 单一标题与零冗余控件
- **顶栏唯一主标题**：`图库`、`精选`、`收藏`、`人物`、`地点`、`共享`、`云端`、`相簿`、`重复` 等主标题由悬浮顶栏统一呈现；正文区域**严禁**紧贴顶栏重复渲染同一个大号标题（仅允许不同语义的分区小标题，如 `好友`、`群组`、`文件夹`）。
- **单一视图切换条**：每个视图同一维度只保留**一条**玻璃分段胶囊（例如「地点」页仅保留居中的 `[地图 | 卫星 | 网格]` 一条胶囊，绝不并排堆叠两条切换条）。
- **零重复图标**：侧栏展开时仅保留侧栏右上角一个折叠图标；折叠后才在顶栏左侧补出展开图标。

## 3. 圆角与玻璃层级
- **外圆角 / 内圆角律**：外层容器圆角 `card`（`16px`）或 `sidebar`（`18px`），内部控件圆角不超过 `control`（`10px`）或 `sm`（`8px`）。
- **材质克制**：悬浮控件统一使用 `GlassSurface`；深色看图背景统一使用烟熏玻璃（`smoked: true`）。

## 4. 侧栏底栏（Obsidian 风格对齐 Web 蓝图）
- 底栏账号切换条**透明无笨重灰卡片底**，仅在悬停时轻柔显露 `hoverBg`。
- 左侧 `24×24` 圆形头像（蓝紫渐变 `#007AFF → #5856D6` 或真实头像）+ 单行用户名（`13px w500`，不加副标题行）+ 右侧轻量上下箭头 `unfold_more_rounded`。
- 右侧紧贴 `34×34` 设置齿轮按钮，垂直基线严格居中对齐。

## 5. 地图规范（国内可达）
- 瓦片源对齐原 Web 蓝图，使用高德地图（`webrd0{1-4}.is.autonavi.com` 标准矢量、`webst0{1-4}.is.autonavi.com` 卫星底图 + 中文标注层），默认进入「卫星」混合图。
- 顶部居中悬浮唯一分段胶囊 `[地图 | 卫星 | 网格]`；缩放与居中按钮置于右下角，避免与顶栏搜索按钮挤压或重叠。

## 6. 极简文案与交互红线
- 导航、按钮、标签优先 2 字中文，严禁括号解释与长段说明小字，严禁出现「群享」。
- 多选圆圈仅 2 态（空圆 / 单色打勾），选中遮罩使用柔白轻遮罩，绝不使用刺眼蓝框。
- 动态照片左上角绝不放 `LIVE` 标签。
