import type {
  Album,
  AppSettings,
  Asset,
  AssetFilter,
  AssetListResponse,
  CloudStatus,
  DeleteScope,
  DevicePreset,
  DeviceType,
  EditParams,
  FolderSummary,
  ScanStatus,
  StorageStats,
} from './types';

function toQuery(filter: AssetFilter): string {
  const params = new URLSearchParams();
  Object.entries(filter).forEach(([k, v]) => {
    if (v !== undefined && v !== null && v !== '' && v !== 'all') {
      params.set(k, String(v));
    }
  });
  const qs = params.toString();
  return qs ? `?${qs}` : '';
}

async function request<T>(url: string, init?: RequestInit): Promise<T> {
  const res = await fetch(url, init);
  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(text || `HTTP ${res.status}`);
  }
  return res.json() as Promise<T>;
}

export const api = {
  thumbUrl: (id: string) => `/api/assets/${encodeURIComponent(id)}/thumb`,
  originalUrl: (id: string) => `/api/assets/${encodeURIComponent(id)}/original`,

  listAssets: (filter: AssetFilter = {}) =>
    request<AssetListResponse>(`/api/assets${toQuery(filter)}`),

  listAllAssetIds: (filter: AssetFilter = {}) =>
    request<{ ids: string[]; total: number }>(`/api/assets/ids${toQuery(filter)}`),

  getAsset: (id: string) => request<Asset>(`/api/assets/${encodeURIComponent(id)}`),

  saveEdit: (id: string, params: EditParams) =>
    request<{ ok: boolean }>(`/api/assets/${encodeURIComponent(id)}/edit`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(params),
    }),

  uploadFiles: async (files: FileList | File[]) => {
    const fd = new FormData();
    Array.from(files).forEach((f) => fd.append('file', f));
    return request<{ imported: number; skipped: number }>('/api/assets/upload', {
      method: 'POST',
      body: fd,
    });
  },

  batchDevice: (ids: string[], device_tag: string | null) =>
    request<{ updated: number }>('/api/assets/batch/device', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids, device_tag }),
    }),

  batchLocation: (
    ids: string[],
    payload: { latitude: number | null; longitude: number | null; location_name: string | null },
  ) =>
    request<{ updated: number }>('/api/assets/batch/location', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids, ...payload }),
    }),

  batchFavorite: (ids: string[], is_favorite: boolean) =>
    request<{ updated: number }>('/api/assets/batch/favorite', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids, is_favorite }),
    }),

  batchTrash: (ids: string[], is_trashed: boolean) =>
    request<{ updated: number }>('/api/assets/batch/trash', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids, is_trashed }),
    }),

  batchDelete: (ids: string[], scope: DeleteScope) =>
    request<{ updated: number; errors: string[] }>('/api/assets/delete', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids, scope }),
    }),

  listAlbums: () => request<Album[]>('/api/albums'),
  listFolders: () => request<FolderSummary[]>('/api/folders'),
  createAlbum: (name: string, description = '') =>
    request<Album>('/api/albums', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name, description }),
    }),
  deleteAlbum: (id: string) =>
    request<{ ok: boolean }>(`/api/albums/${encodeURIComponent(id)}`, { method: 'DELETE' }),
  updateAlbumAssets: (id: string, asset_ids: string[], remove = false) =>
    request<{ updated: number }>(`/api/albums/${encodeURIComponent(id)}/assets`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ asset_ids, remove }),
    }),

  listDevices: () => request<DevicePreset[]>('/api/devices'),
  createDevice: (name: string, device_type: DeviceType) =>
    request<DevicePreset>('/api/devices', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name, device_type }),
    }),
  deleteDevice: (id: string) =>
    request<{ ok: boolean }>(`/api/devices/${encodeURIComponent(id)}`, { method: 'DELETE' }),

  getSettings: () => request<AppSettings>('/api/settings'),
  saveSettings: (settings: AppSettings) =>
    request<AppSettings>('/api/settings', {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(settings),
    }),

  getStats: () => request<StorageStats>('/api/stats'),
  triggerScan: () => request<ScanStatus>('/api/scan', { method: 'POST' }),
  getScanStatus: () => request<ScanStatus>('/api/scan/status'),

  getCloudStatus: () => request<CloudStatus>('/api/cloud/status'),
  connectCloud: () =>
    request<{ ok: boolean; message: string }>('/api/cloud/connect', { method: 'POST' }),
  disconnectCloud: () =>
    request<{ ok: boolean; message: string }>('/api/cloud/disconnect', { method: 'POST' }),
  cloudBackup: (ids: string[]) =>
    request<{ updated: number; errors: string[] }>('/api/cloud/backup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids }),
    }),
  cloudUploadFree: (ids: string[]) =>
    request<{ updated: number; errors: string[] }>('/api/cloud/upload-free', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids }),
    }),
  cloudRecall: (ids: string[]) =>
    request<{ updated: number; errors: string[] }>('/api/cloud/recall', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ids }),
    }),
};

export function formatBytes(bytes: number): string {
  if (!bytes || bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  const idx = Math.min(Math.floor(Math.log(bytes) / Math.log(1024)), units.length - 1);
  const val = bytes / Math.pow(1024, idx);
  return `${val >= 100 || idx === 0 ? val.toFixed(0) : val.toFixed(1)} ${units[idx]}`;
}
