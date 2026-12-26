import React from 'react';
import { Cloud, HardDrive, Settings, Trash2, X } from 'lucide-react';
import type { AppSettings, CloudStatus, StorageStats } from '../api/types';
import { formatBytes } from '../api/client';
import { t } from '../i18n/languages';

interface MobileAccountHubProps {
  open: boolean;
  onClose: () => void;
  settings: AppSettings;
  stats: StorageStats | null;
  cloud: CloudStatus | null;
  onOpenSettings: (tab?: string) => void;
  onOpenTrash: () => void;
}

export const MobileAccountHub: React.FC<MobileAccountHubProps> = ({
  open,
  onClose,
  settings,
  stats,
  cloud,
  onOpenSettings,
  onOpenTrash,
}) => {
  if (!open) return null;
  const lang = settings.language;
  const initial = (settings.account_name || 'L').slice(0, 1).toUpperCase();
  const cloudPct =
    cloud && cloud.total_bytes > 0
      ? Math.min(100, Math.round((cloud.used_bytes / cloud.total_bytes) * 100))
      : 0;

  return (
    <div className="hub-backdrop" onClick={onClose}>
      <div className="hub-drawer" onClick={(e) => e.stopPropagation()}>
        <div className="settings-head">
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <img src="/lumin-icon.svg" alt="LUMIN" className="brand-logo" />
            <span style={{ fontWeight: 680 }}>流明 · LUMIN</span>
          </div>
          <button className="icon-circle-btn" onClick={onClose} aria-label="Close">
            <X size={16} />
          </button>
        </div>

        <div className="hub-account-card">
          <div className="hub-avatar">{initial}</div>
          <div style={{ minWidth: 0 }}>
            <div style={{ fontWeight: 650, fontSize: 15 }}>
              {settings.account_name || '本地访客'}
            </div>
            <div className="settings-desc">本地优先 · 零锁定</div>
          </div>
        </div>

        {/* Strictly separated Local Peer Device */}
        <div className="settings-card">
          <div className="settings-row" style={{ minHeight: 24 }}>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 7, fontWeight: 600 }}>
              <HardDrive size={15} /> {settings.device_name || t(lang, 'localDevice')}
            </span>
            <span className="settings-desc">本地</span>
          </div>
          <div className="settings-row" style={{ minHeight: 20 }}>
            <span className="settings-desc">已索引 {stats?.local_asset_count ?? 0} 项</span>
            <span style={{ fontSize: 12.5, fontWeight: 600 }}>
              {formatBytes(stats?.local_total_bytes ?? 0)}
            </span>
          </div>
        </div>

        {/* Strictly separated Third-Party Cloud Storage */}
        <div className="settings-card">
          <div className="settings-row" style={{ minHeight: 24 }}>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 7, fontWeight: 600 }}>
              <Cloud size={15} /> {cloud?.provider || 'Google Drive'}
            </span>
            <span className="settings-desc">{cloud?.connected ? '已连接' : '未连接'}</span>
          </div>
          {cloud?.connected && cloud.total_bytes > 0 ? (
            <>
              <div className="storage-bar">
                <div className="storage-bar-fill" style={{ width: `${cloudPct}%` }} />
              </div>
              <div className="settings-row" style={{ minHeight: 20 }}>
                <span className="settings-desc">
                  {formatBytes(cloud.used_bytes)} / {formatBytes(cloud.total_bytes)}
                </span>
                <span className="settings-desc">
                  双端 {cloud.synced_count} · 仅云 {cloud.cloud_only_count}
                </span>
              </div>
            </>
          ) : (
            <div className="settings-desc">
              {cloud?.message || '连接 Google Drive / NAS / S3 开启原图备份'}
            </div>
          )}
          <button
            className="pill-btn"
            style={{ width: '100%', justifyContent: 'center' }}
            onClick={() => {
              onClose();
              onOpenSettings('cloud');
            }}
          >
            管理云端服务
          </button>
        </div>

        <div className="pop-divider" />

        <button
          className="pop-row"
          onClick={() => {
            onClose();
            onOpenTrash();
          }}
        >
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 9 }}>
            <Trash2 size={16} /> {t(lang, 'trash')}
          </span>
          <span className="settings-desc">{stats?.trashed_count ?? 0}</span>
        </button>

        <button
          className="pop-row"
          onClick={() => {
            onClose();
            onOpenSettings('general');
          }}
        >
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 9 }}>
            <Settings size={16} /> {t(lang, 'settings')}
          </span>
        </button>
      </div>
    </div>
  );
};
