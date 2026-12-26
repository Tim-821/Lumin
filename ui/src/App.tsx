import React, { useCallback, useEffect, useRef, useState } from 'react';
import { ArrowLeft, CheckSquare, Upload } from 'lucide-react';
import type {
  Album,
  AppSettings,
  Asset,
  AssetFilter,
  CloudStatus,
  DeleteScope,
  DevicePreset,
  EditParams,
  FolderSummary,
  NavSection,
  ScanStatus,
  StorageStats,
  ZoomLevel,
} from './api/types';
import { api } from './api/client';
import { t } from './i18n/languages';
import { Sidebar } from './components/Sidebar';
import { MobileTabBar } from './components/MobileTabBar';
import { MobileAccountHub } from './components/MobileAccountHub';
import { SearchAndFilter } from './components/SearchAndFilter';
import { PhotoGrid } from './components/PhotoGrid';
import { Lightbox } from './components/Lightbox';
import { StudioEditor } from './components/StudioEditor';
import { GlobeMapView } from './components/GlobeMapView';
import { AlbumsView } from './components/AlbumsView';
import { SettingsModal } from './components/SettingsModal';

const DEFAULT_SETTINGS: AppSettings = {
  language: 'zh-CN',
  theme: 'auto',
  scan_folders: [],
  map_provider: 'vector',
  default_delete_scope: 'local_only',
  auto_backup: false,
  cloud_remote: 'gdrive',
  cloud_folder: 'Lumin',
  device_name: '本机电脑',
  account_name: '本地访客',
};

