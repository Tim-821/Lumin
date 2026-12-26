# 流明 · LUMIN

**Local-first, Rust-powered cross-platform photo gallery with pluggable cloud sync.**  
**本地优先、Rust 驱动、极致克制审美的跨平台照片图库（支持可插拔云端备份）。**

> Inspired by Obsidian's philosophy: your originals and metadata stay on your own disk in open formats, zero forced accounts, zero Docker sprawl, pluggable cloud on your own terms.

---

## Highlights / 核心特性

- **🦀 Standalone Rust Engine (`lumin-core`)**: Embedded SQLite (WAL), SHA-256 deduplication, EXIF/GPS extraction (`kamadak-exif`), orientation-aware JPEG thumbnails, Axum 0.8 REST API — no Docker required.
- **☁️ Pluggable Cloud via `rclone`**: Connect Google Drive (2TB Pro), NAS, WebDAV, or S3. Strictly separates **Cloud Storage** from **Local Peer Devices** (Phone & Computer are equal peers).
  - 4-corner monochrome status tiles: **TL** select check · **TR** cloud status (`☁` cloud-only, `☁✓` synced, `☁/` local-only) · **BL** media type · **BR** expand in select mode.
  - Multi-scope smart delete: `local_only` / `cloud_only` / `all`.
- **🎨 Monochrome Apple / Samsung Grade UI**:
  - React 19 + strict TypeScript + modular CSS design tokens (Light / Dark / Auto).
  - **Edge-to-Edge Lightbox** with click-to-immerse, centered filmstrip, and thin smoked-glass capsules.
  - **Split-Screen Details Inspector** (`36vh` photo top + `64vh` scrollable EXIF/device/location sheet bottom).
  - **Non-Destructive Studio Editor (`修图`)**: real-time Canvas 2D preview, 8 adjustments, 7 film filters, aspect crop / rotate / flip, hold-to-compare original, persisted as JSON recipe in SQLite.
  - **True Full-View Select-All**: queries `/api/assets/ids` so off-screen items are never missed.
  - **Dedicated Device Presets (`设备`)**: tag photos with custom phones, cameras, computers, tablets, drones, or action cameras.
  - **14-Language Expandable Picker**.
- **🌍 3D Spinning Globe (`地点`)**: Self-hosted MapLibre GL JS v5 with WGS-84 OpenFreeMap vector tiles and GCJ-02 auto-correction for AMap satellite imagery.

---

## Quick Start / 快速启动

### Prerequisites
- Rust 1.80+ (`cargo`)
- Node.js 20+ (`npm`)
- Optional: `rclone` (for Google Drive / S3 / WebDAV cloud sync)

### Run locally
```bash
# 1. Build frontend
cd ui
npm install
npm run build
cd ..

# 2. Run Rust backend tests & start server on :2290
cargo test
cargo run --release
```

Open `http://127.0.0.1:2290` in your browser.

### Environment Variables
| Variable | Default | Description |
| :--- | :--- | :--- |
| `LUMIN_PORT` | `2290` | HTTP server port |
| `LUMIN_DATA_DIR` | OS local data dir + `/lumin` | SQLite DB, thumbnails, uploads, cloud cache |
| `LUMIN_UI_DIR` | `ui/dist` | Built frontend static directory |

---

## Architecture / 项目架构

```text
lumin/
├── Cargo.toml
├── crates/lumin-core/src/
│   ├── main.rs      # Entry point & server bootstrap
│   ├── models.rs    # Typed API / DB / EditParams structs
│   ├── db.rs        # SQLite WAL store, filters, full-view IDs
│   ├── scanner.rs   # Recursive scan, SHA-256 dedup, EXIF, thumbs
│   ├── cloud.rs     # rclone backup, upload-free, recall, scoped delete
│   └── server.rs    # Axum 0.8 REST API + static UI serving + tests
└── ui/src/
    ├── api/         # Typed client & models
    ├── i18n/        # 14-language dictionary
    ├── styles/      # Monochrome CSS theme & layout
    ├── utils/       # WGS-84/GCJ-02 & edit filter helpers
    └── components/  # PhotoGrid, Lightbox, StudioEditor, GlobeMapView, SettingsModal, ...
```

---

## Roadmap / 路线图

- [x] Standalone Rust local engine + SQLite + EXIF + SHA-256 dedup
- [x] `rclone` pluggable cloud (Backup / Upload-Free / Recall / Multi-Scope Delete)
- [x] Monochrome React 19 UI + 4-corner tiles + split-screen inspector + Studio Editor
- [x] 3D MapLibre Globe + WGS-84 / GCJ-02 auto-correction
- [ ] Tauri v2 native packaging (macOS / Windows / iOS / Android)
- [ ] Video transcoding & Live Photo playback engine
- [ ] Local semantic search & face clustering (optional offline plugin)
- [ ] Shareable gallery publish & E2E encrypted peer sync

## Contributing & License

Pull requests and issues are welcome! See [CONTRIBUTING.md](./CONTRIBUTING.md).  
Licensed under the [MIT License](./LICENSE).
