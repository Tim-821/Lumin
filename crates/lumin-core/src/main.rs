mod cloud;
mod db;
mod models;
mod scanner;
mod server;

use db::Database;
use models::ScanStatus;
use server::AppState;
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let data_dir = std::env::var("LUMIN_DATA_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|_| {
            dirs::data_local_dir()
                .unwrap_or_else(|| PathBuf::from("."))
                .join("lumin")
        });
    let thumbs_dir = data_dir.join("thumbs");
    let uploads_dir = data_dir.join("uploads");
    let cloud_cache_dir = data_dir.join("cloud_cache");
    let db_path = data_dir.join("lumin.db");

    for dir in [&data_dir, &thumbs_dir, &uploads_dir, &cloud_cache_dir] {
        let _ = std::fs::create_dir_all(dir);
    }

    let ui_dir = std::env::var("LUMIN_UI_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|_| {
            let rel = PathBuf::from("ui/dist");
            if rel.exists() {
                rel
            } else {
                PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../ui/dist")
            }
        });

    let port: u16 = std::env::var("LUMIN_PORT")
        .ok()
        .and_then(|s| s.parse().ok())
        .unwrap_or(2290);

    let db = Database::open(&db_path).expect("Failed to open SQLite database");
    let state = AppState {
        db,
        thumbs_dir,
        uploads_dir,
        cloud_cache_dir,
        scan_status: Arc::new(Mutex::new(ScanStatus::default())),
    };

    let app = server::build_router(state, ui_dir.clone());
    let addr = format!("0.0.0.0:{}", port);
    tracing::info!(
        "LUMIN (流明) listening on http://{} (data={}, ui={})",
        addr,
        data_dir.display(),
        ui_dir.display()
    );

    let listener = tokio::net::TcpListener::bind(&addr)
        .await
        .expect("Failed to bind TCP port");
    axum::serve(listener, app).await.expect("Server error");
}
