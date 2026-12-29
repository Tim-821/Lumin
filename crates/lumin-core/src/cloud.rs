use crate::db::Database;
use crate::models::{AppSettings, Asset, BatchActionResponse, CloudStatus};
use serde::Deserialize;
use std::path::{Path, PathBuf};
use std::process::Command;

#[derive(Debug, Deserialize)]
struct RcloneAbout {
    total: Option<i64>,
    used: Option<i64>,
    free: Option<i64>,
}

pub fn find_rclone() -> Option<String> {
    let brew_path = "/opt/homebrew/bin/rclone";
    if Path::new(brew_path).exists() {
        return Some(brew_path.to_string());
    }
    let usr_local = "/usr/local/bin/rclone";
    if Path::new(usr_local).exists() {
        return Some(usr_local.to_string());
    }
    if Command::new("rclone")
        .arg("version")
        .output()
        .map(|o| o.status.success())
        .unwrap_or(false)
    {
        return Some("rclone".to_string());
    }
    None
}

fn remote_target(settings: &AppSettings, asset: &Asset) -> String {
    let remote = settings.cloud_remote.trim_end_matches(':');
    let folder = settings.cloud_folder.trim_matches('/');
    let rel_name = format!("{}_{}", &asset.id[..8.min(asset.id.len())], asset.file_name);
    if folder.is_empty() {
        format!("{}:{}", remote, rel_name)
    } else {
        format!("{}:{}/{}", remote, folder, rel_name)
    }
}

pub fn get_cloud_status(db: &Database, settings: &AppSettings) -> CloudStatus {
    let stats = db.storage_stats().unwrap_or(crate::models::StorageStats {
        local_total_bytes: 0,
        local_asset_count: 0,
        local_only_count: 0,
        synced_count: 0,
        cloud_only_count: 0,
        trashed_count: 0,
        favorite_count: 0,
        archived_count: 0,
        hidden_count: 0,
        video_count: 0,
        duplicate_count: 0,
    });

    let remote_name = settings.cloud_remote.trim_end_matches(':').to_string();
    let Some(rclone) = find_rclone() else {
        return CloudStatus {
            installed: false,
            connected: false,
            provider: "Google Drive".to_string(),
            remote: remote_name,
            used_bytes: 0,
            total_bytes: 0,
            free_bytes: 0,
            synced_count: stats.synced_count,
            cloud_only_count: stats.cloud_only_count,
            local_only_count: stats.local_only_count,
            local_total_bytes: stats.local_total_bytes,
            local_asset_count: stats.local_asset_count,
            message: Some("未检测到 rclone，安装后即可接入 Google Drive / S3 / WebDAV".to_string()),
        };
    };

    let remotes_out = Command::new(&rclone).arg("listremotes").output();
    let target_prefix = format!("{}:", remote_name);
    let has_remote = remotes_out
        .ok()
        .filter(|o| o.status.success())
        .map(|o| {
            String::from_utf8_lossy(&o.stdout)
                .lines()
                .any(|line| line.trim() == target_prefix)
        })
        .unwrap_or(false);

    if !has_remote {
        return CloudStatus {
            installed: true,
            connected: false,
            provider: "Google Drive".to_string(),
            remote: remote_name,
            used_bytes: 0,
            total_bytes: 0,
            free_bytes: 0,
            synced_count: stats.synced_count,
            cloud_only_count: stats.cloud_only_count,
            local_only_count: stats.local_only_count,
            local_total_bytes: stats.local_total_bytes,
            local_asset_count: stats.local_asset_count,
            message: Some(format!(
                "已就绪（rclone 可用）。运行 `rclone config create {} drive` 即可接入云盘",
                settings.cloud_remote.trim_end_matches(':')
            )),
        };
    }

    let about_out = Command::new(&rclone)
        .args(["about", &target_prefix, "--json"])
        .output();

    if let Ok(out) = about_out {
        if out.status.success() {
            if let Ok(parsed) = serde_json::from_slice::<RcloneAbout>(&out.stdout) {
                return CloudStatus {
                    installed: true,
                    connected: true,
                    provider: "Google Drive".to_string(),
                    remote: remote_name,
                    used_bytes: parsed.used.unwrap_or(0),
                    total_bytes: parsed.total.unwrap_or(0),
                    free_bytes: parsed.free.unwrap_or(0),
                    synced_count: stats.synced_count,
                    cloud_only_count: stats.cloud_only_count,
                    local_only_count: stats.local_only_count,
                    local_total_bytes: stats.local_total_bytes,
                    local_asset_count: stats.local_asset_count,
                    message: None,
                };
            }
        }
    }

    CloudStatus {
        installed: true,
        connected: true,
        provider: "Google Drive".to_string(),
        remote: remote_name,
        used_bytes: 0,
        total_bytes: 0,
        free_bytes: 0,
        synced_count: stats.synced_count,
        cloud_only_count: stats.cloud_only_count,
        local_only_count: stats.local_only_count,
        local_total_bytes: stats.local_total_bytes,
        local_asset_count: stats.local_asset_count,
        message: Some("云盘已配置，暂未获取到配额信息".to_string()),
    }
}

