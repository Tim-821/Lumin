import React from 'react';
import {
  FolderOpen,
  Globe,
  Heart,
  Image as ImageIcon,
  Settings,
  Trash2,
} from 'lucide-react';
import type { CloudStatus, NavSection, StorageStats } from '../api/types';
import { formatBytes } from '../api/client';
import { t } from '../i18n/languages';

interface SidebarProps {
  lang: string;
  active: NavSection;
  onSelect: (nav: NavSection) => void;
  onOpenSettings: () => void;
  stats: StorageStats | null;
  cloud: CloudStatus | null;
  deviceName: string;
}

export const Sidebar: React.FC<SidebarProps> = ({
  lang,
  active,
  onSelect,
  onOpenSettings,
  stats,
  cloud,
  deviceName,
}) => {
  const navItems: { id: NavSection; label: string; icon: React.ReactNode; badge?: number }[] = [
    { id: 'library', label: t(lang, 'library'), icon: <ImageIcon size={17} /> },
    {
      id: 'favorites',
      label: t(lang, 'favorites'),
      icon: <Heart size={17} />,
      badge: stats?.favorite_count || undefined,
    },
    { id: 'places', label: t(lang, 'places'), icon: <Globe size={17} /> },
    { id: 'albums', label: t(lang, 'albums'), icon: <FolderOpen size={17} /> },
    {
      id: 'trash',
      label: t(lang, 'trash'),
      icon: <Trash2 size={17} />,
      badge: stats?.trashed_count || undefined,
    },
  ];

  const cloudPct =
    cloud && cloud.total_bytes > 0
      ? Math.min(100, Math.round((cloud.used_bytes / cloud.total_bytes) * 100))
      : 0;

  return (
    <aside className="sidebar">
      <div className="brand-row">
        <img src="/lumin-icon.svg" alt="LUMIN" className="brand-logo" />
        <div>
          <div className="brand-title">流明</div>
          <div className="brand-sub">LUMIN</div>
        </div>
      </div>

      <nav className="nav-list">
        {navItems.map((item) => (
          <button
            key={item.id}
            className={`nav-item ${active === item.id ? 'active' : ''}`}
            onClick={() => onSelect(item.id)}
          >
            {item.icon}
            <span style={{ flex: 1, textAlign: 'left' }}>{item.label}</span>
            {item.badge ? (
              <span style={{ fontSize: 11, opacity: 0.7 }}>{item.badge}</span>
            ) : null}
          </button>
        ))}
      </nav>

      <div className="sidebar-spacer" />

      <div className="storage-mini">
        <div className="storage-mini-row">
          <div className="storage-mini-head">
            <span>{deviceName || t(lang, 'localDevice')}</span>
            <span>{formatBytes(stats?.local_total_bytes ?? 0)}</span>
          </div>
          <div className="storage-bar">
            <div
              className="storage-bar-fill"
              style={{ width: stats && stats.local_asset_count > 0 ? '28%' : '0%' }}
            />
          </div>
        </div>

        <div className="storage-mini-row">
          <div className="storage-mini-head">
            <span>{cloud?.connected ? cloud.provider : t(lang, 'cloudStorage')}</span>
            <span>
              {cloud?.connected && cloud.total_bytes > 0
                ? `${formatBytes(cloud.used_bytes)} / ${formatBytes(cloud.total_bytes)}`
                : '未连接'}
            </span>
          </div>
          <div className="storage-bar">
            <div className="storage-bar-fill" style={{ width: `${cloudPct}%` }} />
          </div>
        </div>
      </div>

      <button className="nav-item" onClick={onOpenSettings}>
        <Settings size={17} />
        <span>{t(lang, 'settings')}</span>
      </button>
    </aside>
  );
};
