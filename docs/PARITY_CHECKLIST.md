# LUMIN v0.3.0 Web 蓝图对齐清单

本清单核对原生 Flutter macOS 客户端与 Rust 后端 `lumin-core` 对原 Web 蓝图的 1:1 功能与视觉还原度，并记录实测验收证据。

## 模块对齐

| 模块 | Flutter 实现 | 后端接口与状态 | 验收 |
| --- | --- | --- | --- |
| 侧栏导航与计数 | `lib/widgets/sidebar.dart` | `GET /api/stats`、`GET /api/albums`、`GET /api/folders` | 已通过 |
| 悬浮顶栏与搜索筛选 | `lib/widgets/topbar.dart` | `GET /api/assets`、设备与云状态筛选、视图缩放切换 | 已通过 |
| 照片网格与时间轴 | `lib/views/photo_grid_view.dart` | 年/月/日视图、双指捏合缩放、单色双态圆圈多选、柔白轻遮罩、左上勾选/右下展开 | 已通过 |
| 批量操作栏与对比弹窗 | `lib/views/photo_grid_view.dart` | 收藏、相簿、移出、对比、日期、地点、设备、旋转、归档、隐藏、云端、导出、删除 | 已通过 |
| 三态删除 | `lib/views/photo_grid_view.dart`、`lib/state/app_state.dart` | 回收站、`local_only`、`cloud_only`、`both` | 已通过 |
| 看图灯箱与动态照片 | `lib/views/lightbox_view.dart` | 烟熏玻璃控制条、短按播停、长按偏好持久化、无左上 `LIVE` 标签 | 已通过 |
| 非破坏性修图 | `lib/views/studio_editor_view.dart` | `edit_params` 亮度/曝光/对比/高光/阴影/饱和/色温/锐度/滤镜/旋转/翻转/暗角 | 已通过 |
| 相簿与文件夹 | `lib/views/albums_view.dart` | 上方方框相簿 + 下方横滑文件夹 + 右上新建 | 已通过 |
| 精选回忆 | `lib/views/memories_view.dart` | `GET /api/memories` | 已通过 |
| 地点分布 | `lib/views/places_view.dart` | `GET /api/assets?has_gps=true` | 已通过 |
| 共享与好友 | `lib/views/sharing_view.dart` | `GET/POST/DELETE /api/friends`、备注与移除、四层分享面板、无禁用词 | 已通过 |
| 云端管理 | `lib/views/cloud_view.dart` | 连接、断开、备份、释空、召回 | 已通过 |
| 工具箱 | `lib/views/tools_views.dart` | 同步、重复清理、大件、信息、人物、归档、生物识别锁定隐藏、回收站 | 已通过 |
| 设置与主题 | `lib/views/settings_modal.dart`、`lib/theme/lumin_theme.dart` | 浅色/深色/跟随系统、统一玻璃材质 token | 已通过 |
| 原生桥接 | `lib/services/native_bridge.dart` | 访达定位、文件/文件夹选择、生物识别验证、后端守护进程 | 已通过 |
| 离线网络层 | `lib/services/lumin_api.dart` | 纯 `dart:io` `HttpClient`，无额外外部 pub 依赖 | 已通过 |

## 验收证据

### Gate 1 静态与文案审计

- `flutter analyze`：`No issues found!`（已将 `cacheExtent` 替换为 `ScrollCacheExtent.pixels(1400)`）。
- `cargo test`：`3 passed; 0 failed`（`v03_flags_friends_memories_and_stats`、`multi_scope_delete_transitions`、`db_crud_and_full_select_all_ids`）。
- 禁用词检查：`grep -rn "群享" apps/lumin_flutter/lib/` 为空。
- 括号解释文案检查：`grep -rn "（" apps/lumin_flutter/lib/` 为空；中文字符串内 ASCII 括号正则仅命中 `${formatBytes(...)}` 插值。
- 依赖检查：`git diff apps/lumin_flutter/pubspec.yaml` 为空，未引入新增外部依赖。

### Gate 2 打包与后端实测

- `platforms/macos/build-macos.sh` 退出码 `0`，生成 `lumin_flutter.app`（45.2MB）并安装至 `~/Applications/流明.app` 与 `~/Desktop/流明.app`。
- `GET http://127.0.0.1:2290/api/health`：`{"service":"lumin","status":"ok","version":"0.3.0"}`。
- `GET http://127.0.0.1:2290/api/stats`：`local_asset_count: 6496`、`video_count: 337`、`duplicate_count: 103`、`local_total_bytes: 4902072317`。
- `GET /api/duplicates`、`/api/memories`、`/api/friends`、`/api/albums`、`/api/folders` 均返回 HTTP 200 合法 JSON。

### Gate 3 实机截图目检

- 清理旧版 `LuminDesktop` 进程后启动新版 `/Users/a0000/Applications/流明.app/Contents/MacOS/lumin_flutter`。
- 首次目检发现侧边栏展开时顶栏左侧多出重复的「边栏」按钮；已修改 `lib/widgets/topbar.dart` 仅在折叠态显示顶栏「边栏」按钮，并使「图库」标题与日期行左对齐。
- 复核通过：`flutter analyze` 0 issues，重新打包安装并复拍全尺寸窗口截图，确认 6,496 张本地素材正常加载、玻璃层级通透、对齐利落、文案极简。
