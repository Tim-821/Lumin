use crate::db::Database;
use crate::models::{Asset, ScanStatus};
use chrono::{DateTime, NaiveDateTime, Utc};
use exif::{In, Tag, Value};
use image::{DynamicImage, ImageFormat};
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io::{BufReader, Read};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use uuid::Uuid;
use walkdir::WalkDir;

#[derive(Default)]
struct ExifInfo {
    taken_at: Option<String>,
    camera_make: Option<String>,
    camera_model: Option<String>,
    lens_model: Option<String>,
    iso: Option<String>,
    aperture: Option<String>,
    shutter_speed: Option<String>,
    focal_length: Option<String>,
    latitude: Option<f64>,
    longitude: Option<f64>,
    orientation: u32,
}

fn is_supported_image(ext: &str) -> bool {
    matches!(
        ext,
        "jpg" | "jpeg" | "png" | "webp" | "gif" | "bmp" | "heic" | "heif" | "dng" | "cr2" | "nef" | "arw" | "raf"
    )
}

fn is_supported_video(ext: &str) -> bool {
    matches!(ext, "mp4" | "mov" | "m4v" | "mkv" | "webm")
}

fn is_raw_or_heif(ext: &str) -> bool {
    matches!(ext, "heic" | "heif" | "dng" | "cr2" | "nef" | "arw" | "raf")
}

fn should_skip_entry(path: &Path) -> bool {
    let Some(name) = path.file_name().and_then(|n| n.to_str()) else {
        return true;
    };
    if name.starts_with('.') {
        return true;
    }
    let lower = name.to_lowercase();
    lower == "thumbs.db" || lower == "desktop.ini" || lower.ends_with(".xmp") || lower.ends_with(".immich")
}

pub fn sha256_file(path: &Path) -> std::io::Result<String> {
    let mut file = File::open(path)?;
    let mut hasher = Sha256::new();
    let mut buf = [0u8; 65536];
    loop {
        let n = file.read(&mut buf)?;
        if n == 0 {
            break;
        }
        hasher.update(&buf[..n]);
    }
    Ok(hex::encode(hasher.finalize()))
}

fn gps_to_decimal(field: &exif::Field, ref_str: Option<&str>) -> Option<f64> {
    if let Value::Rational(ref rationals) = field.value {
        if rationals.len() == 3 {
            let deg = rationals[0].to_f64();
            let min = rationals[1].to_f64();
            let sec = rationals[2].to_f64();
            let mut dec = deg + min / 60.0 + sec / 3600.0;
            if let Some(r) = ref_str {
                if r.starts_with('S') || r.starts_with('W') {
                    dec = -dec;
                }
            }
            if dec.is_finite() && dec.abs() <= 180.0 {
                return Some(dec);
            }
        }
    }
    None
}

fn get_ascii_string(exif_data: &exif::Exif, tag: Tag) -> Option<String> {
    exif_data.get_field(tag, In::PRIMARY).and_then(|f| {
        let s = f.display_value().to_string();
        let trimmed = s.trim().trim_matches('"').trim().to_string();
        if trimmed.is_empty() {
            None
        } else {
            Some(trimmed)
        }
    })
}

