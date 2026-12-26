import React, { useMemo, useRef, useState } from 'react';
import {
  Check,
  Cloud,
  CloudOff,
  Heart,
  Maximize2,
  Play,
  Radio,
  Smartphone,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import type { Asset, DeleteScope, DevicePreset, ZoomLevel } from '../api/types';
import { api } from '../api/client';
import { t } from '../i18n/languages';
import { buildCssFilter } from '../utils/coords';
import { CloudCheckIcon } from './CloudCheckIcon';

interface PhotoGridProps {
  lang: string;
  assets: Asset[];
  totalCount: number;
  zoom: ZoomLevel;
  selectMode: boolean;
  selectedIds: Set<string>;
  devices: DevicePreset[];
  defaultDeleteScope: DeleteScope;
  onToggleSelect: (id: string) => void;
  onSelectGroup: (ids: string[], selected: boolean) => void;
  onSelectAll: () => void;
  onClearSelection: () => void;
  onOpenLightbox: (asset: Asset) => void;
  onBatchDevice: (ids: string[], deviceTag: string | null) => Promise<void>;
  onBatchFavorite: (ids: string[], fav: boolean) => Promise<void>;
  onBatchDelete: (ids: string[], scope: DeleteScope) => Promise<void>;
  onBatchBackup: (ids: string[]) => Promise<void>;
  onImportClick: () => void;
  onScrollChange?: (scrolled: boolean) => void;
}

function formatDateHeader(iso: string, zoom: ZoomLevel): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso.slice(0, 10);
  const y = d.getFullYear();
  const m = d.getMonth() + 1;
  const day = d.getDate();
  if (zoom === 'year') return `${y} 年`;
  if (zoom === 'month') return `${y} 年 ${m} 月`;
  return `${y} 年 ${m} 月 ${day} 日`;
}

function groupKey(iso: string, zoom: ZoomLevel): string {
  if (zoom === 'year') return iso.slice(0, 4);
  if (zoom === 'month') return iso.slice(0, 7);
  return iso.slice(0, 10);
}

function formatDuration(ms: number | null): string {
  if (!ms || ms <= 0) return '';
  const totalSec = Math.round(ms / 1000);
  const min = Math.floor(totalSec / 60);
  const sec = totalSec % 60;
  return `${min}:${sec < 10 ? '0' : ''}${sec}`;
}

