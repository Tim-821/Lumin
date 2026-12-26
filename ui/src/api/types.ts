export interface EditParams {
  brightness: number;
  exposure: number;
  contrast: number;
  highlights: number;
  shadows: number;
  saturation: number;
  warmth: number;
  sharpness: number;
  filter: 'original' | 'vivid' | 'film' | 'warm' | 'cool' | 'bw' | 'fade';
  rotate_deg: number;
  flip_h: boolean;
  flip_v: boolean;
  crop_aspect: 'free' | '1:1' | '4:3' | '16:9';
}

export const DEFAULT_EDIT_PARAMS: EditParams = {
  brightness: 0,
  exposure: 0,
  contrast: 0,
  highlights: 0,
  shadows: 0,
  saturation: 0,
  warmth: 0,
  sharpness: 0,
  filter: 'original',
  rotate_deg: 0,
  flip_h: false,
  flip_v: false,
  crop_aspect: 'free',
};

export interface Asset {
  id: string;
  file_path: string;
  file_name: string;
  sha256: string;
  media_type: 'photo' | 'video' | 'live_photo';
  mime_type: string;
  file_size: number;
  width: number;
  height: number;
  duration_ms: number | null;
  taken_at: string;
  created_at: string;
  camera_make: string | null;
  camera_model: string | null;
  device_tag: string | null;
  lens_model: string | null;
  iso: string | null;
  aperture: string | null;
  shutter_speed: string | null;
  focal_length: string | null;
  latitude: number | null;
  longitude: number | null;
  location_name: string | null;
  is_favorite: boolean;
  is_trashed: boolean;
  cloud_status: 'local_only' | 'synced' | 'cloud_only';
  cloud_path: string | null;
  edit_params: EditParams | null;
}

export interface AssetFilter {
  search?: string;
  media_type?: string;
  device_tag?: string;
  cloud_status?: string;
  favorite_only?: boolean;
  trashed?: boolean;
  has_gps?: boolean;
  album_id?: string;
  limit?: number;
  offset?: number;
}

export interface AssetListResponse {
  items: Asset[];
  total: number;
}

export interface Album {
  id: string;
  name: string;
  description: string;
  cover_asset_id: string | null;
  asset_count: number;
  created_at: string;
  updated_at: string;
}

export interface FolderSummary {
  path: string;
  name: string;
  count: number;
  cover_asset_id: string | null;
}

export type DeviceType = 'phone' | 'camera' | 'computer' | 'tablet' | 'drone' | 'action_cam';

export interface DevicePreset {
  id: string;
  name: string;
  device_type: DeviceType;
  created_at: string;
}

export type DeleteScope = 'local_only' | 'cloud_only' | 'all';

export interface AppSettings {
  language: string;
  theme: 'auto' | 'light' | 'dark';
  scan_folders: string[];
  map_provider: 'vector' | 'satellite' | 'grid';
  default_delete_scope: DeleteScope;
  auto_backup: boolean;
  cloud_remote: string;
  cloud_folder: string;
  device_name: string;
  account_name: string;
}

export interface StorageStats {
  local_total_bytes: number;
  local_asset_count: number;
  local_only_count: number;
  synced_count: number;
  cloud_only_count: number;
  trashed_count: number;
  favorite_count: number;
}

export interface CloudStatus {
  installed: boolean;
  connected: boolean;
  provider: string;
  remote: string;
  used_bytes: number;
  total_bytes: number;
  free_bytes: number;
  synced_count: number;
  cloud_only_count: number;
  local_only_count: number;
  local_total_bytes: number;
  local_asset_count: number;
  message: string | null;
}

export interface ScanStatus {
  running: boolean;
  scanned: number;
  added: number;
  skipped: number;
  errors: number;
  last_finished_at: string | null;
  message: string | null;
}

export type NavSection = 'library' | 'favorites' | 'places' | 'albums' | 'trash';
export type ZoomLevel = 'year' | 'month' | 'day' | 'dense';