export const App: React.FC = () => {
  const [nav, setNav] = useState<NavSection>('library');
  const [activeAlbum, setActiveAlbum] = useState<Album | null>(null);
  const [filter, setFilter] = useState<AssetFilter>({});
  const [zoom, setZoom] = useState<ZoomLevel>('day');
  const [assets, setAssets] = useState<Asset[]>([]);
  const [totalCount, setTotalCount] = useState(0);
  const [albums, setAlbums] = useState<Album[]>([]);
  const [folders, setFolders] = useState<FolderSummary[]>([]);
  const [devices, setDevices] = useState<DevicePreset[]>([]);
  const [settings, setSettings] = useState<AppSettings>(DEFAULT_SETTINGS);
  const [stats, setStats] = useState<StorageStats | null>(null);
  const [cloud, setCloud] = useState<CloudStatus | null>(null);
  const [scanStatus, setScanStatus] = useState<ScanStatus | null>(null);
  const [selectMode, setSelectMode] = useState(false);
  const [selectedIds, setSelectedIds] = useState<Set<string>>(new Set());
  const [lightboxIdx, setLightboxIdx] = useState<number | null>(null);
  const [editorAsset, setEditorAsset] = useState<Asset | null>(null);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [settingsTab, setSettingsTab] = useState('general');
  const [hubOpen, setHubOpen] = useState(false);
  const [scrolledMobile, setScrolledMobile] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const showToast = useCallback((msg: string) => {
    setToast(msg);
    window.setTimeout(() => setToast((prev) => (prev === msg ? null : prev)), 2600);
  }, []);

  // Apply light/dark theme cleanly
  useEffect(() => {
    const mq = window.matchMedia('(prefers-color-scheme: dark)');
    const apply = () => {
      const dark =
        settings.theme === 'dark' || (settings.theme === 'auto' && mq.matches);
      document.documentElement.setAttribute('data-theme', dark ? 'dark' : 'light');
    };
    apply();
    mq.addEventListener('change', apply);
    return () => mq.removeEventListener('change', apply);
  }, [settings.theme]);

  const effectiveFilter = useCallback((): AssetFilter => {
    return {
      ...filter,
      favorite_only: nav === 'favorites' ? true : filter.favorite_only,
      trashed: nav === 'trash',
      album_id: activeAlbum?.id,
    };
  }, [filter, nav, activeAlbum]);

  const loadAssets = useCallback(async () => {
    try {
      const res = await api.listAssets({ ...effectiveFilter(), limit: 1000 });
      setAssets(res.items);
      setTotalCount(res.total);
    } catch (e) {
      console.error(e);
    }
  }, [effectiveFilter]);

  const loadMeta = useCallback(async () => {
    try {
      const [s, d, a, fl, st] = await Promise.all([
        api.getSettings(),
        api.listDevices(),
        api.listAlbums(),
        api.listFolders(),
        api.getStats(),
      ]);
      setSettings(s);
      setDevices(d);
      setAlbums(a);
      setFolders(fl);
      setStats(st);
    } catch (e) {
      console.error(e);
    }
  }, []);

  const loadCloud = useCallback(async () => {
    try {
      const c = await api.getCloudStatus();
      setCloud(c);
    } catch (e) {
      console.error(e);
    }
  }, []);

  useEffect(() => {
    loadMeta();
    loadCloud();
  }, [loadMeta, loadCloud]);

  useEffect(() => {
    loadAssets();
  }, [loadAssets]);

  // Poll scan progress if running
  useEffect(() => {
    if (!scanStatus?.running) return;
    const timer = window.setInterval(async () => {
      try {
        const s = await api.getScanStatus();
        setScanStatus(s);
        if (!s.running) {
          showToast(s.message || '扫描完成');
          loadAssets();
          loadMeta();
        }
      } catch {
        // ignore transient poll error
      }
    }, 1000);
    return () => window.clearInterval(timer);
  }, [scanStatus?.running, loadAssets, loadMeta, showToast]);

  // True Full-View Select-All (queries backend for ALL matching IDs, never misses unloaded items)
  const handleSelectAll = async () => {
    if (selectedIds.size >= totalCount && totalCount > 0) {
      setSelectedIds(new Set());
      return;
    }
    try {
      const res = await api.listAllAssetIds(effectiveFilter());
      setSelectedIds(new Set(res.ids));
      setSelectMode(true);
    } catch (e) {
      console.error(e);
    }
  };

  const toggleSelect = (id: string) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
    setSelectMode(true);
  };

  const handleSelectGroup = (ids: string[], select: boolean) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      ids.forEach((id) => (select ? next.add(id) : next.delete(id)));
      return next;
    });
    setSelectMode(true);
  };

  const handleImportFiles = async (files: FileList | null) => {
    if (!files || files.length === 0) return;
    try {
      const res = await api.uploadFiles(files);
      showToast(`已导入 ${res.imported} 项，跳过重复 ${res.skipped} 项`);
      await Promise.all([loadAssets(), loadMeta()]);
    } catch (e) {
      showToast(`导入失败：${(e as Error).message}`);
    }
  };

  const handleBatchDelete = async (ids: string[], scope: DeleteScope) => {
    try {
      const res = await api.batchDelete(ids, scope);
      showToast(
        res.errors.length
          ? `已处理 ${res.updated} 项，${res.errors.length} 项失败`
          : `已处理 ${res.updated} 项`,
      );
      setSelectedIds(new Set());
      setSelectMode(false);
      await Promise.all([loadAssets(), loadMeta(), loadCloud()]);
    } catch (e) {
      showToast(`删除失败：${(e as Error).message}`);
    }
  };

  const handleSaveEdit = async (assetId: string, params: EditParams) => {
    await api.saveEdit(assetId, params);
    showToast('已保存非破坏性编辑');
    await loadAssets();
  };

  const lang = settings.language;
  const pageTitle = activeAlbum
    ? activeAlbum.name
    : nav === 'library'
      ? t(lang, 'library')
      : nav === 'favorites'
        ? t(lang, 'favorites')
        : nav === 'places'
          ? t(lang, 'places')
          : nav === 'albums'
            ? t(lang, 'albums')
            : t(lang, 'trash');

  return (
    <div className="lumin-app">
      <input
        ref={fileInputRef}
        type="file"
        multiple
        accept="image/*,video/*"
        style={{ display: 'none' }}
        onChange={(e) => {
          handleImportFiles(e.target.files);
          e.target.value = '';
        }}
      />

      <Sidebar
        lang={lang}
        active={nav}
        onSelect={(n) => {
          setNav(n);
          setActiveAlbum(null);
          setSelectMode(false);
          setSelectedIds(new Set());
        }}
        onOpenSettings={() => {
          setSettingsTab('general');
          setSettingsOpen(true);
        }}
        stats={stats}
        cloud={cloud}
        deviceName={settings.device_name}
      />

      <main className="main-pane">
        {nav === 'places' ? (
          <GlobeMapView
            assets={assets}
            initialMode={settings.map_provider}
            onBack={() => setNav('library')}
            onOpenLightbox={(a) => {
              const i = assets.findIndex((x) => x.id === a.id);
              if (i >= 0) setLightboxIdx(i);
            }}
          />
        ) : (
          <>
            <header className="topbar">
              <div className={`topbar-left ${scrolledMobile ? 'scrolled-mobile' : ''}`}>
                {activeAlbum ? (
                  <button
                    className="icon-circle-btn"
                    onClick={() => setActiveAlbum(null)}
                    title="返回相簿"
                  >
                    <ArrowLeft size={16} />
                  </button>
                ) : (
                  <button
                    className="mobile-avatar-btn"
                    onClick={() => setHubOpen(true)}
                    title="账号与云服务"
                  >
                    {(settings.account_name || 'L').slice(0, 1).toUpperCase()}
                  </button>
                )}
                <h1 className="page-title">{pageTitle}</h1>
                {nav !== 'albums' && <span className="page-count">{totalCount}</span>}
              </div>

              {nav !== 'albums' && (
                <div className="topbar-actions">
                  <div className="zoom-bar">
                    {(
                      [
                        { id: 'year', label: '年' },
                        { id: 'month', label: '月' },
                        { id: 'day', label: '日' },
                        { id: 'dense', label: '紧凑' },
                      ] as const
                    ).map((z) => (
                      <button
                        key={z.id}
                        className={`zoom-btn ${zoom === z.id ? 'active' : ''}`}
                        onClick={() => setZoom(z.id)}
                      >
                        {z.label}
                      </button>
                    ))}
                  </div>

                  <SearchAndFilter
                    lang={lang}
                    filter={filter}
                    onChangeFilter={setFilter}
                    devices={devices}
                  />

                  <button
                    className={`icon-circle-btn ${selectMode ? 'active' : ''}`}
                    onClick={() => {
                      if (selectMode) {
                        setSelectMode(false);
                        setSelectedIds(new Set());
                      } else {
                        setSelectMode(true);
                      }
                    }}
                    title={t(lang, 'select')}
                  >
                    <CheckSquare size={15} />
                  </button>

                  <button
                    className="icon-circle-btn"
                    onClick={() => fileInputRef.current?.click()}
                    title={t(lang, 'upload')}
                  >
                    <Upload size={15} />
                  </button>
                </div>
              )}
            </header>

            {nav === 'albums' && !activeAlbum ? (
              <AlbumsView
                albums={albums}
                folders={folders}
                onOpenAlbum={(al) => setActiveAlbum(al)}
                onCreateAlbum={async (name) => {
                  await api.createAlbum(name);
                  showToast(`已创建相簿「${name}」`);
                  loadMeta();
                }}
                onDeleteAlbum={async (id) => {
                  await api.deleteAlbum(id);
                  loadMeta();
                }}
                onOpenFolder={(f) => {
                  setFilter({ search: f.name });
                  setNav('library');
                }}
              />
            ) : (
              <PhotoGrid
                lang={lang}
                assets={assets}
                totalCount={totalCount}
                zoom={zoom}
                selectMode={selectMode}
                selectedIds={selectedIds}
                devices={devices}
                defaultDeleteScope={settings.default_delete_scope}
                onToggleSelect={toggleSelect}
                onSelectGroup={handleSelectGroup}
                onSelectAll={handleSelectAll}
                onClearSelection={() => {
                  setSelectMode(false);
                  setSelectedIds(new Set());
                }}
                onOpenLightbox={(a) => {
                  const i = assets.findIndex((x) => x.id === a.id);
                  if (i >= 0) setLightboxIdx(i);
                }}
                onBatchDevice={async (ids, tag) => {
                  await api.batchDevice(ids, tag);
                  showToast(tag ? `已标注设备：${tag}` : '已清除设备标签');
                  loadAssets();
                }}
                onBatchFavorite={async (ids, fav) => {
                  await api.batchFavorite(ids, fav);
                  showToast(fav ? '已加入收藏' : '已取消收藏');
                  loadAssets();
                  loadMeta();
                }}
                onBatchDelete={handleBatchDelete}
                onBatchBackup={async (ids) => {
                  const res = await api.cloudBackup(ids);
                  showToast(
                    res.errors.length
                      ? `备份 ${res.updated} 项，失败 ${res.errors.length} 项`
                      : `已备份 ${res.updated} 项到云端`,
                  );
                  loadAssets();
                  loadCloud();
                }}
                onImportClick={() => fileInputRef.current?.click()}
                onScrollChange={setScrolledMobile}
              />
            )}
          </>
        )}
      </main>

      <MobileTabBar
        lang={lang}
        active={nav}
        hidden={lightboxIdx !== null || editorAsset !== null || selectMode}
        onSelect={(n) => {
          setNav(n);
          setActiveAlbum(null);
        }}
      />

      <MobileAccountHub
        open={hubOpen}
        onClose={() => setHubOpen(false)}
        settings={settings}
        stats={stats}
        cloud={cloud}
        onOpenSettings={(tab) => {
          setSettingsTab(tab || 'general');
          setSettingsOpen(true);
        }}
        onOpenTrash={() => setNav('trash')}
      />

      {lightboxIdx !== null && assets[lightboxIdx] && (
        <Lightbox
          assets={assets}
          index={lightboxIdx}
          devices={devices}
          defaultDeleteScope={settings.default_delete_scope}
          onChangeIndex={setLightboxIdx}
          onClose={() => setLightboxIdx(null)}
          onToggleFavorite={async (a) => {
            await api.batchFavorite([a.id], !a.is_favorite);
            await Promise.all([loadAssets(), loadMeta()]);
          }}
          onOpenEditor={(a) => setEditorAsset(a)}
          onSetDevice={async (a, tag) => {
            await api.batchDevice([a.id], tag);
            showToast(tag ? `已设置设备：${tag}` : '已清除设备标签');
            loadAssets();
          }}
          onDelete={async (a, scope) => {
            await handleBatchDelete([a.id], scope);
            setLightboxIdx(null);
          }}
        />
      )}

      {editorAsset && (
        <StudioEditor
          asset={editorAsset}
          onClose={() => setEditorAsset(null)}
          onSave={handleSaveEdit}
        />
      )}

      <SettingsModal
        open={settingsOpen}
        initialTab={settingsTab}
        onClose={() => setSettingsOpen(false)}
        settings={settings}
        onSaveSettings={async (next) => {
          const saved = await api.saveSettings(next);
          setSettings(saved);
          showToast('设置已保存');
        }}
        devices={devices}
        onCreateDevice={async (name, dtype) => {
          await api.createDevice(name, dtype);
          loadMeta();
        }}
        onDeleteDevice={async (id) => {
          await api.deleteDevice(id);
          loadMeta();
        }}
        stats={stats}
        cloud={cloud}
        scanStatus={scanStatus}
        onTriggerScan={async () => {
          const st = await api.triggerScan();
          setScanStatus(st);
        }}
        onRefreshCloud={loadCloud}
        onConnectCloud={async () => {
          try {
            const res = await api.connectCloud();
            showToast(res.message);
          } catch (e) {
            showToast((e as Error).message);
          }
        }}
        onDisconnectCloud={async () => {
          try {
            const res = await api.disconnectCloud();
            showToast(res.message);
            loadCloud();
          } catch (e) {
            showToast((e as Error).message);
          }
        }}
      />

      {toast && <div className="toast-msg">{toast}</div>}
    </div>
  );
};
