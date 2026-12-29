use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EditParams {
    #[serde(default)]
    pub brightness: f32,
    #[serde(default)]
    pub exposure: f32,
    #[serde(default)]
    pub contrast: f32,
    #[serde(default)]
    pub highlights: f32,
    #[serde(default)]
    pub shadows: f32,
    #[serde(default)]
    pub saturation: f32,
    #[serde(default)]
    pub warmth: f32,
    #[serde(default)]
    pub sharpness: f32,
    #[serde(default = "default_filter")]
    pub filter: String,
    #[serde(default)]
    pub rotate_deg: i32,
    #[serde(default)]
    pub flip_h: bool,
    #[serde(default)]
    pub flip_v: bool,
    #[serde(default = "default_crop_aspect")]
    pub crop_aspect: String,
    #[serde(default)]
    pub tilt_deg: f64,
    #[serde(default)]
    pub vignette: f64,
    #[serde(default)]
    pub grain: f64,
    #[serde(default)]
    pub fade: f64,
    #[serde(default)]
    pub markup: Option<String>,
}

fn default_filter() -> String {
    "original".to_string()
}

fn default_crop_aspect() -> String {
    "free".to_string()
}

impl Default for EditParams {
    fn default() -> Self {
        Self {
            brightness: 0.0,
            exposure: 0.0,
            contrast: 0.0,
            highlights: 0.0,
            shadows: 0.0,
            saturation: 0.0,
            warmth: 0.0,
            sharpness: 0.0,
            filter: default_filter(),
            rotate_deg: 0,
            flip_h: false,
            flip_v: false,
            crop_aspect: default_crop_aspect(),
            tilt_deg: 0.0,
            vignette: 0.0,
            grain: 0.0,
            fade: 0.0,
            markup: None,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Asset {
    pub id: String,
    pub file_path: String,
    pub file_name: String,
    pub sha256: String,
    pub media_type: String,
    pub mime_type: String,
    pub file_size: i64,
    pub width: i32,
    pub height: i32,
    pub duration_ms: Option<i64>,
    pub taken_at: String,
    pub created_at: String,
    pub camera_make: Option<String>,
    pub camera_model: Option<String>,
    pub device_tag: Option<String>,
    pub lens_model: Option<String>,
    pub iso: Option<String>,
    pub aperture: Option<String>,
    pub shutter_speed: Option<String>,
    pub focal_length: Option<String>,
    pub latitude: Option<f64>,
    pub longitude: Option<f64>,
    pub location_name: Option<String>,
    pub is_favorite: bool,
    pub is_trashed: bool,
    #[serde(default)]
    pub is_archived: bool,
    #[serde(default)]
    pub is_hidden: bool,
    #[serde(default)]
    pub smart_category: Option<String>,
    pub cloud_status: String,
    pub cloud_path: Option<String>,
    pub edit_params: Option<EditParams>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AssetListResponse {
    pub items: Vec<Asset>,
    pub total: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AssetIdsResponse {
    pub ids: Vec<String>,
    pub total: i64,
}

#[derive(Debug, Clone, Default, Deserialize)]
pub struct AssetFilterQuery {
    pub search: Option<String>,
    pub media_type: Option<String>,
    pub smart_category: Option<String>,
    pub device_tag: Option<String>,
    pub cloud_status: Option<String>,
    pub favorite_only: Option<bool>,
    pub trashed: Option<bool>,
    pub archived: Option<bool>,
    pub hidden: Option<bool>,
    pub has_gps: Option<bool>,
    pub album_id: Option<String>,
    pub folder_path: Option<String>,
    pub min_size_bytes: Option<i64>,
    pub sort_by: Option<String>,
    pub limit: Option<i64>,
    pub offset: Option<i64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Album {
    pub id: String,
    pub name: String,
    pub description: String,
    pub cover_asset_id: Option<String>,
    pub asset_count: i64,
    pub created_at: String,
    pub updated_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FolderSummary {
    pub path: String,
    pub name: String,
    pub count: i64,
    pub cover_asset_id: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CreateAlbumRequest {
    pub name: String,
    #[serde(default)]
    pub description: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct AlbumAssetsRequest {
    pub asset_ids: Vec<String>,
    #[serde(default)]
    pub remove: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DevicePreset {
    pub id: String,
    pub name: String,
    pub device_type: String,
    pub created_at: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CreateDeviceRequest {
    pub name: String,
    pub device_type: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DuplicateGroup {
    pub key: String,
    pub size_bytes: i64,
    pub count: usize,
    pub assets: Vec<Asset>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MemoryCollection {
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub cover_id: String,
    pub asset_ids: Vec<String>,
    pub count: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Friend {
    pub id: String,
    pub name: String,
    pub remark: Option<String>,
    pub handle: String,
    pub avatar_color: String,
    pub created_at: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CreateFriendRequest {
    pub name: String,
    pub handle: String,
    #[serde(default)]
    pub remark: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct UpdateFriendRemarkRequest {
    pub remark: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AppSettings {
    pub language: String,
    pub theme: String,
    pub scan_folders: Vec<String>,
    pub map_provider: String,
    pub default_delete_scope: String,
    pub auto_backup: bool,
    pub cloud_remote: String,
    pub cloud_folder: String,
    pub device_name: String,
    pub account_name: String,
    #[serde(default)]
    pub hidden_pin: Option<String>,
}

/// Auto-discover Immich library folders and ~/Pictures on desktop platforms.
pub fn discover_default_scan_folders() -> Vec<String> {
    let mut folders = Vec::new();
    if let Ok(raw) = std::env::var("LUMIN_DEFAULT_SCAN_DIR") {
        for p in raw.split(':').map(str::trim).filter(|s| !s.is_empty()) {
            if std::path::Path::new(p).exists() && !folders.contains(&p.to_string()) {
                folders.push(p.to_string());
            }
        }
        if !folders.is_empty() {
            return folders;
        }
    }

    #[cfg(not(target_os = "android"))]
    {
        if let Some(home) = dirs::home_dir() {
            for rel in ["immich/library/library", "immich/library/upload"] {
                let candidate = home.join(rel);
                if candidate.exists() {
                    let s = candidate.to_string_lossy().to_string();
                    if !folders.contains(&s) {
                        folders.push(s);
                    }
                }
            }
        }
        if let Some(pic_dir) = dirs::picture_dir() {
            if pic_dir.exists() {
                let s = pic_dir.to_string_lossy().to_string();
                if !folders.contains(&s) {
                    folders.push(s);
                }
            }
        }
    }

    folders
}

impl Default for AppSettings {
    fn default() -> Self {
        let scan_folders = discover_default_scan_folders();
        let device_name = std::env::var("LUMIN_DEVICE_NAME")
            .ok()
            .filter(|s| !s.trim().is_empty())
            .unwrap_or_else(|| "本机电脑".to_string());
        Self {
            language: "zh-CN".to_string(),
            theme: "auto".to_string(),
            scan_folders,
            map_provider: "vector".to_string(),
            default_delete_scope: "local_only".to_string(),
            auto_backup: false,
            cloud_remote: "gdrive".to_string(),
            cloud_folder: "Lumin".to_string(),
            device_name,
            account_name: "本地访客".to_string(),
            hidden_pin: None,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StorageStats {
    pub local_total_bytes: i64,
    pub local_asset_count: i64,
    pub local_only_count: i64,
    pub synced_count: i64,
    pub cloud_only_count: i64,
    pub trashed_count: i64,
    pub favorite_count: i64,
    pub archived_count: i64,
    pub hidden_count: i64,
    pub video_count: i64,
    pub duplicate_count: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CloudStatus {
    pub installed: bool,
    pub connected: bool,
    pub provider: String,
    pub remote: String,
    pub used_bytes: i64,
    pub total_bytes: i64,
    pub free_bytes: i64,
    pub synced_count: i64,
    pub cloud_only_count: i64,
    pub local_only_count: i64,
    pub local_total_bytes: i64,
    pub local_asset_count: i64,
    pub message: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ScanStatus {
    pub running: bool,
    pub scanned: usize,
    pub added: usize,
    pub skipped: usize,
    pub errors: usize,
    pub last_finished_at: Option<String>,
    pub message: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchIdsRequest {
    pub ids: Vec<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchDeleteRequest {
    pub ids: Vec<String>,
    pub scope: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchDeviceRequest {
    pub ids: Vec<String>,
    pub device_tag: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchLocationRequest {
    pub ids: Vec<String>,
    pub latitude: Option<f64>,
    pub longitude: Option<f64>,
    pub location_name: Option<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchFavoriteRequest {
    pub ids: Vec<String>,
    pub is_favorite: bool,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchTrashRequest {
    pub ids: Vec<String>,
    pub is_trashed: bool,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchFlagRequest {
    pub ids: Vec<String>,
    pub value: bool,
}

#[derive(Debug, Clone, Deserialize)]
pub struct BatchDateRequest {
    pub ids: Vec<String>,
    pub taken_at: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct BatchActionResponse {
    pub updated: usize,
    pub errors: Vec<String>,
}