fn read_exif(path: &Path) -> ExifInfo {
    let mut info = ExifInfo {
        orientation: 1,
        ..Default::default()
    };
    let Ok(file) = File::open(path) else {
        return info;
    };
    let mut reader = BufReader::new(file);
    let Ok(exif_data) = exif::Reader::new().read_from_container(&mut reader) else {
        return info;
    };

    if let Some(raw_dt) = get_ascii_string(&exif_data, Tag::DateTimeOriginal)
        .or_else(|| get_ascii_string(&exif_data, Tag::DateTime))
    {
        if let Ok(naive) = NaiveDateTime::parse_from_str(&raw_dt, "%Y:%m:%d %H:%M:%S") {
            info.taken_at = Some(DateTime::<Utc>::from_naive_utc_and_offset(naive, Utc).to_rfc3339());
        } else if let Ok(naive) = NaiveDateTime::parse_from_str(&raw_dt, "%Y-%m-%d %H:%M:%S") {
            info.taken_at = Some(DateTime::<Utc>::from_naive_utc_and_offset(naive, Utc).to_rfc3339());
        }
    }

    info.camera_make = get_ascii_string(&exif_data, Tag::Make);
    info.camera_model = get_ascii_string(&exif_data, Tag::Model);
    info.lens_model = get_ascii_string(&exif_data, Tag::LensModel);
    info.iso = get_ascii_string(&exif_data, Tag::PhotographicSensitivity)
        .map(|s| format!("ISO {}", s));
    info.aperture = get_ascii_string(&exif_data, Tag::FNumber);
    info.shutter_speed = get_ascii_string(&exif_data, Tag::ExposureTime);
    info.focal_length = get_ascii_string(&exif_data, Tag::FocalLength);

    if let Some(orient) = exif_data.get_field(Tag::Orientation, In::PRIMARY) {
        if let Some(v) = orient.value.get_uint(0) {
            info.orientation = v;
        }
    }

    let lat_ref = get_ascii_string(&exif_data, Tag::GPSLatitudeRef);
    let lon_ref = get_ascii_string(&exif_data, Tag::GPSLongitudeRef);
    if let Some(lat_f) = exif_data.get_field(Tag::GPSLatitude, In::PRIMARY) {
        info.latitude = gps_to_decimal(lat_f, lat_ref.as_deref());
    }
    if let Some(lon_f) = exif_data.get_field(Tag::GPSLongitude, In::PRIMARY) {
        info.longitude = gps_to_decimal(lon_f, lon_ref.as_deref());
    }

    info
}

fn apply_orientation(img: DynamicImage, orientation: u32) -> DynamicImage {
    match orientation {
        2 => img.fliph(),
        3 => img.rotate180(),
        4 => img.flipv(),
        5 => img.rotate90().fliph(),
        6 => img.rotate90(),
        7 => img.rotate270().fliph(),
        8 => img.rotate270(),
        _ => img,
    }
}

pub fn generate_thumbnail(src: &Path, dest: &Path, orientation: u32) -> Option<(i32, i32)> {
    let img = image::open(src).ok()?;
    let oriented = apply_orientation(img, orientation);
    let w = oriented.width() as i32;
    let h = oriented.height() as i32;
    let thumb = oriented.thumbnail(480, 480);
    if let Some(parent) = dest.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    thumb.save_with_format(dest, ImageFormat::Jpeg).ok()?;
    Some((w, h))
}

#[cfg(target_os = "macos")]
pub fn generate_macos_sips_thumb(src: &Path, dest: &Path) -> Option<(i32, i32)> {
    if let Some(parent) = dest.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    // Read-only on src; writes JPEG thumbnail strictly to dest inside lumin's data dir.
    let status = std::process::Command::new("/usr/bin/sips")
        .args([
            "-s",
            "format",
            "jpeg",
            "-Z",
            "480",
            &src.to_string_lossy(),
            "--out",
            &dest.to_string_lossy(),
        ])
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status()
        .ok()?;
    if status.success() && dest.exists() {
        if let Ok((w, h)) = image::image_dimensions(dest) {
            return Some((w as i32, h as i32));
        }
        return Some((0, 0));
    }
    None
}

#[cfg(target_os = "macos")]
pub fn generate_macos_video_thumb(src: &Path, dest: &Path) -> bool {
    let Some(parent) = dest.parent() else {
        return false;
    };
    let tmp_dir = parent.join(format!("_ql_{}", Uuid::new_v4().simple()));
    if std::fs::create_dir_all(&tmp_dir).is_err() {
        return false;
    }
    let ok = std::process::Command::new("/usr/bin/qlmanage")
        .args([
            "-t",
            "-s",
            "480",
            "-o",
            &tmp_dir.to_string_lossy(),
            &src.to_string_lossy(),
        ])
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false);

    let mut wrote = false;
    if ok {
        if let Ok(entries) = std::fs::read_dir(&tmp_dir) {
            for entry in entries.filter_map(|e| e.ok()) {
                let p = entry.path();
                if p.extension().and_then(|e| e.to_str()).map(|s| s.eq_ignore_ascii_case("png")).unwrap_or(false) {
                    if let Ok(img) = image::open(&p) {
                        let _ = img.save_with_format(dest, ImageFormat::Jpeg);
                        wrote = dest.exists();
                    }
                    break;
                }
            }
        }
    }
    let _ = std::fs::remove_dir_all(&tmp_dir);
    wrote
}

