use crate::models::{
    Album, AppSettings, Asset, AssetFilterQuery, DevicePreset, DuplicateGroup, EditParams,
    FolderSummary, Friend, MemoryCollection, StorageStats,
};
use chrono::Utc;
use rusqlite::{params, types::Value as SqlValue, Connection, OptionalExtension, Result as SqlResult};
use std::path::Path;
use std::sync::{Arc, Mutex};
use uuid::Uuid;

#[derive(Clone)]
pub struct Database {
    conn: Arc<Mutex<Connection>>,
}

impl Database {
    pub fn open<P: AsRef<Path>>(path: P) -> SqlResult<Self> {
        if let Some(parent) = path.as_ref().parent() {
            let _ = std::fs::create_dir_all(parent);
        }
        let conn = Connection::open(path)?;
        conn.execute_batch(
            "PRAGMA journal_mode = WAL;
             PRAGMA foreign_keys = ON;
             PRAGMA synchronous = NORMAL;",
        )?;
        let db = Self {
            conn: Arc::new(Mutex::new(conn)),
        };
        db.init_schema()?;
        Ok(db)
    }

    #[cfg(test)]
    pub fn open_in_memory() -> SqlResult<Self> {
        let conn = Connection::open_in_memory()?;
        conn.execute_batch("PRAGMA foreign_keys = ON;")?;
        let db = Self {
            conn: Arc::new(Mutex::new(conn)),
        };
        db.init_schema()?;
        Ok(db)
    }