export const PhotoGrid: React.FC<PhotoGridProps> = ({
  lang,
  assets,
  totalCount,
  zoom,
  selectMode,
  selectedIds,
  devices,
  defaultDeleteScope,
  onToggleSelect,
  onSelectGroup,
  onSelectAll,
  onClearSelection,
  onOpenLightbox,
  onBatchDevice,
  onBatchFavorite,
  onBatchDelete,
  onBatchBackup,
  onImportClick,
  onScrollChange,
}) => {
  const [devicePopOpen, setDevicePopOpen] = useState(false);
  const [deletePopOpen, setDeletePopOpen] = useState(false);
  const longPressRef = useRef<number | null>(null);
  const movedRef = useRef(false);

  const groups = useMemo(() => {
    const map = new Map<string, { label: string; items: Asset[] }>();
    for (const a of assets) {
      const k = groupKey(a.taken_at, zoom);
      let g = map.get(k);
      if (!g) {
        g = { label: formatDateHeader(a.taken_at, zoom), items: [] };
        map.set(k, g);
      }
      g.items.push(a);
    }
    return Array.from(map.entries());
  }, [assets, zoom]);

  const cancelLongPress = () => {
    if (longPressRef.current !== null) {
      window.clearTimeout(longPressRef.current);
      longPressRef.current = null;
    }
  };

  if (assets.length === 0) {
    return (
      <div className="empty-state">
        <h3>{t(lang, 'noPhotos')}</h3>
        <p>{t(lang, 'noPhotosHint')}</p>
        <button className="pill-btn primary" onClick={onImportClick}>
          <Upload size={14} /> {t(lang, 'upload')}
        </button>
      </div>
    );
  }

  const selectedList = Array.from(selectedIds);
  const hasAnySelected = selectedList.length > 0;

  return (
    <>
      <div
        className="grid-scroll"
        onScroll={(e) => {
          cancelLongPress();
          movedRef.current = true;
          onScrollChange?.((e.currentTarget as HTMLDivElement).scrollTop > 28);
        }}
      >
        {groups.map(([key, group]) => {
          const ids = group.items.map((i) => i.id);
          const allInGroup = ids.every((id) => selectedIds.has(id));
          return (
            <section className="date-group" key={key}>
              <div className="date-group-header">
                <div className="date-group-left">
                  {(selectMode || allInGroup) && (
                    <button
                      className={`mono-check light-bg ${allInGroup ? 'checked' : ''}`}
                      onClick={() => onSelectGroup(ids, !allInGroup)}
                      aria-label="Toggle date group"
                    >
                      {allInGroup && <Check size={12} strokeWidth={2.8} />}
                    </button>
                  )}
                  <span>{group.label}</span>
                  <span className="page-count">{group.items.length}</span>
                </div>
              </div>

              <div className={`photo-grid zoom-${zoom}`}>
                {group.items.map((asset) => {
                  const selected = selectedIds.has(asset.id);
                  return (
                    <div
                      key={asset.id}
                      className={`photo-tile ${selectMode ? 'select-mode' : ''} ${selected ? 'selected' : ''}`}
                      onClick={() => {
                        if (selectMode) {
                          onToggleSelect(asset.id);
                        } else {
                          onOpenLightbox(asset);
                        }
                      }}
                      onPointerDown={() => {
                        movedRef.current = false;
                        cancelLongPress();
                        longPressRef.current = window.setTimeout(() => {
                          if (!movedRef.current) {
                            onToggleSelect(asset.id);
                          }
                        }, 420);
                      }}
                      onPointerMove={() => {
                        movedRef.current = true;
                        cancelLongPress();
                      }}
                      onPointerUp={cancelLongPress}
                      onPointerCancel={cancelLongPress}
                    >
                      <img
                        src={api.thumbUrl(asset.id)}
                        alt={asset.file_name}
                        loading="lazy"
                        style={{ filter: buildCssFilter(asset.edit_params) }}
                      />

                      {/* Top-Left: monochrome 2-state select circle */}
                      <button
                        className={`tile-tl mono-check ${selected ? 'tile-checked' : ''}`}
                        onClick={(e) => {
                          e.stopPropagation();
                          onToggleSelect(asset.id);
                        }}
                        aria-label="Select"
                      >
                        {selected && <Check size={12} strokeWidth={2.8} />}
                      </button>

                      {/* Top-Right: monochrome cloud status badge */}
                      <div
                        className="tile-tr"
                        title={
                          asset.cloud_status === 'synced'
                            ? '双端已有'
                            : asset.cloud_status === 'cloud_only'
                              ? '仅在云端'
                              : '仅在本地'
                        }
                      >
                        {asset.cloud_status === 'synced' ? (
                          <CloudCheckIcon size={12} strokeWidth={2.1} />
                        ) : asset.cloud_status === 'cloud_only' ? (
                          <Cloud size={12} strokeWidth={2.1} />
                        ) : (
                          <CloudOff size={11} strokeWidth={2} />
                        )}
                      </div>

                      {/* Bottom-Left: media type badge */}
                      {asset.media_type === 'video' ? (
                        <div className="tile-bl">
                          <Play size={10} fill="#fff" />
                          {asset.duration_ms ? formatDuration(asset.duration_ms) : ''}
                        </div>
                      ) : asset.media_type === 'live_photo' ? (
                        <div className="tile-bl">
                          <Radio size={11} />
                        </div>
                      ) : null}

                      {/* Bottom-Right: expand button (select mode only) */}
                      {selectMode && (
                        <button
                          className="tile-br"
                          onClick={(e) => {
                            e.stopPropagation();
                            onOpenLightbox(asset);
                          }}
                          title="查看原图"
                        >
                          <Maximize2 size={12} />
                        </button>
                      )}
                    </div>
                  );
                })}
              </div>
            </section>
          );
        })}
      </div>

      {/* Floating multi-select action bar */}
      {selectMode && (
        <div className="select-bar">
          <button className="select-bar-btn" onClick={onClearSelection} title={t(lang, 'cancel')}>
            <X size={15} />
          </button>
          <span className="select-bar-count">
            {t(lang, 'selectedCount', { n: selectedList.length })}
          </span>

          <button className="select-bar-btn" onClick={onSelectAll}>
            {selectedList.length >= totalCount && totalCount > 0 ? '取消全选' : t(lang, 'selectAll')}
          </button>

          {hasAnySelected && (
            <>
              <button
                className="select-bar-btn"
                onClick={() => onBatchFavorite(selectedList, true)}
                title={t(lang, 'favorite')}
              >
                <Heart size={15} />
              </button>

              {/* Anchored Device Tagging Popover */}
              <div style={{ position: 'relative' }}>
                <button
                  className="select-bar-btn"
                  onClick={() => {
                    setDevicePopOpen((v) => !v);
                    setDeletePopOpen(false);
                  }}
                  title={t(lang, 'device')}
                >
                  <Smartphone size={15} />
                </button>
                {devicePopOpen && (
                  <div className="anchored-pop up" style={{ right: -40, color: 'var(--text)' }}>
                    <div className="search-section-label" style={{ padding: '4px 10px' }}>
                      设置拍摄设备
                    </div>
                    {devices.map((d) => (
                      <button
                        key={d.id}
                        className="pop-row"
                        onClick={async () => {
                          await onBatchDevice(selectedList, d.name);
                          setDevicePopOpen(false);
                        }}
                      >
                        <span>{d.name}</span>
                        <span className="settings-desc">{d.device_type}</span>
                      </button>
                    ))}
                    <div className="pop-divider" />
                    <button
                      className="pop-row"
                      onClick={async () => {
                        await onBatchDevice(selectedList, null);
                        setDevicePopOpen(false);
                      }}
                    >
                      清除设备标签
                    </button>
                  </div>
                )}
              </div>

              <button
                className="select-bar-btn"
                onClick={() => onBatchBackup(selectedList)}
                title={t(lang, 'backup')}
              >
                <Cloud size={15} />
              </button>

              {/* Anchored Multi-Scope Delete Popover */}
              <div style={{ position: 'relative' }}>
                <button
                  className="select-bar-btn"
                  onClick={() => {
                    setDeletePopOpen((v) => !v);
                    setDevicePopOpen(false);
                  }}
                  title={t(lang, 'delete')}
                >
                  <Trash2 size={15} />
                </button>
                {deletePopOpen && (
                  <div className="anchored-pop up" style={{ right: 0, color: 'var(--text)', width: 220 }}>
                    <div className="search-section-label" style={{ padding: '4px 10px' }}>
                      删除范围（{selectedList.length} 项）
                    </div>
                    {(
                      [
                        { id: 'local_only' as DeleteScope, label: t(lang, 'deleteLocalOnly') },
                        { id: 'cloud_only' as DeleteScope, label: t(lang, 'deleteCloudOnly') },
                        { id: 'all' as DeleteScope, label: t(lang, 'deleteAll') },
                      ] as const
                    ).map((opt) => (
                      <button
                        key={opt.id}
                        className={`pop-row ${opt.id === 'all' ? 'danger' : ''}`}
                        onClick={async () => {
                          await onBatchDelete(selectedList, opt.id);
                          setDeletePopOpen(false);
                        }}
                      >
                        <span>{opt.label}</span>
                        {defaultDeleteScope === opt.id && (
                          <span className="settings-desc">默认</span>
                        )}
                      </button>
                    ))}
                  </div>
                )}
              </div>
            </>
          )}
        </div>
      )}
    </>
  );
};