fn infer_smart_category(file_name: &str, ext: &str, file_size: i64) -> Option<String> {
    let lower = file_name.to_lowercase();
    if lower.contains("screenshot")
        || lower.contains("screen_shot")
        || lower.contains("截屏")
        || lower.contains("截图")
    {
        return Some("screenshots".to_string());
    }
    if matches!(ext, "dng" | "cr2" | "nef" | "arw" | "raf") {
        return Some("raw".to_string());
    }
    if matches!(ext, "gif" | "webp") {
        return Some("motion".to_string());
    }
    if file_size >= 15_728_640 {
        return Some("large".to_string());
    }
    None
}

pub fn import_single_file(path: &Path, thumbs_dir: &Path, db: &Database) -> Result<Option<Asset>, String> {
    if should_skip_entry(path) {
        return Ok(None);
    }
    let ext = path
        .extension()
        .and_then(|e| e.to_str())
        .map(|s| s.to_lowercase())
        .unwrap_or_default();

    let is_img = is_supported_image(&ext);
    let is_vid = is_supported_video(&ext);
    if !is_img && !is_vid {
        return Ok(None);
    }

    let meta = std::fs::metadata(path).map_err(|e| e.to_string())?;
    let sha256 = sha256_file(path).map_err(|e| e.to_string())?;
    if db.find_asset_by_sha256(&sha256).map_err(|e| e.to_string())?.is_some() {
        return Ok(None);
    }

    let id = Uuid::new_v4().to_string();
    let now = Utc::now().to_rfc3339();
    let fallback_taken = meta
        .modified()
        .ok()
        .map(|t| DateTime::<Utc>::from(t).to_rfc3339())
        .unwrap_or_else(|| now.clone());

    let exif_info = if is_img {
        read_exif(path)
    } else {
        ExifInfo {
            orientation: 1,
            ..Default::default()
        }
    };

    let thumb_path = thumbs_dir.join(format!("{}.jpg", id));
    let (width, height) = if is_img {
        if is_raw_or_heif(&ext) {
            #[cfg(target_os = "macos")]
            {
                generate_macos_sips_thumb(path, &thumb_path).unwrap_or((0, 0))
            }
            #[cfg(not(target_os = "macos"))]
            {
                (0, 0)
            }
        } else {
            generate_thumbnail(path, &thumb_path, exif_info.orientation).unwrap_or((0, 0))
        }
    } else {
        #[cfg(target_os = "macos")]
        {
            let _ = generate_macos_video_thumb(path, &thumb_path);
        }
        (0, 0)
    };

    let mime_type = mime_guess::from_path(path)
        .first_or_octet_stream()
        .to_string();

    let file_name = path
        .file_name()
        .and_then(|n| n.to_str())
        .unwrap_or("unknown")
        .to_string();
    let file_size = meta.len() as i64;
    let smart_category = infer_smart_category(&file_name, &ext, file_size);

    let asset = Asset {
        id,
        file_path: path.to_string_lossy().to_string(),
        file_name,
        sha256,
        media_type: if is_vid {
            "video".to_string()
        } else {
            "photo".to_string()
        },
        mime_type,
        file_size,
        width,
        height,
        duration_ms: None,
        taken_at: exif_info.taken_at.unwrap_or(fallback_taken),
        created_at: now,
        camera_make: exif_info.camera_make,
        camera_model: exif_info.camera_model,
        device_tag: None,
        lens_model: exif_info.lens_model,
        iso: exif_info.iso,
        aperture: exif_info.aperture,
        shutter_speed: exif_info.shutter_speed,
        focal_length: exif_info.focal_length,
        latitude: exif_info.latitude,
        longitude: exif_info.longitude,
        location_name: None,
        is_favorite: false,
        is_trashed: false,
        is_archived: false,
        is_hidden: false,
        smart_category,
        cloud_status: "local_only".to_string(),
        cloud_path: None,
        edit_params: None,
    };

    let inserted = db.upsert_asset(&asset).map_err(|e| e.to_string())?;
    if inserted {
        Ok(Some(asset))
    } else {
        Ok(None)
    }
}