pub fn backup_assets(db: &Database, settings: &AppSettings, ids: &[String]) -> BatchActionResponse {
    let mut updated = 0;
    let mut errors = Vec::new();
    let Some(rclone) = find_rclone() else {
        return BatchActionResponse {
            updated: 0,
            errors: vec!["未安装 rclone，无法上传到云端".to_string()],
        };
    };

    for id in ids {
        let Ok(Some(asset)) = db.get_asset(id) else {
            continue;
        };
        if asset.cloud_status == "cloud_only" {
            continue;
        }
        let target = remote_target(settings, &asset);
        match Command::new(&rclone)
            .args(["copyto", &asset.file_path, &target])
            .output()
        {
            Ok(out) if out.status.success() => {
                if db.update_cloud_status(&asset.id, "synced", Some(&target)).is_ok() {
                    updated += 1;
                }
            }
            Ok(out) => {
                let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
                errors.push(format!("{}: {}", asset.file_name, stderr));
            }
            Err(e) => errors.push(format!("{}: {}", asset.file_name, e)),
        }
    }
    BatchActionResponse { updated, errors }
}

pub fn upload_and_free_local(
    db: &Database,
    settings: &AppSettings,
    ids: &[String],
) -> BatchActionResponse {
    let mut updated = 0;
    let mut errors = Vec::new();
    let Some(rclone) = find_rclone() else {
        return BatchActionResponse {
            updated: 0,
            errors: vec!["未安装 rclone，无法上传到云端".to_string()],
        };
    };

    for id in ids {
        let Ok(Some(asset)) = db.get_asset(id) else {
            continue;
        };
        let target = asset
            .cloud_path
            .clone()
            .unwrap_or_else(|| remote_target(settings, &asset));

        let uploaded = if asset.cloud_status == "synced" {
            true
        } else {
            match Command::new(&rclone)
                .args(["copyto", &asset.file_path, &target])
                .output()
            {
                Ok(out) if out.status.success() => true,
                Ok(out) => {
                    let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
                    errors.push(format!("{}: {}", asset.file_name, stderr));
                    false
                }
                Err(e) => {
                    errors.push(format!("{}: {}", asset.file_name, e));
                    false
                }
            }
        };

        if uploaded {
            if Path::new(&asset.file_path).exists() {
                if let Err(e) = std::fs::remove_file(&asset.file_path) {
                    errors.push(format!("{}: 云端已备份但释放本地失败: {}", asset.file_name, e));
                    continue;
                }
            }
            if db
                .update_cloud_status(&asset.id, "cloud_only", Some(&target))
                .is_ok()
            {
                updated += 1;
            }
        }
    }
    BatchActionResponse { updated, errors }
}

pub fn recall_to_local(
    db: &Database,
    cache_dir: &Path,
    ids: &[String],
) -> BatchActionResponse {
    let mut updated = 0;
    let mut errors = Vec::new();
    let Some(rclone) = find_rclone() else {
        return BatchActionResponse {
            updated: 0,
            errors: vec!["未安装 rclone，无法从云端取回".to_string()],
        };
    };

    let _ = std::fs::create_dir_all(cache_dir);
    for id in ids {
        let Ok(Some(asset)) = db.get_asset(id) else {
            continue;
        };
        let Some(ref cloud_path) = asset.cloud_path else {
            continue;
        };
        let dest_path = if Path::new(&asset.file_path).parent().map(|p| p.exists()).unwrap_or(false) {
            PathBuf::from(&asset.file_path)
        } else {
            cache_dir.join(&asset.file_name)
        };
        match Command::new(&rclone)
            .args(["copyto", cloud_path, &dest_path.to_string_lossy()])
            .output()
        {
            Ok(out) if out.status.success() => {
                let _ = db.update_file_path(&asset.id, &dest_path.to_string_lossy());
                if db
                    .update_cloud_status(&asset.id, "synced", Some(cloud_path))
                    .is_ok()
                {
                    updated += 1;
                }
            }
            Ok(out) => {
                let stderr = String::from_utf8_lossy(&out.stderr).trim().to_string();
                errors.push(format!("{}: {}", asset.file_name, stderr));
            }
            Err(e) => errors.push(format!("{}: {}", asset.file_name, e)),
        }
    }
    BatchActionResponse { updated, errors }
}

