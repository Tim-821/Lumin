import React, { useEffect, useRef, useState } from 'react';
import { ChevronRight, Filter, MoreVertical, Search, X } from 'lucide-react';
import type { AssetFilter, DevicePreset } from '../api/types';
import { t } from '../i18n/languages';

interface SearchAndFilterProps {
  lang: string;
  filter: AssetFilter;
  onChangeFilter: (next: AssetFilter) => void;
  devices: DevicePreset[];
}

const SUGGESTIONS = ['风景', '美食', '夜景', '视频', '收藏', '动态照片'];

export const SearchAndFilter: React.FC<SearchAndFilterProps> = ({
  lang,
  filter,
  onChangeFilter,
  devices,
}) => {
  const [searchFocused, setSearchFocused] = useState(false);
  const [filterOpen, setFilterOpen] = useState(false);
  const [expandedGroup, setExpandedGroup] = useState<'device' | 'media' | 'cloud' | null>(null);
  const [history, setHistory] = useState<string[]>(() => {
    try {
      return JSON.parse(localStorage.getItem('lumin_search_history') || '[]');
    } catch {
      return [];
    }
  });
  const [inputVal, setInputVal] = useState(filter.search || '');
  const [searchMenuOpen, setSearchMenuOpen] = useState(false);
  const wrapRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    setInputVal(filter.search || '');
  }, [filter.search]);

  useEffect(() => {
    const onDown = (e: MouseEvent) => {
      if (wrapRef.current && !wrapRef.current.contains(e.target as Node)) {
        setSearchFocused(false);
        setFilterOpen(false);
        setSearchMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', onDown);
    return () => document.removeEventListener('mousedown', onDown);
  }, []);

  const applySearch = (q: string) => {
    const clean = q.trim();
    setInputVal(clean);
    onChangeFilter({ ...filter, search: clean || undefined });
    setSearchFocused(false);
    if (clean) {
      const next = [clean, ...history.filter((h) => h !== clean)].slice(0, 8);
      setHistory(next);
      localStorage.setItem('lumin_search_history', JSON.stringify(next));
    }
  };

  const hasActiveFilter = Boolean(
    (filter.media_type && filter.media_type !== 'all') ||
      (filter.device_tag && filter.device_tag !== 'all') ||
      (filter.cloud_status && filter.cloud_status !== 'all') ||
      filter.favorite_only,
  );

  return (
    <div ref={wrapRef} style={{ display: 'flex', alignItems: 'center', gap: 8, position: 'relative' }}>
      <div className="search-wrap">
        <div className="search-box">
          <Search size={14} style={{ opacity: 0.6, flexShrink: 0 }} />
          <input
            value={inputVal}
            onFocus={() => {
              setSearchFocused(true);
              setFilterOpen(false);
            }}
            onChange={(e) => setInputVal(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') applySearch(inputVal);
              if (e.key === 'Escape') setSearchFocused(false);
            }}
            placeholder={t(lang, 'searchPlaceholder')}
          />
          {inputVal ? (
            <button onClick={() => applySearch('')} aria-label="Clear">
              <X size={13} style={{ opacity: 0.65 }} />
            </button>
          ) : null}
          <button
            onClick={() => setSearchMenuOpen((v) => !v)}
            aria-label="Search options"
            style={{ display: 'inline-flex', opacity: 0.65 }}
          >
            <MoreVertical size={13} />
          </button>
        </div>

        {searchMenuOpen && (
          <div className="anchored-pop" style={{ minWidth: 170 }}>
            <button
              className="pop-row"
              onClick={() => {
                setHistory([]);
                localStorage.removeItem('lumin_search_history');
                setSearchMenuOpen(false);
              }}
            >
              清空搜索历史
            </button>
          </div>
        )}

        {searchFocused && !searchMenuOpen && (
          <div className="search-dropdown">
            <div className="search-section-label">{t(lang, 'suggestions')}</div>
            <div className="suggest-grid-3x2">
              {SUGGESTIONS.map((s) => (
                <button key={s} className="suggest-chip" onClick={() => applySearch(s)}>
                  {s}
                </button>
              ))}
            </div>
            <div className="pop-divider" />
            <div className="search-section-label">{t(lang, 'history')}</div>
            {history.length === 0 ? (
              <div className="settings-desc">{t(lang, 'noHistory')}</div>
            ) : (
              <div className="history-list">
                {history.map((h) => (
                  <button key={h} className="history-chip" onClick={() => applySearch(h)}>
                    {h}
                  </button>
                ))}
              </div>
            )}
          </div>
        )}
      </div>

      <button
        className={`icon-circle-btn ${hasActiveFilter || filterOpen ? 'active' : ''}`}
        onClick={() => {
          setFilterOpen((v) => !v);
          setSearchFocused(false);
        }}
        title={t(lang, 'filter')}
      >
        <Filter size={15} />
      </button>

      {/* 2-level expandable scrollable Filter popover */}
      {filterOpen && (
        <div className="anchored-pop" style={{ width: 268 }}>
          <button
            className={`pop-row ${!hasActiveFilter ? 'active' : ''}`}
            onClick={() => {
              onChangeFilter({
                search: filter.search,
                trashed: filter.trashed,
                album_id: filter.album_id,
              });
              setExpandedGroup(null);
            }}
          >
            <span>{t(lang, 'allItems')}</span>
          </button>

          <div className="pop-divider" />

          {/* Device group */}
          <button
            className="pop-row"
            onClick={() => setExpandedGroup(expandedGroup === 'device' ? null : 'device')}
          >
            <span>{t(lang, 'device')}</span>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4, opacity: 0.7, fontSize: 12 }}>
              {filter.device_tag || '全部'}
              <ChevronRight
                size={14}
                style={{ transform: expandedGroup === 'device' ? 'rotate(90deg)' : 'none', transition: 'transform 0.15s' }}
              />
            </span>
          </button>
          {expandedGroup === 'device' && (
            <div className="pop-submenu">
              <button
                className={`pop-sub-chip ${!filter.device_tag ? 'active' : ''}`}
                onClick={() => onChangeFilter({ ...filter, device_tag: undefined })}
              >
                全部
              </button>
              {devices.map((d) => (
                <button
                  key={d.id}
                  className={`pop-sub-chip ${filter.device_tag === d.name ? 'active' : ''}`}
                  onClick={() => onChangeFilter({ ...filter, device_tag: d.name })}
                >
                  {d.name}
                </button>
              ))}
              <button
                className={`pop-sub-chip ${filter.device_tag === 'untagged' ? 'active' : ''}`}
                onClick={() => onChangeFilter({ ...filter, device_tag: 'untagged' })}
              >
                未标注
              </button>
            </div>
          )}

          {/* Media type group */}
          <button
            className="pop-row"
            onClick={() => setExpandedGroup(expandedGroup === 'media' ? null : 'media')}
          >
            <span>类型</span>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4, opacity: 0.7, fontSize: 12 }}>
              {filter.media_type === 'photo'
                ? '照片'
                : filter.media_type === 'video'
                  ? '视频'
                  : filter.media_type === 'live_photo'
                    ? '动态'
                    : '全部'}
              <ChevronRight
                size={14}
                style={{ transform: expandedGroup === 'media' ? 'rotate(90deg)' : 'none', transition: 'transform 0.15s' }}
              />
            </span>
          </button>
          {expandedGroup === 'media' && (
            <div className="pop-submenu">
              {[
                { id: undefined, label: '全部' },
                { id: 'photo', label: '照片' },
                { id: 'video', label: '视频' },
                { id: 'live_photo', label: '动态照片' },
              ].map((opt) => (
                <button
                  key={opt.label}
                  className={`pop-sub-chip ${filter.media_type === opt.id ? 'active' : ''}`}
                  onClick={() => onChangeFilter({ ...filter, media_type: opt.id })}
                >
                  {opt.label}
                </button>
              ))}
            </div>
          )}

          {/* Cloud status group */}
          <button
            className="pop-row"
            onClick={() => setExpandedGroup(expandedGroup === 'cloud' ? null : 'cloud')}
          >
            <span>云端状态</span>
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4, opacity: 0.7, fontSize: 12 }}>
              {filter.cloud_status === 'synced'
                ? '双端'
                : filter.cloud_status === 'cloud_only'
                  ? '仅云端'
                  : filter.cloud_status === 'local_only'
                    ? '仅本地'
                    : '全部'}
              <ChevronRight
                size={14}
                style={{ transform: expandedGroup === 'cloud' ? 'rotate(90deg)' : 'none', transition: 'transform 0.15s' }}
              />
            </span>
          </button>
          {expandedGroup === 'cloud' && (
            <div className="pop-submenu">
              {[
                { id: undefined, label: '全部' },
                { id: 'synced', label: '双端已有' },
                { id: 'cloud_only', label: '仅云端' },
                { id: 'local_only', label: '仅本地' },
              ].map((opt) => (
                <button
                  key={opt.label}
                  className={`pop-sub-chip ${filter.cloud_status === opt.id ? 'active' : ''}`}
                  onClick={() => onChangeFilter({ ...filter, cloud_status: opt.id })}
                >
                  {opt.label}
                </button>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
};
