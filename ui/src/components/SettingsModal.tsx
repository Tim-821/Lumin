import React, { useState } from 'react';
import {
  Camera,
  Check,
  ChevronDown,
  Cloud,
  FolderPlus,
  Globe,
  HardDrive,
  Info,
  Plus,
  RefreshCw,
  SlidersHorizontal,
  Smartphone,
  Trash2,
  X,
} from 'lucide-react';
import type {
  AppSettings,
  CloudStatus,
  DeleteScope,
  DevicePreset,
  DeviceType,
  ScanStatus,
  StorageStats,
} from '../api/types';
import { formatBytes } from '../api/client';
import { LANGUAGES, t } from '../i18n/languages';

interface SettingsModalProps {
  open: boolean;
  initialTab?: string;
  onClose: () => void;
  settings: AppSettings;
  onSaveSettings: (next: AppSettings) => Promise<void>;
  devices: DevicePreset[];
  onCreateDevice: (name: string, type: DeviceType) => Promise<void>;
  onDeleteDevice: (id: string) => Promise<void>;
  stats: StorageStats | null;
  cloud: CloudStatus | null;
  scanStatus: ScanStatus | null;
  onTriggerScan: () => Promise<void>;
  onRefreshCloud: () => Promise<void>;
  onConnectCloud: () => Promise<void>;
  onDisconnectCloud: () => Promise<void>;
}

const DEVICE_TYPES: { id: DeviceType; label: string }[] = [
  { id: 'phone', label: '手机' },
  { id: 'camera', label: '相机' },
  { id: 'computer', label: '电脑' },
  { id: 'tablet', label: '平板' },
  { id: 'drone', label: '无人机' },
  { id: 'action_cam', label: '运动相机' },
];