pub fn delete_assets_with_scope(
    db: &Database,
    thumbs_dir: &Path,
    ids: &[String],
    scope: &str,
) -> BatchActionResponse {
    let mut updated = 0;
    let mut errors = Vec::new();
    let rclone = find_rclone();

    for id in ids {
        let Ok(Some(asset)) = db.get_asset(id) else {
            continue;
        };

        let remove_thumb = || {
            let thumb = thumbs_dir.join(format!("{}.jpg", asset.id));
            if thumb.exists() {
                let _ = std::fs::remove_file(thumb);
            }
        };

        match scope {
            "local_only" => {
                if Path::new(&asset.file_path).exists() {
                    if let Err(e) = std::fs::remove_file(&asset.file_path) {
                        errors.push(format!("{}: {}", asset.file_name, e));
                        continue;
                    }
                }
                if asset.cloud_status == "synced" {
                    if db
                        .update_cloud_status(&asset.id, "cloud_only", asset.cloud_path.as_deref())
                        .is_ok()
                    {
                        updated += 1;
                    }
                } else {
                    remove_thumb();
                    if db.delete_asset_record(&asset.id).is_ok() {
                        updated += 1;
                    }
                }
            }
            "cloud_only" => {
                if let Some(ref cpath) = asset.cloud_path {
                    if let Some(ref rc) = rclone {
                        let out = Command::new(rc).args(["deletefile", cpath]).output();
                        if let Ok(o) = out {
                            if !o.status.success() {
                                let stderr = String::from_utf8_lossy(&o.stderr).trim().to_string();
                                errors.push(format!("{}: {}", asset.file_name, stderr));
                                continue;
                            }
                        }
                    }
                }
                if asset.cloud_status == "synced" {
                    if db.update_cloud_status(&asset.id, "local_only", None).is_ok() {
                        updated += 1;
                    }
                } else {
                    remove_thumb();
                    if db.delete_asset_record(&asset.id).is_ok() {
                        updated += 1;
                    }
                }
            }
            _ => {
                if Path::new(&asset.file_path).exists() {
                    let _ = std::fs::remove_file(&asset.file_path);
                }
                if let Some(ref cpath) = asset.cloud_path {
                    if let Some(ref rc) = rclone {
                        let _ = Command::new(rc).args(["deletefile", cpath]).output();
                    }
                }
                remove_thumb();
                if db.delete_asset_record(&asset.id).is_ok() {
                    updated += 1;
                }
            }
        }
    }

    BatchActionResponse { updated, errors }
}

pub fn start_gdrive_connect(remote: &str) -> Result<String, String> {
    let Some(rclone) = find_rclone() else {
        return Err("未检测到 rclone，请先安装 rclone（brew install rclone）".to_string());
    };
    let clean = remote.trim().trim_end_matches(':');
    let name = if clean.is_empty() { "gdrive" } else { clean }.to_string();
    Command::new(&rclone)
        .args(["config", "create", &name, "drive"])
        .spawn()
        .map_err(|e| format!("无法启动 Google 授权：{}", e))?;
    Ok(format!("已在浏览器发起「{}」Google Drive 授权，完成后点击刷新", name))
}

pub fn disconnect_remote(remote: &str) -> Result<String, String> {
    let Some(rclone) = find_rclone() else {
        return Err("未检测到 rclone".to_string());
    };
    let clean = remote.trim().trim_end_matches(':');
    let name = if clean.is_empty() { "gdrive" } else { clean };
    let out = Command::new(&rclone)
        .args(["config", "delete", name])
        .output()
        .map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(format!("已断开云盘「{}」", name))
    } else {
        Err(String::from_utf8_lossy(&out.stderr).trim().to_string())
    }
}

pub fn ensure_cached_original(asset: &Asset, cache_dir: &Path) -> Option<PathBuf> {
    let local = PathBuf::from(&asset.file_path);
    if local.exists() {
        return Some(local);
    }
    let cached = cache_dir.join(format!("{}_{}", asset.id, asset.file_name));
    if cached.exists() {
        return Some(cached);
    }
    let cpath = asset.cloud_path.as_ref()?;
    let rclone = find_rclone()?;
    let _ = std::fs::create_dir_all(cache_dir);
    let out = Command::new(rclone)
        .args(["copyto", cpath, &cached.to_string_lossy()])
        .output()
        .ok()?;
    if out.status.success() && cached.exists() {
        Some(cached)
    } else {
        None
    }
}