    fn init_schema(&self) -> SqlResult<()> {
        let conn = self.conn.lock().unwrap();
        conn.execute_batch(
            "
            CREATE TABLE IF NOT EXISTS assets (
                id TEXT PRIMARY KEY,
                file_path TEXT NOT NULL,
                file_name TEXT NOT NULL,
                sha256 TEXT NOT NULL UNIQUE,
                media_type TEXT NOT NULL DEFAULT 'photo',
                mime_type TEXT NOT NULL DEFAULT 'application/octet-stream',
                file_size INTEGER NOT NULL DEFAULT 0,
                width INTEGER NOT NULL DEFAULT 0,
                height INTEGER NOT NULL DEFAULT 0,
                duration_ms INTEGER,
                taken_at TEXT NOT NULL,
                created_at TEXT NOT NULL,
                camera_make TEXT,
                camera_model TEXT,
                device_tag TEXT,
                lens_model TEXT,
                iso TEXT,
                aperture TEXT,
                shutter_speed TEXT,
                focal_length TEXT,
                latitude REAL,
                longitude REAL,
                location_name TEXT,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                is_trashed INTEGER NOT NULL DEFAULT 0,
                is_archived INTEGER NOT NULL DEFAULT 0,
                is_hidden INTEGER NOT NULL DEFAULT 0,
                smart_category TEXT,
                cloud_status TEXT NOT NULL DEFAULT 'local_only',
                cloud_path TEXT,
                edit_params TEXT
            );

            CREATE INDEX IF NOT EXISTS idx_assets_taken_at ON assets(taken_at DESC);
            CREATE INDEX IF NOT EXISTS idx_assets_trashed ON assets(is_trashed);
            CREATE INDEX IF NOT EXISTS idx_assets_device_tag ON assets(device_tag);
            CREATE INDEX IF NOT EXISTS idx_assets_cloud_status ON assets(cloud_status);
            CREATE INDEX IF NOT EXISTS idx_assets_favorite ON assets(is_favorite);
            CREATE INDEX IF NOT EXISTS idx_assets_file_size ON assets(file_size DESC);

            CREATE TABLE IF NOT EXISTS friends (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                remark TEXT,
                handle TEXT NOT NULL,
                avatar_color TEXT NOT NULL,
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS albums (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                description TEXT NOT NULL DEFAULT '',
                cover_asset_id TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS album_assets (
                album_id TEXT NOT NULL,
                asset_id TEXT NOT NULL,
                added_at TEXT NOT NULL,
                PRIMARY KEY (album_id, asset_id),
                FOREIGN KEY (album_id) REFERENCES albums(id) ON DELETE CASCADE,
                FOREIGN KEY (asset_id) REFERENCES assets(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS devices (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL UNIQUE,
                device_type TEXT NOT NULL,
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
            ",
        )?;

        // Idempotent column migrations for existing v0.2 databases.
        let migrations = [
            "ALTER TABLE assets ADD COLUMN is_archived INTEGER NOT NULL DEFAULT 0",
            "ALTER TABLE assets ADD COLUMN is_hidden INTEGER NOT NULL DEFAULT 0",
            "ALTER TABLE assets ADD COLUMN smart_category TEXT",
        ];
        for sql in migrations {
            let _ = conn.execute(sql, []);
        }
        let _ = conn.execute_batch(
            "CREATE INDEX IF NOT EXISTS idx_assets_archived ON assets(is_archived);
             CREATE INDEX IF NOT EXISTS idx_assets_hidden ON assets(is_hidden);
             CREATE INDEX IF NOT EXISTS idx_assets_smart_category ON assets(smart_category);",
        );

        let device_count: i64 =
            conn.query_row("SELECT COUNT(*) FROM devices", [], |row| row.get(0))?;
        if device_count == 0 {
            let now = Utc::now().to_rfc3339();
            let seeds = [
                ("我的手机", "phone"),
                ("我的电脑", "computer"),
                ("便携相机", "camera"),
            ];
            for (name, dtype) in seeds {
                conn.execute(
                    "INSERT OR IGNORE INTO devices (id, name, device_type, created_at) VALUES (?1, ?2, ?3, ?4)",
                    params![Uuid::new_v4().to_string(), name, dtype, now],
                )?;
            }
        }

        let settings_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM settings WHERE key = 'app_settings'",
            [],
            |row| row.get(0),
        )?;
        if settings_count == 0 {
            let defaults = AppSettings::default();
            let json = serde_json::to_string(&defaults).unwrap_or_else(|_| "{}".to_string());
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('app_settings', ?1)",
                params![json],
            )?;
        }

        Ok(())
    }

    fn row_to_asset(row: &rusqlite::Row<'_>) -> SqlResult<Asset> {
        let edit_json: Option<String> = row.get(30)?;
        let edit_params = edit_json.and_then(|s| serde_json::from_str::<EditParams>(&s).ok());
        Ok(Asset {
            id: row.get(0)?,
            file_path: row.get(1)?,
            file_name: row.get(2)?,
            sha256: row.get(3)?,
            media_type: row.get(4)?,
            mime_type: row.get(5)?,
            file_size: row.get(6)?,
            width: row.get(7)?,
            height: row.get(8)?,
            duration_ms: row.get(9)?,
            taken_at: row.get(10)?,
            created_at: row.get(11)?,
            camera_make: row.get(12)?,
            camera_model: row.get(13)?,
            device_tag: row.get(14)?,
            lens_model: row.get(15)?,
            iso: row.get(16)?,
            aperture: row.get(17)?,
            shutter_speed: row.get(18)?,
            focal_length: row.get(19)?,
            latitude: row.get(20)?,
            longitude: row.get(21)?,
            location_name: row.get(22)?,
            is_favorite: row.get::<_, i32>(23)? != 0,
            is_trashed: row.get::<_, i32>(24)? != 0,
            is_archived: row.get::<_, i32>(25).unwrap_or(0) != 0,
            is_hidden: row.get::<_, i32>(26).unwrap_or(0) != 0,
            smart_category: row.get(27).unwrap_or(None),
            cloud_status: row.get(28)?,
            cloud_path: row.get(29)?,
            edit_params,
        })
    }

    const ASSET_COLS: &'static str = "a.id, a.file_path, a.file_name, a.sha256, a.media_type, a.mime_type, a.file_size, a.width, a.height, a.duration_ms, a.taken_at, a.created_at, a.camera_make, a.camera_model, a.device_tag, a.lens_model, a.iso, a.aperture, a.shutter_speed, a.focal_length, a.latitude, a.longitude, a.location_name, a.is_favorite, a.is_trashed, a.is_archived, a.is_hidden, a.smart_category, a.cloud_status, a.cloud_path, a.edit_params";

    fn build_filter_sql(filter: &AssetFilterQuery) -> (String, String, Vec<SqlValue>) {
        let mut join = String::new();
        let mut clauses: Vec<String> = Vec::new();
        let mut values: Vec<SqlValue> = Vec::new();

        if let Some(ref album_id) = filter.album_id {
            if !album_id.is_empty() {
                join.push_str(" INNER JOIN album_assets aa ON aa.asset_id = a.id ");
                clauses.push("aa.album_id = ?".to_string());
                values.push(SqlValue::Text(album_id.clone()));
            }
        }

        let trashed = filter.trashed.unwrap_or(false);
        clauses.push("a.is_trashed = ?".to_string());
        values.push(SqlValue::Integer(if trashed { 1 } else { 0 }));

        if let Some(archived) = filter.archived {
            clauses.push("a.is_archived = ?".to_string());
            values.push(SqlValue::Integer(if archived { 1 } else { 0 }));
        } else if !trashed && filter.hidden != Some(true) && filter.album_id.is_none() {
            clauses.push("a.is_archived = 0".to_string());
        }

        if let Some(hidden) = filter.hidden {
            clauses.push("a.is_hidden = ?".to_string());
            values.push(SqlValue::Integer(if hidden { 1 } else { 0 }));
        } else if !trashed {
            clauses.push("a.is_hidden = 0".to_string());
        }

        if filter.favorite_only.unwrap_or(false) {
            clauses.push("a.is_favorite = 1".to_string());
        }

        if filter.has_gps.unwrap_or(false) {
            clauses.push("a.latitude IS NOT NULL AND a.longitude IS NOT NULL".to_string());
        }

        if let Some(ref mt) = filter.media_type {
            if !mt.is_empty() && mt != "all" {
                clauses.push("a.media_type = ?".to_string());
                values.push(SqlValue::Text(mt.clone()));
            }
        }

        if let Some(ref sc) = filter.smart_category {
            if !sc.is_empty() && sc != "all" {
                clauses.push("a.smart_category = ?".to_string());
                values.push(SqlValue::Text(sc.clone()));
            }
        }

        if let Some(ref fp) = filter.folder_path {
            let trimmed = fp.trim().trim_end_matches('/');
            if !trimmed.is_empty() {
                clauses.push("a.file_path LIKE ?".to_string());
                values.push(SqlValue::Text(format!("{}/%", trimmed)));
            }
        }

        if let Some(min_bytes) = filter.min_size_bytes {
            if min_bytes > 0 {
                clauses.push("a.file_size >= ?".to_string());
                values.push(SqlValue::Integer(min_bytes));
            }
        }

        if let Some(ref dt) = filter.device_tag {
            if !dt.is_empty() && dt != "all" {
                if dt == "untagged" {
                    clauses.push("(a.device_tag IS NULL OR a.device_tag = '')".to_string());
                } else {
                    clauses.push("(a.device_tag = ? OR a.camera_model = ?)".to_string());
                    values.push(SqlValue::Text(dt.clone()));
                    values.push(SqlValue::Text(dt.clone()));
                }
            }
        }

        if let Some(ref cs) = filter.cloud_status {
            if !cs.is_empty() && cs != "all" {
                clauses.push("a.cloud_status = ?".to_string());
                values.push(SqlValue::Text(cs.clone()));
            }
        }

        if let Some(ref search) = filter.search {
            let q = search.trim();
            if !q.is_empty() {
                let normalized = q.trim_start_matches('#').to_lowercase();
                if normalized == "视频" || normalized == "video" {
                    clauses.push("a.media_type = 'video'".to_string());
                } else if normalized == "动态照片" || normalized == "动态" || normalized == "live" {
                    clauses.push("a.media_type = 'live_photo'".to_string());
                } else if normalized == "收藏" || normalized == "favorite" {
                    clauses.push("a.is_favorite = 1".to_string());
                } else if normalized == "截屏" || normalized == "截图" || normalized == "screenshot" {
                    clauses.push("(a.smart_category = 'screenshots' OR LOWER(a.file_name) LIKE '%screenshot%' OR LOWER(a.file_name) LIKE '%screen_shot%' OR LOWER(a.file_name) LIKE '%截屏%' OR LOWER(a.file_name) LIKE '%截图%')".to_string());
                } else if normalized == "raw" || normalized == "原片" {
                    clauses.push("(a.smart_category = 'raw' OR LOWER(a.file_name) LIKE '%.dng' OR LOWER(a.file_name) LIKE '%.cr2' OR LOWER(a.file_name) LIKE '%.cr3' OR LOWER(a.file_name) LIKE '%.nef' OR LOWER(a.file_name) LIKE '%.arw' OR LOWER(a.file_name) LIKE '%.raf')".to_string());
                } else if normalized == "连拍" || normalized == "burst" {
                    clauses.push("(a.smart_category = 'burst' OR LOWER(a.file_name) LIKE '%burst%' OR LOWER(a.file_name) LIKE '%连拍%')".to_string());
                } else if normalized == "人像" || normalized == "portrait" {
                    clauses.push("(a.smart_category = 'portrait' OR LOWER(a.file_name) LIKE '%portrait%' OR LOWER(a.file_name) LIKE '%人像%')".to_string());
                } else {
                    let like = format!("%{}%", normalized);
                    clauses.push(
                        "(LOWER(a.file_name) LIKE ? OR LOWER(COALESCE(a.location_name, '')) LIKE ? OR LOWER(COALESCE(a.camera_model, '')) LIKE ? OR LOWER(COALESCE(a.device_tag, '')) LIKE ? OR LOWER(COALESCE(a.camera_make, '')) LIKE ? OR LOWER(a.taken_at) LIKE ?)"
                            .to_string(),
                    );
                    for _ in 0..6 {
                        values.push(SqlValue::Text(like.clone()));
                    }
                }
            }
        }

        let where_sql = if clauses.is_empty() {
            String::new()
        } else {
            format!(" WHERE {}", clauses.join(" AND "))
        };
        (join, where_sql, values)
    }

    pub fn upsert_asset(&self, asset: &Asset) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let existing: Option<String> = conn
            .query_row(
                "SELECT id FROM assets WHERE sha256 = ?1",
                params![asset.sha256],
                |row| row.get(0),
            )
            .optional()?;

        if existing.is_some() {
            return Ok(false);
        }

        let edit_json = asset
            .edit_params
            .as_ref()
            .and_then(|p| serde_json::to_string(p).ok());

        conn.execute(
            "INSERT INTO assets (
                id, file_path, file_name, sha256, media_type, mime_type, file_size,
                width, height, duration_ms, taken_at, created_at, camera_make, camera_model,
                device_tag, lens_model, iso, aperture, shutter_speed, focal_length,
                latitude, longitude, location_name, is_favorite, is_trashed,
                is_archived, is_hidden, smart_category,
                cloud_status, cloud_path, edit_params
            ) VALUES (
                ?1, ?2, ?3, ?4, ?5, ?6, ?7,
                ?8, ?9, ?10, ?11, ?12, ?13, ?14,
                ?15, ?16, ?17, ?18, ?19, ?20,
                ?21, ?22, ?23, ?24, ?25,
                ?26, ?27, ?28,
                ?29, ?30, ?31
            )",
            params![
                asset.id,
                asset.file_path,
                asset.file_name,
                asset.sha256,
                asset.media_type,
                asset.mime_type,
                asset.file_size,
                asset.width,
                asset.height,
                asset.duration_ms,
                asset.taken_at,
                asset.created_at,
                asset.camera_make,
                asset.camera_model,
                asset.device_tag,
                asset.lens_model,
                asset.iso,
                asset.aperture,
                asset.shutter_speed,
                asset.focal_length,
                asset.latitude,
                asset.longitude,
                asset.location_name,
                if asset.is_favorite { 1 } else { 0 },
                if asset.is_trashed { 1 } else { 0 },
                if asset.is_archived { 1 } else { 0 },
                if asset.is_hidden { 1 } else { 0 },
                asset.smart_category,
                asset.cloud_status,
                asset.cloud_path,
                edit_json,
            ],
        )?;
        Ok(true)
    }

    pub fn get_asset(&self, id: &str) -> SqlResult<Option<Asset>> {
        let conn = self.conn.lock().unwrap();
        let sql = format!("SELECT {} FROM assets a WHERE a.id = ?1", Self::ASSET_COLS);
        conn.query_row(&sql, params![id], Self::row_to_asset)
            .optional()
    }

    pub fn find_asset_by_sha256(&self, sha256: &str) -> SqlResult<Option<Asset>> {
        let conn = self.conn.lock().unwrap();
        let sql = format!(
            "SELECT {} FROM assets a WHERE a.sha256 = ?1",
            Self::ASSET_COLS
        );
        conn.query_row(&sql, params![sha256], Self::row_to_asset)
            .optional()
    }

    pub fn list_assets(&self, filter: &AssetFilterQuery) -> SqlResult<(Vec<Asset>, i64)> {
        let conn = self.conn.lock().unwrap();
        let (join, where_sql, values) = Self::build_filter_sql(filter);

        let count_sql = format!("SELECT COUNT(*) FROM assets a{}{}", join, where_sql);
        let total: i64 = conn.query_row(
            &count_sql,
            rusqlite::params_from_iter(values.iter()),
            |row| row.get(0),
        )?;

        let limit = filter.limit.unwrap_or(500).clamp(1, 5000);
        let offset = filter.offset.unwrap_or(0).max(0);
        let mut query_values = values;
        query_values.push(SqlValue::Integer(limit));
        query_values.push(SqlValue::Integer(offset));

        let order_sql = match filter.sort_by.as_deref() {
            Some("size_desc") => "a.file_size DESC, a.taken_at DESC",
            Some("oldest") | Some("taken_at_asc") => "a.taken_at ASC, a.created_at ASC",
            _ => "a.taken_at DESC, a.created_at DESC",
        };

        let sql = format!(
            "SELECT {} FROM assets a{}{} ORDER BY {} LIMIT ? OFFSET ?",
            Self::ASSET_COLS,
            join,
            where_sql,
            order_sql
        );
        let mut stmt = conn.prepare(&sql)?;
        let rows = stmt.query_map(rusqlite::params_from_iter(query_values.iter()), Self::row_to_asset)?;
        let mut items = Vec::new();
        for r in rows {
            items.push(r?);
        }
        Ok((items, total))
    }

    pub fn list_all_asset_ids(&self, filter: &AssetFilterQuery) -> SqlResult<Vec<String>> {
        let conn = self.conn.lock().unwrap();
        let (join, where_sql, values) = Self::build_filter_sql(filter);
        let sql = format!(
            "SELECT a.id FROM assets a{}{} ORDER BY a.taken_at DESC, a.created_at DESC",
            join, where_sql
        );
        let mut stmt = conn.prepare(&sql)?;
        let rows = stmt.query_map(rusqlite::params_from_iter(values.iter()), |row| row.get(0))?;
        let mut ids = Vec::new();
        for r in rows {
            ids.push(r?);
        }
        Ok(ids)
    }

    pub fn update_edit_params(&self, id: &str, params_obj: &EditParams) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let json = serde_json::to_string(params_obj).unwrap_or_else(|_| "{}".to_string());
        let rows = conn.execute(
            "UPDATE assets SET edit_params = ?1 WHERE id = ?2",
            params![json, id],
        )?;
        Ok(rows > 0)
    }