export const SettingsModal: React.FC<SettingsModalProps> = ({
  open,
  initialTab = 'general',
  onClose,
  settings,
  onSaveSettings,
  devices,
  onCreateDevice,
  onDeleteDevice,
  stats,
  cloud,
  scanStatus,
  onTriggerScan,
  onRefreshCloud,
  onConnectCloud,
  onDisconnectCloud,
}) => {
  const [tab, setTab] = useState(initialTab);
  const [langExpanded, setLangExpanded] = useState(false);
  const [newFolder, setNewFolder] = useState('');
  const [newDevName, setNewDevName] = useState('');
  const [newDevType, setNewDevType] = useState<DeviceType>('phone');

  if (!open) return null;
  const lang = settings.language;
  const currentLangObj = LANGUAGES.find((l) => l.code === lang) || LANGUAGES[0];

  const tabs = [
    { id: 'general', label: t(lang, 'general'), icon: <SlidersHorizontal size={15} /> },
    { id: 'devices', label: t(lang, 'device'), icon: <Smartphone size={15} /> },
    { id: 'cloud', label: t(lang, 'cloudAndStorage'), icon: <Cloud size={15} /> },
    { id: 'map', label: t(lang, 'map'), icon: <Globe size={15} /> },
    { id: 'about', label: t(lang, 'about'), icon: <Info size={15} /> },
  ];

  const cloudPct =
    cloud && cloud.total_bytes > 0
      ? Math.min(100, Math.round((cloud.used_bytes / cloud.total_bytes) * 100))
      : 0;

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="settings-modal" onClick={(e) => e.stopPropagation()}>
        <nav className="settings-nav">
          {tabs.map((item) => (
            <button
              key={item.id}
              className={`nav-item ${tab === item.id ? 'active' : ''}`}
              onClick={() => setTab(item.id)}
            >
              {item.icon}
              <span>{item.label}</span>
            </button>
          ))}
        </nav>

        <div className="settings-body">
          <div className="settings-head">
            <h2>{tabs.find((x) => x.id === tab)?.label}</h2>
            <button className="icon-circle-btn" onClick={onClose} aria-label="Close">
              <X size={16} />
            </button>
          </div>

          {tab === 'general' && (
            <>
              <div className="settings-card">
                <button
                  className="settings-row"
                  style={{ width: '100%' }}
                  onClick={() => setLangExpanded((v) => !v)}
                >
                  <div style={{ textAlign: 'left' }}>
                    <div className="settings-label">{t(lang, 'language')}</div>
                    <div className="settings-desc">{currentLangObj.native}</div>
                  </div>
                  <ChevronDown
                    size={16}
                    style={{ transform: langExpanded ? 'rotate(180deg)' : 'none', transition: 'transform 0.15s' }}
                  />
                </button>
                {langExpanded && (
                  <div className="lang-scroll-list">
                    {LANGUAGES.map((l) => (
                      <button
                        key={l.code}
                        className={`lang-option ${lang === l.code ? 'active' : ''}`}
                        onClick={() => {
                          onSaveSettings({ ...settings, language: l.code });
                          setLangExpanded(false);
                        }}
                      >
                        <span>{l.native}</span>
                        {lang === l.code && <Check size={13} />}
                      </button>
                    ))}
                  </div>
                )}

                <div className="pop-divider" />

                <div className="settings-row">
                  <div className="settings-label">{t(lang, 'theme')}</div>
                  <div className="zoom-bar">
                    {(
                      [
                        { id: 'auto', label: '自动' },
                        { id: 'light', label: '浅色' },
                        { id: 'dark', label: '深色' },
                      ] as const
                    ).map((opt) => (
                      <button
                        key={opt.id}
                        className={`zoom-btn ${settings.theme === opt.id ? 'active' : ''}`}
                        onClick={() => onSaveSettings({ ...settings, theme: opt.id })}
                      >
                        {opt.label}
                      </button>
                    ))}
                  </div>
                </div>
              </div>

              <div className="settings-card">
                <div className="settings-row">
                  <div>
                    <div className="settings-label">{t(lang, 'scanFolders')}</div>
                    <div className="settings-desc">
                      {scanStatus?.running
                        ? `扫描中：已处理 ${scanStatus.scanned} 项`
                        : scanStatus?.message || '自动去重并提取 EXIF / GPS'}
                    </div>
                  </div>
                  <button className="pill-btn primary" onClick={onTriggerScan} disabled={scanStatus?.running}>
                    <RefreshCw size={13} /> {t(lang, 'scanNow')}
                  </button>
                </div>

                {settings.scan_folders.map((folder) => (
                  <div className="settings-row" key={folder} style={{ minHeight: 28 }}>
                    <span className="settings-desc" style={{ wordBreak: 'break-all' }}>
                      {folder}
                    </span>
                    <button
                      onClick={() =>
                        onSaveSettings({
                          ...settings,
                          scan_folders: settings.scan_folders.filter((f) => f !== folder),
                        })
                      }
                    >
                      <Trash2 size={14} style={{ opacity: 0.6 }} />
                    </button>
                  </div>
                ))}

                <div style={{ display: 'flex', gap: 8 }}>
                  <input
                    className="text-input"
                    style={{ flex: 1 }}
                    placeholder="添加本地照片目录路径…"
                    value={newFolder}
                    onChange={(e) => setNewFolder(e.target.value)}
                  />
                  <button
                    className="pill-btn"
                    onClick={() => {
                      const clean = newFolder.trim();
                      if (!clean || settings.scan_folders.includes(clean)) return;
                      onSaveSettings({
                        ...settings,
                        scan_folders: [...settings.scan_folders, clean],
                      });
                      setNewFolder('');
                    }}
                  >
                    <FolderPlus size={14} /> 添加
                  </button>
                </div>
              </div>
            </>
          )}

          {tab === 'devices' && (
            <>
              <div className="settings-card">
                <div className="settings-desc">
                  预设拍摄设备后，可在图库多选或大图详情中快速标注照片来源。
                </div>
                <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                  <input
                    className="text-input"
                    style={{ flex: 1, minWidth: 150 }}
                    placeholder="设备名称（如：S23 Ultra / 富士 X-T5）"
                    value={newDevName}
                    onChange={(e) => setNewDevName(e.target.value)}
                  />
                  <select
                    className="text-input"
                    value={newDevType}
                    onChange={(e) => setNewDevType(e.target.value as DeviceType)}
                  >
                    {DEVICE_TYPES.map((dt) => (
                      <option key={dt.id} value={dt.id}>
                        {dt.label}
                      </option>
                    ))}
                  </select>
                  <button
                    className="pill-btn primary"
                    onClick={async () => {
                      const clean = newDevName.trim();
                      if (!clean) return;
                      await onCreateDevice(clean, newDevType);
                      setNewDevName('');
                    }}
                  >
                    <Plus size={14} /> 添加
                  </button>
                </div>
              </div>

              <div className="settings-card">
                {devices.map((d) => (
                  <div className="settings-row" key={d.id}>
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
                      <Camera size={15} style={{ opacity: 0.7 }} />
                      <span className="settings-label">{d.name}</span>
                      <span className="settings-desc">
                        {DEVICE_TYPES.find((x) => x.id === d.device_type)?.label || d.device_type}
                      </span>
                    </span>
                    <button onClick={() => onDeleteDevice(d.id)} title="删除设备">
                      <Trash2 size={14} style={{ opacity: 0.6 }} />
                    </button>
                  </div>
                ))}
              </div>
            </>
          )}

          {tab === 'cloud' && (
            <>
              {/* Strictly separated Local Peer Device */}
              <div className="settings-card">
                <div className="settings-row">
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8, fontWeight: 620 }}>
                    <HardDrive size={16} /> 本地设备（与手机同级）
                  </span>
                  <span className="settings-desc">{settings.device_name}</span>
                </div>
                <div className="settings-row" style={{ minHeight: 24 }}>
                  <span className="settings-desc">已索引照片/视频</span>
                  <span style={{ fontWeight: 600 }}>
                    {stats?.local_asset_count ?? 0} 项 · {formatBytes(stats?.local_total_bytes ?? 0)}
                  </span>
                </div>
              </div>

              {/* Strictly separated Third-Party Cloud */}
              <div className="settings-card">
                <div className="settings-row">
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8, fontWeight: 620 }}>
                    <Cloud size={16} /> 云端存储（{cloud?.provider || 'Google Drive'}）
                  </span>
                  <div style={{ display: 'flex', gap: 6 }}>
                    {cloud?.connected ? (
                      <button className="pill-btn" onClick={onDisconnectCloud}>
                        断开连接
                      </button>
                    ) : (
                      <button className="pill-btn primary" onClick={onConnectCloud}>
                        一键连接 Google Drive
                      </button>
                    )}
                    <button className="pill-btn" onClick={onRefreshCloud}>
                      <RefreshCw size={13} /> 刷新
                    </button>
                  </div>
                </div>
                {cloud?.connected && cloud.total_bytes > 0 ? (
                  <>
                    <div className="storage-bar">
                      <div className="storage-bar-fill" style={{ width: `${cloudPct}%` }} />
                    </div>
                    <div className="settings-row" style={{ minHeight: 20 }}>
                      <span className="settings-desc">
                        已用 {formatBytes(cloud.used_bytes)} / {formatBytes(cloud.total_bytes)}
                      </span>
                      <span className="settings-desc">
                        双端 {cloud.synced_count} · 仅云 {cloud.cloud_only_count} · 仅本地{' '}
                        {cloud.local_only_count}
                      </span>
                    </div>
                  </>
                ) : (
                  <div className="settings-desc">{cloud?.message || '未连接第三方云盘'}</div>
                )}

                <div className="pop-divider" />

                <div className="settings-row">
                  <div>
                    <div className="settings-label">默认删除范围</div>
                    <div className="settings-desc">执行删除时的默认推荐选项</div>
                  </div>
                  <select
                    className="text-input"
                    value={settings.default_delete_scope}
                    onChange={(e) =>
                      onSaveSettings({
                        ...settings,
                        default_delete_scope: e.target.value as DeleteScope,
                      })
                    }
                  >
                    <option value="local_only">仅删除本地</option>
                    <option value="cloud_only">仅删除云端</option>
                    <option value="all">两端同时删除</option>
                  </select>
                </div>

                <div className="settings-row">
                  <div className="settings-label">rclone 远端名称</div>
                  <input
                    className="text-input"
                    style={{ width: 150 }}
                    value={settings.cloud_remote}
                    onChange={(e) =>
                      onSaveSettings({ ...settings, cloud_remote: e.target.value })
                    }
                  />
                </div>
              </div>
            </>
          )}

          {tab === 'map' && (
            <div className="settings-card">
              <div className="settings-row">
                <div>
                  <div className="settings-label">默认 3D 地球底图</div>
                  <div className="settings-desc">矢量底图使用 WGS-84，高德卫星自动纠偏 GCJ-02</div>
                </div>
                <select
                  className="text-input"
                  value={settings.map_provider}
                  onChange={(e) =>
                    onSaveSettings({
                      ...settings,
                      map_provider: e.target.value as AppSettings['map_provider'],
                    })
                  }
                >
                  <option value="vector">3D 矢量地球</option>
                  <option value="satellite">卫星地球（GCJ-02）</option>
                  <option value="grid">地点网格</option>
                </select>
              </div>
            </div>
          )}

          {tab === 'about' && (
            <div className="settings-card">
              <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                <img src="/lumin-icon.svg" alt="LUMIN" style={{ width: 42, height: 42, borderRadius: 10 }} />
                <div>
                  <div style={{ fontSize: 16, fontWeight: 680 }}>流明 · LUMIN v0.1.0</div>
                  <div className="settings-desc">本地优先 · Rust 核心引擎 · 可插拔云端</div>
                </div>
              </div>
              <div className="pop-divider" />
              <div className="settings-desc" style={{ lineHeight: 1.6 }}>
                无 Docker、无强制账号绑定，所有原图与元数据始终掌握在你自己手中。可按需接入 Google Drive、NAS 或 S3 存储。
              </div>
              <div className="settings-desc">开源协议：MIT License</div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
