use crate::cloud;
use crate::db::Database;
use crate::models::{
    AlbumAssetsRequest, AppSettings, AssetFilterQuery, AssetIdsResponse, AssetListResponse,
    BatchActionResponse, BatchDateRequest, BatchDeleteRequest, BatchDeviceRequest,
    BatchFavoriteRequest, BatchFlagRequest, BatchIdsRequest, BatchLocationRequest,
    BatchTrashRequest, CreateAlbumRequest, CreateDeviceRequest, CreateFriendRequest, EditParams,
    ScanStatus, UpdateFriendRemarkRequest,
};
use crate::scanner;
use axum::{
    body::Body,
    extract::{Multipart, Path as AxumPath, Query, State},
    http::{header, HeaderMap, StatusCode},
    response::{IntoResponse, Response},
    routing::{delete, get, post, put},
    Json, Router,
};
use tokio::io::{AsyncReadExt, AsyncSeekExt};
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use tower_http::cors::CorsLayer;
use tower_http::services::{ServeDir, ServeFile};

#[derive(Clone)]
pub struct AppState {
    pub db: Database,
    pub thumbs_dir: PathBuf,
    pub uploads_dir: PathBuf,
    pub cloud_cache_dir: PathBuf,
    pub scan_status: Arc<Mutex<ScanStatus>>,
}

pub fn build_router(state: AppState, ui_dir: PathBuf) -> Router {
    let api = Router::new()
        .route("/health", get(health))
        .route("/assets", get(list_assets))
        .route("/assets/ids", get(list_asset_ids))
        .route("/assets/upload", post(upload_asset))
        .route("/assets/batch/device", post(batch_device))
        .route("/assets/batch/location", post(batch_location))
        .route("/assets/batch/favorite", post(batch_favorite))
        .route("/assets/batch/trash", post(batch_trash))
        .route("/assets/batch/archive", post(batch_archive))
        .route("/assets/batch/hidden", post(batch_hidden))
        .route("/assets/batch/date", post(batch_date))
        .route("/assets/empty-trash", post(empty_trash))
        .route("/assets/delete", post(batch_delete))
        .route("/duplicates", get(list_duplicates))
        .route("/memories", get(list_memories))
        .route("/friends", get(list_friends).post(create_friend))
        .route("/friends/{id}", put(update_friend_remark).delete(delete_friend))
        .route("/assets/{id}", get(get_asset))
        .route("/assets/{id}/thumb", get(get_thumb))
        .route("/assets/{id}/original", get(get_original))
        .route("/assets/{id}/edit", put(update_edit))
        .route("/albums", get(list_albums).post(create_album))
        .route("/albums/{id}", delete(delete_album))
        .route("/albums/{id}/assets", post(update_album_assets))
        .route("/folders", get(list_folders))
        .route("/devices", get(list_devices).post(create_device))
        .route("/devices/{id}", delete(delete_device))
        .route("/settings", get(get_settings).put(save_settings))
        .route("/stats", get(get_stats))
        .route("/scan", post(trigger_scan))
        .route("/scan/status", get(get_scan_status))
        .route("/cloud/status", get(get_cloud_status))
        .route("/cloud/connect", post(cloud_connect))
        .route("/cloud/disconnect", post(cloud_disconnect))
        .route("/cloud/backup", post(cloud_backup))
        .route("/cloud/upload-free", post(cloud_upload_free))
        .route("/cloud/recall", post(cloud_recall));

    let index_file = ui_dir.join("index.html");
    let static_service = ServeDir::new(&ui_dir).not_found_service(ServeFile::new(index_file));

    Router::new()
        .nest("/api", api)
        .fallback_service(static_service)
        .layer(CorsLayer::permissive())
        .with_state(state)
}

async fn health() -> impl IntoResponse {
    Json(serde_json::json!({
        "status": "ok",
        "service": "lumin",
        "version": env!("CARGO_PKG_VERSION")
    }))
}

async fn list_assets(
    State(state): State<AppState>,
    Query(filter): Query<AssetFilterQuery>,
) -> Result<Json<AssetListResponse>, (StatusCode, String)> {
    let (items, total) = state
        .db
        .list_assets(&filter)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(AssetListResponse { items, total }))
}

async fn list_asset_ids(
    State(state): State<AppState>,
    Query(filter): Query<AssetFilterQuery>,
) -> Result<Json<AssetIdsResponse>, (StatusCode, String)> {
    let ids = state
        .db
        .list_all_asset_ids(&filter)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    let total = ids.len() as i64;
    Ok(Json(AssetIdsResponse { ids, total }))
}