    pub fn batch_set_device(&self, ids: &[String], device_tag: Option<&str>) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let clean = device_tag.map(|s| s.trim()).filter(|s| !s.is_empty());
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET device_tag = ?1 WHERE id = ?2",
                params![clean, id],
            )?;
        }
        Ok(total)
    }

    pub fn batch_set_location(
        &self,
        ids: &[String],
        latitude: Option<f64>,
        longitude: Option<f64>,
        location_name: Option<&str>,
    ) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET latitude = ?1, longitude = ?2, location_name = ?3 WHERE id = ?4",
                params![latitude, longitude, location_name, id],
            )?;
        }
        Ok(total)
    }

    pub fn batch_set_favorite(&self, ids: &[String], is_favorite: bool) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let flag = if is_favorite { 1 } else { 0 };
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET is_favorite = ?1 WHERE id = ?2",
                params![flag, id],
            )?;
        }
        Ok(total)
    }

    pub fn batch_trash(&self, ids: &[String], is_trashed: bool) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let flag = if is_trashed { 1 } else { 0 };
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET is_trashed = ?1 WHERE id = ?2",
                params![flag, id],
            )?;
        }
        Ok(total)
    }

    pub fn batch_set_archived(&self, ids: &[String], is_archived: bool) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let flag = if is_archived { 1 } else { 0 };
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET is_archived = ?1 WHERE id = ?2",
                params![flag, id],
            )?;
        }
        Ok(total)
    }

    pub fn batch_set_hidden(&self, ids: &[String], is_hidden: bool) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let flag = if is_hidden { 1 } else { 0 };
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET is_hidden = ?1 WHERE id = ?2",
                params![flag, id],
            )?;
        }
        Ok(total)
    }

    pub fn batch_set_date(&self, ids: &[String], taken_at: &str) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let trimmed = taken_at.trim();
        let mut total = 0;
        for id in ids {
            total += conn.execute(
                "UPDATE assets SET taken_at = ?1 WHERE id = ?2",
                params![trimmed, id],
            )?;
        }
        Ok(total)
    }

    pub fn count_total_assets(&self) -> SqlResult<i64> {
        let conn = self.conn.lock().unwrap();
        conn.query_row("SELECT COUNT(*) FROM assets", [], |row| row.get(0))
    }

    pub fn has_assets_under_prefix(&self, prefix: &str) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let pattern = format!("{}%", prefix.trim_end_matches('/'));
        let exists: i32 = conn.query_row(
            "SELECT EXISTS(SELECT 1 FROM assets WHERE file_path LIKE ?1 LIMIT 1)",
            params![pattern],
            |row| row.get(0),
        )?;
        Ok(exists != 0)
    }

    pub fn list_trashed_ids(&self) -> SqlResult<Vec<String>> {
        let conn = self.conn.lock().unwrap();
        let mut stmt = conn.prepare("SELECT id FROM assets WHERE is_trashed = 1")?;
        let rows = stmt.query_map([], |row| row.get(0))?;
        let mut ids = Vec::new();
        for r in rows {
            ids.push(r?);
        }
        Ok(ids)
    }

    pub fn list_duplicates(&self) -> SqlResult<Vec<DuplicateGroup>> {
        let conn = self.conn.lock().unwrap();
        let mut key_stmt = conn.prepare(
            "SELECT file_size, width, height, COUNT(*) as cnt
             FROM assets
             WHERE is_trashed = 0 AND file_size > 0
             GROUP BY file_size, width, height
             HAVING cnt > 1
             ORDER BY file_size DESC
             LIMIT 100",
        )?;
        let keys: Vec<(i64, i32, i32)> = key_stmt
            .query_map([], |row| Ok((row.get(0)?, row.get(1)?, row.get(2)?)))?
            .collect::<SqlResult<Vec<_>>>()?;

        let mut groups = Vec::new();
        let asset_sql = format!(
            "SELECT {} FROM assets a WHERE a.is_trashed = 0 AND a.file_size = ?1 AND a.width = ?2 AND a.height = ?3 ORDER BY a.taken_at ASC",
            Self::ASSET_COLS
        );
        let mut asset_stmt = conn.prepare(&asset_sql)?;
        for (size, w, h) in keys {
            let assets: Vec<Asset> = asset_stmt
                .query_map(params![size, w, h], Self::row_to_asset)?
                .collect::<SqlResult<Vec<_>>>()?;
            if assets.len() >= 2 {
                groups.push(DuplicateGroup {
                    key: format!("{}_{}x{}", size, w, h),
                    size_bytes: size,
                    count: assets.len(),
                    assets,
                });
            }
        }
        Ok(groups)
    }

    pub fn list_memories(&self) -> SqlResult<Vec<MemoryCollection>> {
        let conn = self.conn.lock().unwrap();
        let mut collections = Vec::new();

        // Favorites highlight collection
        let mut fav_stmt = conn.prepare(
            "SELECT id FROM assets WHERE is_trashed = 0 AND is_hidden = 0 AND is_favorite = 1 ORDER BY taken_at DESC LIMIT 60",
        )?;
        let fav_ids: Vec<String> = fav_stmt
            .query_map([], |r| r.get(0))?
            .collect::<SqlResult<Vec<_>>>()?;
        if !fav_ids.is_empty() {
            collections.push(MemoryCollection {
                id: "mem_favorites".to_string(),
                title: "高光精选".to_string(),
                subtitle: format!("{} 项", fav_ids.len()),
                cover_id: fav_ids[0].clone(),
                count: fav_ids.len(),
                asset_ids: fav_ids,
            });
        }

        // On this month across years or top recent months
        let mut month_stmt = conn.prepare(
            "SELECT SUBSTR(taken_at, 1, 7) AS ym, COUNT(*) AS cnt
             FROM assets
             WHERE is_trashed = 0 AND is_hidden = 0 AND is_archived = 0 AND LENGTH(taken_at) >= 7
             GROUP BY ym
             HAVING cnt >= 3
             ORDER BY ym DESC
             LIMIT 12",
        )?;
        let months: Vec<(String, i64)> = month_stmt
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
            .collect::<SqlResult<Vec<_>>>()?;

        let mut ids_stmt = conn.prepare(
            "SELECT id FROM assets WHERE is_trashed = 0 AND is_hidden = 0 AND is_archived = 0 AND SUBSTR(taken_at, 1, 7) = ?1 ORDER BY taken_at DESC LIMIT 50",
        )?;
        for (ym, cnt) in months {
            let ids: Vec<String> = ids_stmt
                .query_map(params![&ym], |r| r.get(0))?
                .collect::<SqlResult<Vec<_>>>()?;
            if let Some(cover) = ids.first() {
                let parts: Vec<&str> = ym.split('-').collect();
                let title = if parts.len() == 2 {
                    format!("{}年{}月", parts[0], parts[1].trim_start_matches('0'))
                } else {
                    ym.clone()
                };
                collections.push(MemoryCollection {
                    id: format!("mem_{}", ym),
                    title,
                    subtitle: format!("{} 项", cnt),
                    cover_id: cover.clone(),
                    count: ids.len(),
                    asset_ids: ids,
                });
            }
        }
        Ok(collections)
    }

    pub fn list_friends(&self) -> SqlResult<Vec<Friend>> {
        let conn = self.conn.lock().unwrap();
        let mut stmt = conn.prepare(
            "SELECT id, name, remark, handle, avatar_color, created_at FROM friends ORDER BY created_at DESC",
        )?;
        let rows = stmt.query_map([], |row| {
            Ok(Friend {
                id: row.get(0)?,
                name: row.get(1)?,
                remark: row.get(2)?,
                handle: row.get(3)?,
                avatar_color: row.get(4)?,
                created_at: row.get(5)?,
            })
        })?;
        rows.collect()
    }

    pub fn create_friend(
        &self,
        name: &str,
        handle: &str,
        remark: Option<&str>,
    ) -> SqlResult<Friend> {
        let conn = self.conn.lock().unwrap();
        let id = Uuid::new_v4().to_string();
        let now = Utc::now().to_rfc3339();
        let palette = ["#5E5CE6", "#0A84FF", "#30D158", "#FF9F0A", "#FF375F", "#64D2FF"];
        let idx = (name.bytes().fold(0usize, |a, b| a.wrapping_add(b as usize))) % palette.len();
        let avatar_color = palette[idx].to_string();
        let clean_remark = remark.map(|s| s.trim()).filter(|s| !s.is_empty()).map(str::to_string);
        conn.execute(
            "INSERT INTO friends (id, name, remark, handle, avatar_color, created_at) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
            params![id, name.trim(), clean_remark, handle.trim(), avatar_color, now],
        )?;
        Ok(Friend {
            id,
            name: name.trim().to_string(),
            remark: clean_remark,
            handle: handle.trim().to_string(),
            avatar_color,
            created_at: now,
        })
    }

    pub fn update_friend_remark(&self, id: &str, remark: Option<&str>) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let clean = remark.map(|s| s.trim()).filter(|s| !s.is_empty());
        let rows = conn.execute(
            "UPDATE friends SET remark = ?1 WHERE id = ?2",
            params![clean, id],
        )?;
        Ok(rows > 0)
    }

    pub fn delete_friend(&self, id: &str) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let rows = conn.execute("DELETE FROM friends WHERE id = ?1", params![id])?;
        Ok(rows > 0)
    }

    pub fn update_cloud_status(
        &self,
        id: &str,
        cloud_status: &str,
        cloud_path: Option<&str>,
    ) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let rows = conn.execute(
            "UPDATE assets SET cloud_status = ?1, cloud_path = ?2 WHERE id = ?3",
            params![cloud_status, cloud_path, id],
        )?;
        Ok(rows > 0)
    }

    pub fn update_file_path(&self, id: &str, file_path: &str) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let rows = conn.execute(
            "UPDATE assets SET file_path = ?1 WHERE id = ?2",
            params![file_path, id],
        )?;
        Ok(rows > 0)
    }

    pub fn delete_asset_record(&self, id: &str) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let rows = conn.execute("DELETE FROM assets WHERE id = ?1", params![id])?;
        Ok(rows > 0)
    }

    pub fn list_folders(&self) -> SqlResult<Vec<FolderSummary>> {
        let conn = self.conn.lock().unwrap();
        let mut stmt = conn.prepare(
            "SELECT id, file_path FROM assets WHERE is_trashed = 0 ORDER BY taken_at DESC",
        )?;
        let rows = stmt.query_map([], |row| {
            Ok((row.get::<_, String>(0)?, row.get::<_, String>(1)?))
        })?;

        let mut map: std::collections::BTreeMap<String, FolderSummary> =
            std::collections::BTreeMap::new();
        for row in rows {
            let (id, file_path) = row?;
            let p = Path::new(&file_path);
            let Some(parent) = p.parent() else {
                continue;
            };
            let folder_path = parent.to_string_lossy().to_string();
            let folder_name = parent
                .file_name()
                .and_then(|n| n.to_str())
                .unwrap_or(&folder_path)
                .to_string();
            let entry = map.entry(folder_path.clone()).or_insert_with(|| FolderSummary {
                path: folder_path,
                name: folder_name,
                count: 0,
                cover_asset_id: Some(id.clone()),
            });
            entry.count += 1;
        }
        let mut folders: Vec<FolderSummary> = map.into_values().collect();
        folders.sort_by(|a, b| b.count.cmp(&a.count));
        Ok(folders)
    }

    pub fn list_albums(&self) -> SqlResult<Vec<Album>> {
        let conn = self.conn.lock().unwrap();
        let mut stmt = conn.prepare(
            "SELECT al.id, al.name, al.description,
                COALESCE(al.cover_asset_id, (
                    SELECT aa.asset_id FROM album_assets aa
                    INNER JOIN assets a ON a.id = aa.asset_id
                    WHERE aa.album_id = al.id AND a.is_trashed = 0
                    ORDER BY a.taken_at DESC LIMIT 1
                )) AS cover_id,
                (
                    SELECT COUNT(*) FROM album_assets aa
                    INNER JOIN assets a ON a.id = aa.asset_id
                    WHERE aa.album_id = al.id AND a.is_trashed = 0
                ) AS cnt,
                al.created_at, al.updated_at
            FROM albums al
            ORDER BY al.updated_at DESC",
        )?;
        let rows = stmt.query_map([], |row| {
            Ok(Album {
                id: row.get(0)?,
                name: row.get(1)?,
                description: row.get(2)?,
                cover_asset_id: row.get(3)?,
                asset_count: row.get(4)?,
                created_at: row.get(5)?,
                updated_at: row.get(6)?,
            })
        })?;
        let mut list = Vec::new();
        for r in rows {
            list.push(r?);
        }
        Ok(list)
    }

    pub fn create_album(&self, name: &str, description: &str) -> SqlResult<Album> {
        let conn = self.conn.lock().unwrap();
        let id = Uuid::new_v4().to_string();
        let now = Utc::now().to_rfc3339();
        conn.execute(
            "INSERT INTO albums (id, name, description, created_at, updated_at) VALUES (?1, ?2, ?3, ?4, ?5)",
            params![id, name.trim(), description.trim(), now, now],
        )?;
        Ok(Album {
            id,
            name: name.trim().to_string(),
            description: description.trim().to_string(),
            cover_asset_id: None,
            asset_count: 0,
            created_at: now.clone(),
            updated_at: now,
        })
    }

    pub fn delete_album(&self, id: &str) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let rows = conn.execute("DELETE FROM albums WHERE id = ?1", params![id])?;
        Ok(rows > 0)
    }

    pub fn update_album_assets(
        &self,
        album_id: &str,
        asset_ids: &[String],
        remove: bool,
    ) -> SqlResult<usize> {
        let conn = self.conn.lock().unwrap();
        let now = Utc::now().to_rfc3339();
        let mut count = 0;
        for asset_id in asset_ids {
            if remove {
                count += conn.execute(
                    "DELETE FROM album_assets WHERE album_id = ?1 AND asset_id = ?2",
                    params![album_id, asset_id],
                )?;
            } else {
                count += conn.execute(
                    "INSERT OR IGNORE INTO album_assets (album_id, asset_id, added_at) VALUES (?1, ?2, ?3)",
                    params![album_id, asset_id, now],
                )?;
            }
        }
        conn.execute(
            "UPDATE albums SET updated_at = ?1 WHERE id = ?2",
            params![now, album_id],
        )?;
        Ok(count)
    }

    pub fn list_devices(&self) -> SqlResult<Vec<DevicePreset>> {
        let conn = self.conn.lock().unwrap();
        let mut stmt = conn.prepare(
            "SELECT id, name, device_type, created_at FROM devices ORDER BY created_at ASC",
        )?;
        let rows = stmt.query_map([], |row| {
            Ok(DevicePreset {
                id: row.get(0)?,
                name: row.get(1)?,
                device_type: row.get(2)?,
                created_at: row.get(3)?,
            })
        })?;
        let mut list = Vec::new();
        for r in rows {
            list.push(r?);
        }
        Ok(list)
    }

    pub fn create_device(&self, name: &str, device_type: &str) -> SqlResult<DevicePreset> {
        let conn = self.conn.lock().unwrap();
        let id = Uuid::new_v4().to_string();
        let now = Utc::now().to_rfc3339();
        let valid_type = match device_type {
            "phone" | "camera" | "computer" | "tablet" | "drone" | "action_cam" => device_type,
            _ => "phone",
        };
        conn.execute(
            "INSERT INTO devices (id, name, device_type, created_at) VALUES (?1, ?2, ?3, ?4)",
            params![id, name.trim(), valid_type, now],
        )?;
        Ok(DevicePreset {
            id,
            name: name.trim().to_string(),
            device_type: valid_type.to_string(),
            created_at: now,
        })
    }

    pub fn delete_device(&self, id: &str) -> SqlResult<bool> {
        let conn = self.conn.lock().unwrap();
        let rows = conn.execute("DELETE FROM devices WHERE id = ?1", params![id])?;
        Ok(rows > 0)
    }

    pub fn get_settings(&self) -> SqlResult<AppSettings> {
        let conn = self.conn.lock().unwrap();
        let raw: Option<String> = conn
            .query_row(
                "SELECT value FROM settings WHERE key = 'app_settings'",
                [],
                |row| row.get(0),
            )
            .optional()?;
        if let Some(json) = raw {
            if let Ok(settings) = serde_json::from_str::<AppSettings>(&json) {
                return Ok(settings);
            }
        }
        Ok(AppSettings::default())
    }

    pub fn save_settings(&self, settings: &AppSettings) -> SqlResult<()> {
        let conn = self.conn.lock().unwrap();
        let json = serde_json::to_string(settings).unwrap_or_else(|_| "{}".to_string());
        conn.execute(
            "INSERT INTO settings (key, value) VALUES ('app_settings', ?1)
             ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            params![json],
        )?;
        Ok(())
    }

    pub fn storage_stats(&self) -> SqlResult<StorageStats> {
        let conn = self.conn.lock().unwrap();
        let local_total_bytes: i64 = conn.query_row(
            "SELECT COALESCE(SUM(file_size), 0) FROM assets WHERE is_trashed = 0 AND cloud_status IN ('local_only', 'synced')",
            [],
            |row| row.get(0),
        )?;
        let local_asset_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND cloud_status IN ('local_only', 'synced')",
            [],
            |row| row.get(0),
        )?;
        let local_only_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND cloud_status = 'local_only'",
            [],
            |row| row.get(0),
        )?;
        let synced_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND cloud_status = 'synced'",
            [],
            |row| row.get(0),
        )?;
        let cloud_only_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND cloud_status = 'cloud_only'",
            [],
            |row| row.get(0),
        )?;
        let trashed_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 1",
            [],
            |row| row.get(0),
        )?;
        let favorite_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND is_hidden = 0 AND is_favorite = 1",
            [],
            |row| row.get(0),
        )?;
        let archived_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND is_archived = 1",
            [],
            |row| row.get(0),
        )?;
        let hidden_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND is_hidden = 1",
            [],
            |row| row.get(0),
        )?;
        let video_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM assets WHERE is_trashed = 0 AND is_hidden = 0 AND media_type = 'video'",
            [],
            |row| row.get(0),
        )?;
        let duplicate_count: i64 = conn.query_row(
            "SELECT COUNT(*) FROM (
                SELECT 1 FROM assets
                WHERE is_trashed = 0 AND file_size > 0
                GROUP BY file_size, width, height
                HAVING COUNT(*) > 1
            )",
            [],
            |row| row.get(0),
        )?;

        Ok(StorageStats {
            local_total_bytes,
            local_asset_count,
            local_only_count,
            synced_count,
            cloud_only_count,
            trashed_count,
            favorite_count,
            archived_count,
            hidden_count,
            video_count,
            duplicate_count,
        })
    }
}