pub fn run_scan_blocking(
    folders: Vec<String>,
    thumbs_dir: PathBuf,
    db: Database,
    status: Arc<Mutex<ScanStatus>>,
) {
    {
        let mut s = status.lock().unwrap();
        s.running = true;
        s.scanned = 0;
        s.added = 0;
        s.skipped = 0;
        s.errors = 0;
        s.message = Some("正在索引本地与 Immich 图库...".to_string());
    }

    let mut files: Vec<PathBuf> = Vec::new();
    for folder in folders {
        let root = Path::new(&folder);
        if !root.exists() {
            continue;
        }
        for entry in WalkDir::new(root)
            .follow_links(false)
            .into_iter()
            .filter_entry(|e| {
                let name = e.file_name().to_str().unwrap_or("");
                e.depth() == 0 || !name.starts_with('.')
            })
            .filter_map(|e| e.ok())
        {
            if !entry.file_type().is_file() {
                continue;
            }
            let path = entry.path();
            if should_skip_entry(path) {
                continue;
            }
            let ext = path
                .extension()
                .and_then(|e| e.to_str())
                .map(|s| s.to_lowercase())
                .unwrap_or_default();
            if !is_supported_image(&ext) && !is_supported_video(&ext) {
                continue;
            }
            files.push(path.to_path_buf());
        }
    }

    let total_files = files.len();
    {
        let mut s = status.lock().unwrap();
        s.message = Some(format!("发现 {} 个媒体文件，正在多线程建立索引...", total_files));
    }

    // Bounded 6-worker pool for fast parallel hashing + EXIF + thumbnails
    let worker_count = 6usize.min(total_files.max(1));
    let queue = Mutex::new(files.into_iter());

    std::thread::scope(|scope| {
        for _ in 0..worker_count {
            let queue_ref = &queue;
            let thumbs_ref = &thumbs_dir;
            let db_ref = &db;
            let status_ref = &status;
            scope.spawn(move || loop {
                let next_path = {
                    let mut q = queue_ref.lock().unwrap();
                    q.next()
                };
                let Some(path) = next_path else {
                    break;
                };

                {
                    let mut s = status_ref.lock().unwrap();
                    s.scanned += 1;
                    if s.scanned % 50 == 0 || s.scanned == total_files {
                        s.message = Some(format!(
                            "正在索引 {}/{}（新增 {}）...",
                            s.scanned, total_files, s.added
                        ));
                    }
                }

                match import_single_file(&path, thumbs_ref, db_ref) {
                    Ok(Some(_)) => {
                        let mut s = status_ref.lock().unwrap();
                        s.added += 1;
                    }
                    Ok(None) => {
                        let mut s = status_ref.lock().unwrap();
                        s.skipped += 1;
                    }
                    Err(err) => {
                        tracing::warn!("Failed to import {}: {}", path.display(), err);
                        let mut s = status_ref.lock().unwrap();
                        s.errors += 1;
                    }
                }
            });
        }
    });

    let mut s = status.lock().unwrap();
    s.running = false;
    s.last_finished_at = Some(Utc::now().to_rfc3339());
    s.message = Some(format!(
        "索引完成：新增 {} 项，跳过 {} 项，失败 {} 项",
        s.added, s.skipped, s.errors
    ));
}