async fn get_asset(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Result<Json<crate::models::Asset>, (StatusCode, String)> {
    state
        .db
        .get_asset(&id)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
        .map(Json)
        .ok_or((StatusCode::NOT_FOUND, "Asset not found".to_string()))
}

async fn get_thumb(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Response {
    let thumb_path = state.thumbs_dir.join(format!("{}.jpg", id));
    if thumb_path.exists() {
        if let Ok(bytes) = tokio::fs::read(&thumb_path).await {
            return Response::builder()
                .status(StatusCode::OK)
                .header(header::CONTENT_TYPE, "image/jpeg")
                .header(header::CACHE_CONTROL, "public, max-age=86400")
                .body(Body::from(bytes))
                .unwrap();
        }
    }
    if let Ok(Some(asset)) = state.db.get_asset(&id) {
        if asset.media_type == "photo" {
            let src = PathBuf::from(&asset.file_path);
            if src.exists() {
                if let Ok(bytes) = tokio::fs::read(&src).await {
                    return Response::builder()
                        .status(StatusCode::OK)
                        .header(header::CONTENT_TYPE, asset.mime_type)
                        .body(Body::from(bytes))
                        .unwrap();
                }
            }
        }
    }
    StatusCode::NOT_FOUND.into_response()
}

async fn get_original(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    headers: HeaderMap,
) -> Response {
    let Ok(Some(asset)) = state.db.get_asset(&id) else {
        return StatusCode::NOT_FOUND.into_response();
    };
    let cache_dir = state.cloud_cache_dir.clone();
    let asset_clone = asset.clone();
    let path_opt =
        tokio::task::spawn_blocking(move || cloud::ensure_cached_original(&asset_clone, &cache_dir))
            .await
            .ok()
            .flatten();

    let Some(path) = path_opt else {
        return StatusCode::NOT_FOUND.into_response();
    };

    let Ok(mut file) = tokio::fs::File::open(&path).await else {
        return StatusCode::NOT_FOUND.into_response();
    };
    let Ok(meta) = file.metadata().await else {
        return StatusCode::NOT_FOUND.into_response();
    };
    let total_len = meta.len();

    if let Some(range_hdr) = headers.get(header::RANGE).and_then(|v| v.to_str().ok()) {
        if let Some(spec) = range_hdr.strip_prefix("bytes=") {
            let mut parts = spec.split('-');
            let start = parts
                .next()
                .and_then(|s| s.trim().parse::<u64>().ok())
                .unwrap_or(0);
            let end_opt = parts
                .next()
                .and_then(|s| if s.trim().is_empty() { None } else { s.trim().parse::<u64>().ok() });
            if start < total_len {
                let end = end_opt.unwrap_or(total_len - 1).min(total_len - 1);
                let chunk_len = end - start + 1;
                if file.seek(std::io::SeekFrom::Start(start)).await.is_ok() {
                    let mut buf = vec![0u8; chunk_len as usize];
                    if file.read_exact(&mut buf).await.is_ok() {
                        return Response::builder()
                            .status(StatusCode::PARTIAL_CONTENT)
                            .header(header::CONTENT_TYPE, asset.mime_type)
                            .header(header::ACCEPT_RANGES, "bytes")
                            .header(
                                header::CONTENT_RANGE,
                                format!("bytes {}-{}/{}", start, end, total_len),
                            )
                            .header(header::CONTENT_LENGTH, chunk_len.to_string())
                            .header(header::CACHE_CONTROL, "public, max-age=3600")
                            .body(Body::from(buf))
                            .unwrap();
                    }
                }
            } else {
                return Response::builder()
                    .status(StatusCode::RANGE_NOT_SATISFIABLE)
                    .header(header::CONTENT_RANGE, format!("bytes */{}", total_len))
                    .body(Body::empty())
                    .unwrap();
            }
        }
    }

    match tokio::fs::read(&path).await {
        Ok(bytes) => Response::builder()
            .status(StatusCode::OK)
            .header(header::CONTENT_TYPE, asset.mime_type)
            .header(header::ACCEPT_RANGES, "bytes")
            .header(header::CONTENT_LENGTH, total_len.to_string())
            .header(header::CACHE_CONTROL, "public, max-age=3600")
            .body(Body::from(bytes))
            .unwrap(),
        Err(_) => StatusCode::NOT_FOUND.into_response(),
    }
}

async fn update_edit(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(edit_params): Json<EditParams>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    let ok = state
        .db
        .update_edit_params(&id, &edit_params)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    if ok {
        Ok(Json(serde_json::json!({ "ok": true })))
    } else {
        Err((StatusCode::NOT_FOUND, "Asset not found".to_string()))
    }
}

async fn upload_asset(
    State(state): State<AppState>,
    mut multipart: Multipart,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    let _ = tokio::fs::create_dir_all(&state.uploads_dir).await;
    let mut imported = 0usize;
    let mut skipped = 0usize;

    while let Ok(Some(field)) = multipart.next_field().await {
        let filename = field
            .file_name()
            .map(|s| s.to_string())
            .unwrap_or_else(|| format!("upload_{}.jpg", uuid::Uuid::new_v4()));
        let safe_name = PathBuf::from(&filename)
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("upload.bin")
            .to_string();
        let data = field
            .bytes()
            .await
            .map_err(|e| (StatusCode::BAD_REQUEST, e.to_string()))?;
        let dest = state.uploads_dir.join(&safe_name);
        let final_dest = if dest.exists() {
            state
                .uploads_dir
                .join(format!("{}_{}", &uuid::Uuid::new_v4().to_string()[..8], safe_name))
        } else {
            dest
        };
        tokio::fs::write(&final_dest, &data)
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;

        let thumbs = state.thumbs_dir.clone();
        let db = state.db.clone();
        let p = final_dest.clone();
        match tokio::task::spawn_blocking(move || scanner::import_single_file(&p, &thumbs, &db))
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?
        {
            Ok(Some(_)) => imported += 1,
            Ok(None) => {
                let _ = tokio::fs::remove_file(&final_dest).await;
                skipped += 1;
            }
            Err(e) => return Err((StatusCode::INTERNAL_SERVER_ERROR, e)),
        }
    }

    Ok(Json(serde_json::json!({
        "imported": imported,
        "skipped": skipped
    })))
}

async fn batch_device(
    State(state): State<AppState>,
    Json(req): Json<BatchDeviceRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .batch_set_device(&req.ids, req.device_tag.as_deref())
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn batch_location(
    State(state): State<AppState>,
    Json(req): Json<BatchLocationRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .batch_set_location(
            &req.ids,
            req.latitude,
            req.longitude,
            req.location_name.as_deref(),
        )
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn batch_favorite(
    State(state): State<AppState>,
    Json(req): Json<BatchFavoriteRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .batch_set_favorite(&req.ids, req.is_favorite)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn batch_trash(
    State(state): State<AppState>,
    Json(req): Json<BatchTrashRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .batch_trash(&req.ids, req.is_trashed)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn batch_archive(
    State(state): State<AppState>,
    Json(req): Json<BatchFlagRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .batch_set_archived(&req.ids, req.value)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn batch_hidden(
    State(state): State<AppState>,
    Json(req): Json<BatchFlagRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .batch_set_hidden(&req.ids, req.value)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn batch_date(
    State(state): State<AppState>,
    Json(req): Json<BatchDateRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    if req.taken_at.trim().is_empty() {
        return Err((StatusCode::BAD_REQUEST, "Date is required".to_string()));
    }
    let updated = state
        .db
        .batch_set_date(&req.ids, &req.taken_at)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn empty_trash(
    State(state): State<AppState>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let ids = state
        .db
        .list_trashed_ids()
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    if ids.is_empty() {
        return Ok(Json(BatchActionResponse {
            updated: 0,
            errors: vec![],
        }));
    }
    let db = state.db.clone();
    let thumbs = state.thumbs_dir.clone();
    let res = tokio::task::spawn_blocking(move || {
        cloud::delete_assets_with_scope(&db, &thumbs, &ids, "all")
    })
    .await
    .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(res))
}

async fn list_duplicates(
    State(state): State<AppState>,
) -> Result<Json<Vec<crate::models::DuplicateGroup>>, (StatusCode, String)> {
    state
        .db
        .list_duplicates()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn list_memories(
    State(state): State<AppState>,
) -> Result<Json<Vec<crate::models::MemoryCollection>>, (StatusCode, String)> {
    state
        .db
        .list_memories()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn list_friends(
    State(state): State<AppState>,
) -> Result<Json<Vec<crate::models::Friend>>, (StatusCode, String)> {
    state
        .db
        .list_friends()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn create_friend(
    State(state): State<AppState>,
    Json(req): Json<CreateFriendRequest>,
) -> Result<Json<crate::models::Friend>, (StatusCode, String)> {
    if req.name.trim().is_empty() {
        return Err((StatusCode::BAD_REQUEST, "Friend name is required".to_string()));
    }
    state
        .db
        .create_friend(&req.name, &req.handle, req.remark.as_deref())
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn update_friend_remark(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(req): Json<UpdateFriendRemarkRequest>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    let ok = state
        .db
        .update_friend_remark(&id, req.remark.as_deref())
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    if ok {
        Ok(Json(serde_json::json!({ "ok": true })))
    } else {
        Err((StatusCode::NOT_FOUND, "Friend not found".to_string()))
    }
}

async fn delete_friend(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    state
        .db
        .delete_friend(&id)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(serde_json::json!({ "ok": true })))
}

async fn batch_delete(
    State(state): State<AppState>,
    Json(req): Json<BatchDeleteRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let db = state.db.clone();
    let thumbs = state.thumbs_dir.clone();
    let res = tokio::task::spawn_blocking(move || {
        cloud::delete_assets_with_scope(&db, &thumbs, &req.ids, &req.scope)
    })
    .await
    .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(res))
}

async fn list_folders(
    State(state): State<AppState>,
) -> Result<Json<Vec<crate::models::FolderSummary>>, (StatusCode, String)> {
    state
        .db
        .list_folders()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn list_albums(
    State(state): State<AppState>,
) -> Result<Json<Vec<crate::models::Album>>, (StatusCode, String)> {
    state
        .db
        .list_albums()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn create_album(
    State(state): State<AppState>,
    Json(req): Json<CreateAlbumRequest>,
) -> Result<Json<crate::models::Album>, (StatusCode, String)> {
    if req.name.trim().is_empty() {
        return Err((StatusCode::BAD_REQUEST, "Album name is required".to_string()));
    }
    state
        .db
        .create_album(&req.name, &req.description)
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn delete_album(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    state
        .db
        .delete_album(&id)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(serde_json::json!({ "ok": true })))
}

async fn update_album_assets(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(req): Json<AlbumAssetsRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let updated = state
        .db
        .update_album_assets(&id, &req.asset_ids, req.remove)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(BatchActionResponse {
        updated,
        errors: vec![],
    }))
}

async fn list_devices(
    State(state): State<AppState>,
) -> Result<Json<Vec<crate::models::DevicePreset>>, (StatusCode, String)> {
    state
        .db
        .list_devices()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn create_device(
    State(state): State<AppState>,
    Json(req): Json<CreateDeviceRequest>,
) -> Result<Json<crate::models::DevicePreset>, (StatusCode, String)> {
    if req.name.trim().is_empty() {
        return Err((StatusCode::BAD_REQUEST, "Device name is required".to_string()));
    }
    state
        .db
        .create_device(&req.name, &req.device_type)
        .map(Json)
        .map_err(|e| (StatusCode::BAD_REQUEST, e.to_string()))
}

async fn delete_device(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    state
        .db
        .delete_device(&id)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(serde_json::json!({ "ok": true })))
}

async fn get_settings(
    State(state): State<AppState>,
) -> Result<Json<AppSettings>, (StatusCode, String)> {
    state
        .db
        .get_settings()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn save_settings(
    State(state): State<AppState>,
    Json(settings): Json<AppSettings>,
) -> Result<Json<AppSettings>, (StatusCode, String)> {
    state
        .db
        .save_settings(&settings)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(settings))
}

async fn get_stats(
    State(state): State<AppState>,
) -> Result<Json<crate::models::StorageStats>, (StatusCode, String)> {
    state
        .db
        .storage_stats()
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))
}

async fn trigger_scan(State(state): State<AppState>) -> Json<ScanStatus> {
    {
        let s = state.scan_status.lock().unwrap();
        if s.running {
            return Json(s.clone());
        }
    }
    let settings = state.db.get_settings().unwrap_or_default();
    let folders = settings.scan_folders;
    let thumbs = state.thumbs_dir.clone();
    let db = state.db.clone();
    let status = state.scan_status.clone();

    tokio::task::spawn_blocking(move || {
        scanner::run_scan_blocking(folders, thumbs, db, status);
    });

    Json(ScanStatus {
        running: true,
        message: Some("扫描已启动".to_string()),
        ..Default::default()
    })
}

async fn get_scan_status(State(state): State<AppState>) -> Json<ScanStatus> {
    Json(state.scan_status.lock().unwrap().clone())
}

async fn get_cloud_status(
    State(state): State<AppState>,
) -> Result<Json<crate::models::CloudStatus>, (StatusCode, String)> {
    let settings = state
        .db
        .get_settings()
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    let db = state.db.clone();
    let status = tokio::task::spawn_blocking(move || cloud::get_cloud_status(&db, &settings))
        .await
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(status))
}

async fn cloud_connect(
    State(state): State<AppState>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    let settings = state
        .db
        .get_settings()
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    match cloud::start_gdrive_connect(&settings.cloud_remote) {
        Ok(msg) => Ok(Json(serde_json::json!({ "ok": true, "message": msg }))),
        Err(err) => Err((StatusCode::BAD_REQUEST, err)),
    }
}

async fn cloud_disconnect(
    State(state): State<AppState>,
) -> Result<Json<serde_json::Value>, (StatusCode, String)> {
    let settings = state
        .db
        .get_settings()
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    match cloud::disconnect_remote(&settings.cloud_remote) {
        Ok(msg) => Ok(Json(serde_json::json!({ "ok": true, "message": msg }))),
        Err(err) => Err((StatusCode::BAD_REQUEST, err)),
    }
}

async fn cloud_backup(
    State(state): State<AppState>,
    Json(req): Json<BatchIdsRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let settings = state
        .db
        .get_settings()
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    let db = state.db.clone();
    let res = tokio::task::spawn_blocking(move || cloud::backup_assets(&db, &settings, &req.ids))
        .await
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(res))
}

async fn cloud_upload_free(
    State(state): State<AppState>,
    Json(req): Json<BatchIdsRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let settings = state
        .db
        .get_settings()
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    let db = state.db.clone();
    let res =
        tokio::task::spawn_blocking(move || cloud::upload_and_free_local(&db, &settings, &req.ids))
            .await
            .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(res))
}

async fn cloud_recall(
    State(state): State<AppState>,
    Json(req): Json<BatchIdsRequest>,
) -> Result<Json<BatchActionResponse>, (StatusCode, String)> {
    let db = state.db.clone();
    let cache_dir = state.cloud_cache_dir.clone();
    let res = tokio::task::spawn_blocking(move || cloud::recall_to_local(&db, &cache_dir, &req.ids))
        .await
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e.to_string()))?;
    Ok(Json(res))
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{Rgb, RgbImage};
    use tempfile::tempdir;

    #[test]
    fn db_crud_and_full_select_all_ids() {
        let db = Database::open_in_memory().unwrap();
        let tmp = tempdir().unwrap();
        let thumbs = tmp.path().join("thumbs");

        for i in 0..5 {
            let p = tmp.path().join(format!("img_{}.png", i));
            let img = RgbImage::from_pixel(32, 32, Rgb([i as u8 * 40, 120, 200]));
            img.save(&p).unwrap();
            let asset = scanner::import_single_file(&p, &thumbs, &db)
                .unwrap()
                .expect("should import image");
            assert!(thumbs.join(format!("{}.jpg", asset.id)).exists());
        }

        // Duplicate import must be skipped via SHA-256 dedup.
        let dup = tmp.path().join("img_0.png");
        assert!(scanner::import_single_file(&dup, &thumbs, &db)
            .unwrap()
            .is_none());

        // Paginated list returns only 2, but list_all_asset_ids returns all 5.
        let (items, total) = db
            .list_assets(&AssetFilterQuery {
                limit: Some(2),
                offset: Some(0),
                ..Default::default()
            })
            .unwrap();
        assert_eq!(items.len(), 2);
        assert_eq!(total, 5);

        let all_ids = db.list_all_asset_ids(&AssetFilterQuery::default()).unwrap();
        assert_eq!(all_ids.len(), 5);

        // Device tagging & filtering
        db.batch_set_device(&all_ids[..2], Some("我的手机")).unwrap();
        let dev_ids = db
            .list_all_asset_ids(&AssetFilterQuery {
                device_tag: Some("我的手机".to_string()),
                ..Default::default()
            })
            .unwrap();
        assert_eq!(dev_ids.len(), 2);

        // Non-destructive edit params persist
        let edit = EditParams {
            brightness: 15.0,
            contrast: 20.0,
            filter: "film".to_string(),
            rotate_deg: 90,
            flip_h: true,
            crop_aspect: "1:1".to_string(),
            ..Default::default()
        };
        assert!(db.update_edit_params(&all_ids[0], &edit).unwrap());
        let fetched = db.get_asset(&all_ids[0]).unwrap().unwrap();
        let ep = fetched.edit_params.unwrap();
        assert_eq!(ep.filter, "film");
        assert_eq!(ep.rotate_deg, 90);
        assert!(ep.flip_h);
    }

    #[test]
    fn multi_scope_delete_transitions() {
        let db = Database::open_in_memory().unwrap();
        let tmp = tempdir().unwrap();
        let thumbs = tmp.path().join("thumbs");

        let p1 = tmp.path().join("a.png");
        let p2 = tmp.path().join("b.png");
        let p3 = tmp.path().join("c.png");
        for (p, r) in [(&p1, 10), (&p2, 80), (&p3, 180)] {
            RgbImage::from_pixel(16, 16, Rgb([r, 90, 90]))
                .save(p)
                .unwrap();
        }
        let a1 = scanner::import_single_file(&p1, &thumbs, &db)
            .unwrap()
            .unwrap();
        let a2 = scanner::import_single_file(&p2, &thumbs, &db)
            .unwrap()
            .unwrap();
        let a3 = scanner::import_single_file(&p3, &thumbs, &db)
            .unwrap()
            .unwrap();

        // Simulate a1 backed up to cloud (synced), a2 synced without external remote call, a3 local_only.
        db.update_cloud_status(&a1.id, "synced", Some("gdrive:Lumin/a.png"))
            .unwrap();
        db.update_cloud_status(&a2.id, "synced", None)
            .unwrap();

        // local_only delete on synced a1 -> removes local file, keeps DB record as cloud_only
        cloud::delete_assets_with_scope(&db, &thumbs, &[a1.id.clone()], "local_only");
        assert!(!p1.exists());
        assert_eq!(
            db.get_asset(&a1.id).unwrap().unwrap().cloud_status,
            "cloud_only"
        );

        // cloud_only delete on synced a2 -> keeps local file, flips status to local_only
        cloud::delete_assets_with_scope(&db, &thumbs, &[a2.id.clone()], "cloud_only");
        assert!(p2.exists());
        assert_eq!(
            db.get_asset(&a2.id).unwrap().unwrap().cloud_status,
            "local_only"
        );

        // all delete on a3 -> deletes local file & DB record
        cloud::delete_assets_with_scope(&db, &thumbs, &[a3.id.clone()], "all");
        assert!(!p3.exists());
        assert!(db.get_asset(&a3.id).unwrap().is_none());
    }

    #[test]
    fn v03_flags_friends_memories_and_stats() {
        let db = Database::open_in_memory().unwrap();
        let tmp = tempdir().unwrap();
        let thumbs = tmp.path().join("thumbs");

        let mut ids = Vec::new();
        for i in 0..3 {
            let p = tmp.path().join(format!("m_{}.png", i));
            RgbImage::from_pixel(24, 24, Rgb([i as u8 * 50, 100, 150]))
                .save(&p)
                .unwrap();
            let a = scanner::import_single_file(&p, &thumbs, &db)
                .unwrap()
                .unwrap();
            ids.push(a.id);
        }

        db.batch_set_archived(&[ids[0].clone()], true).unwrap();
        db.batch_set_hidden(&[ids[1].clone()], true).unwrap();
        db.batch_set_date(&[ids[2].clone()], "2025-05-01T12:00:00Z")
            .unwrap();

        let main_ids = db.list_all_asset_ids(&AssetFilterQuery::default()).unwrap();
        assert_eq!(main_ids, vec![ids[2].clone()]);

        let arch = db
            .list_all_asset_ids(&AssetFilterQuery {
                archived: Some(true),
                ..Default::default()
            })
            .unwrap();
        assert_eq!(arch, vec![ids[0].clone()]);

        let hid = db
            .list_all_asset_ids(&AssetFilterQuery {
                hidden: Some(true),
                ..Default::default()
            })
            .unwrap();
        assert_eq!(hid, vec![ids[1].clone()]);

        let f = db.create_friend("小明", "@ming", Some("大学")).unwrap();
        assert_eq!(db.list_friends().unwrap().len(), 1);
        assert!(db.update_friend_remark(&f.id, Some("发小")).unwrap());
        assert_eq!(db.list_friends().unwrap()[0].remark.as_deref(), Some("发小"));
        assert!(db.delete_friend(&f.id).unwrap());

        let stats = db.storage_stats().unwrap();
        assert_eq!(stats.archived_count, 1);
        assert_eq!(stats.hidden_count, 1);
        assert_eq!(stats.local_asset_count, 3);
        assert!(db.count_total_assets().unwrap() == 3);
    }
}
