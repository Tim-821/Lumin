import React, { useEffect, useRef, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Cloud,
  CloudOff,
  Heart,
  Info,
  MapPin,
  MoreVertical,
  Pause,
  Play,
  Radio,
  Sliders,
  Smartphone,
  Trash2,
  Volume2,
  VolumeX,
  X,
} from 'lucide-react';
import type { Asset, DeleteScope, DevicePreset } from '../api/types';
import { api, formatBytes } from '../api/client';
import { buildCssFilter } from '../utils/coords';
import { CloudCheckIcon } from './CloudCheckIcon';

interface LightboxProps {
  assets: Asset[];
  index: number;
  devices: DevicePreset[];
  defaultDeleteScope: DeleteScope;
  onChangeIndex: (i: number) => void;
  onClose: () => void;
  onToggleFavorite: (asset: Asset) => Promise<void>;
  onOpenEditor: (asset: Asset) => void;
  onSetDevice: (asset: Asset, deviceTag: string | null) => Promise<void>;
  onDelete: (asset: Asset, scope: DeleteScope) => Promise<void>;
}

export const Lightbox: React.FC<LightboxProps> = ({
  assets,
  index,
  devices,
  defaultDeleteScope,
  onChangeIndex,
  onClose,
  onToggleFavorite,
  onOpenEditor,
  onSetDevice,
  onDelete,
}) => {
  const asset = assets[index];
  const [immersive, setImmersive] = useState(false);
  const [inspectorOpen, setInspectorOpen] = useState(false);
  const [menuOpen, setMenuOpen] = useState(false);
  const [deviceOpen, setDeviceOpen] = useState(false);
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [livePlaying, setLivePlaying] = useState(false);
  const [livePrefsOpen, setLivePrefsOpen] = useState(false);
  const [livePrefs, setLivePrefs] = useState<{ autoPlay: boolean; loop: boolean; sound: boolean }>(() => {
    try {
      const saved = JSON.parse(localStorage.getItem('lumin_live_prefs') || '{}');
      return {
        autoPlay: Boolean(saved.autoPlay),
        loop: saved.loop !== false,
        sound: Boolean(saved.sound),
      };
    } catch {
      return { autoPlay: false, loop: true, sound: false };
    }
  });
  const [videoPlaying, setVideoPlaying] = useState(true);
  const [videoMuted, setVideoMuted] = useState(false);
  const [videoSpeed, setVideoSpeed] = useState<number>(1.0);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const pillPressRef = useRef<number | null>(null);
  const pillLongPressed = useRef(false);
  const touchStartY = useRef<number | null>(null);
  const touchStartX = useRef<number | null>(null);

  const updateLivePref = (patch: Partial<{ autoPlay: boolean; loop: boolean; sound: boolean }>) => {
    setLivePrefs((prev) => {
      const next = { ...prev, ...patch };
      localStorage.setItem('lumin_live_prefs', JSON.stringify(next));
      return next;
    });
  };

  useEffect(() => {
    if (asset?.media_type === 'live_photo' && livePrefs.autoPlay) {
      setLivePlaying(true);
    } else {
      setLivePlaying(false);
    }
    setLivePrefsOpen(false);
    setVideoPlaying(true);
  }, [asset?.id, asset?.media_type, livePrefs.autoPlay]);

  useEffect(() => {
    if (videoRef.current) {
      videoRef.current.playbackRate = videoSpeed;
    }
  }, [videoSpeed, asset?.id]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        if (inspectorOpen) setInspectorOpen(false);
        else onClose();
      } else if (e.key === 'ArrowLeft' && index > 0) {
        onChangeIndex(index - 1);
      } else if (e.key === 'ArrowRight' && index < assets.length - 1) {
        onChangeIndex(index + 1);
      } else if (e.key === 'i' || e.key === 'I') {
        setInspectorOpen((v) => !v);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [index, assets.length, inspectorOpen, onChangeIndex, onClose]);

  if (!asset) return null;

  const transformParts = [];
  if (asset.edit_params?.rotate_deg) {
    transformParts.push(`rotate(${asset.edit_params.rotate_deg}deg)`);
  }
  if (asset.edit_params?.flip_h) transformParts.push('scaleX(-1)');
  if (asset.edit_params?.flip_v) transformParts.push('scaleY(-1)');
  const transformStyle = transformParts.length ? transformParts.join(' ') : undefined;

  return (
    <div
      className={`lightbox ${immersive && !inspectorOpen ? 'immersive' : ''} ${inspectorOpen ? 'inspector-open' : ''}`}
    >
      {/* Top Floating Bar */}
      <div className="lightbox-top">
        <button className="lb-capsule" style={{ padding: '0 10px' }} onClick={onClose}>
          <X size={18} />
        </button>

        {/* Unified compact smoked-glass right capsule */}
        <div className="lb-capsule" style={{ position: 'relative' }}>
          <button
            className="lb-icon-btn"
            onClick={() => onToggleFavorite(asset)}
            title="收藏"
          >
            <Heart
              size={19}
              fill={asset.is_favorite ? '#fff' : 'none'}
              strokeWidth={2}
            />
          </button>
          <button
            className="lb-icon-btn"
            onClick={() => onOpenEditor(asset)}
            title="修图"
          >
            <Sliders size={18} />
          </button>
          <button
            className="lb-icon-btn"
            onClick={() => setInspectorOpen((v) => !v)}
            title="详细信息"
          >
            <Info size={19} />
          </button>
          <button
            className="lb-icon-btn"
            onClick={() => {
              setDeleteOpen((v) => !v);
              setMenuOpen(false);
              setDeviceOpen(false);
            }}
            title="删除"
          >
            <Trash2 size={18} />
          </button>
          <button
            className="lb-icon-btn"
            onClick={() => {
              setMenuOpen((v) => !v);
              setDeleteOpen(false);
              setDeviceOpen(false);
            }}
            title="更多"
          >
            <MoreVertical size={18} />
          </button>

          {deleteOpen && (
            <div className="anchored-pop" style={{ color: 'var(--text)', width: 200 }}>
              {(
                [
                  { id: 'local_only' as DeleteScope, label: '仅删除本地' },
                  { id: 'cloud_only' as DeleteScope, label: '仅删除云端' },
                  { id: 'all' as DeleteScope, label: '两端同时删除' },
                ] as const
              ).map((opt) => (
                <button
                  key={opt.id}
                  className={`pop-row ${opt.id === 'all' ? 'danger' : ''}`}
                  onClick={async () => {
                    await onDelete(asset, opt.id);
                    setDeleteOpen(false);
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

          {menuOpen && (
            <div className="anchored-pop" style={{ color: 'var(--text)', width: 200 }}>
              <button
                className="pop-row"
                onClick={() => {
                  setMenuOpen(false);
                  setDeviceOpen(true);
                }}
              >
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 7 }}>
                  <Smartphone size={14} /> 设置拍摄设备
                </span>
              </button>
              <a
                className="pop-row"
                href={api.originalUrl(asset.id)}
                download={asset.file_name}
                style={{ textDecoration: 'none', color: 'inherit' }}
                onClick={() => setMenuOpen(false)}
              >
                下载原图
              </a>
            </div>
          )}

          {deviceOpen && (
            <div className="anchored-pop" style={{ color: 'var(--text)', width: 210 }}>
              <div className="search-section-label" style={{ padding: '4px 10px' }}>
                选择设备标签
              </div>
              {devices.map((d) => (
                <button
                  key={d.id}
                  className={`pop-row ${asset.device_tag === d.name ? 'active' : ''}`}
                  onClick={async () => {
                    await onSetDevice(asset, d.name);
                    setDeviceOpen(false);
                  }}
                >
                  <span>{d.name}</span>
                  <span style={{ opacity: 0.65, fontSize: 11 }}>{d.device_type}</span>
                </button>
              ))}
              <div className="pop-divider" />
              <button
                className="pop-row"
                onClick={async () => {
                  await onSetDevice(asset, null);
                  setDeviceOpen(false);
                }}
              >
                清除标签
              </button>
            </div>
          )}
        </div>
      </div>

      {/* Main Full-Bleed Media Stage */}
      <div
        className="lightbox-stage"
        onClick={() => {
          if (inspectorOpen) {
            setInspectorOpen(false);
          } else {
            setImmersive((v) => !v);
            setMenuOpen(false);
            setDeleteOpen(false);
            setDeviceOpen(false);
          }
        }}
        onTouchStart={(e) => {
          touchStartY.current = e.touches[0].clientY;
          touchStartX.current = e.touches[0].clientX;
        }}
        onTouchEnd={(e) => {
          if (touchStartY.current === null || touchStartX.current === null) return;
          const dy = e.changedTouches[0].clientY - touchStartY.current;
          const dx = e.changedTouches[0].clientX - touchStartX.current;
          if (Math.abs(dy) > Math.abs(dx) && dy < -56) {
            setInspectorOpen(true);
          } else if (Math.abs(dy) > Math.abs(dx) && dy > 64) {
            if (inspectorOpen) setInspectorOpen(false);
          } else if (Math.abs(dx) > 64 && !inspectorOpen) {
            if (dx < 0 && index < assets.length - 1) onChangeIndex(index + 1);
            if (dx > 0 && index > 0) onChangeIndex(index - 1);
          }
          touchStartY.current = null;
          touchStartX.current = null;
        }}
      >
        {index > 0 && !inspectorOpen && (
          <button
            className="lb-nav-arrow prev"
            onClick={(e) => {
              e.stopPropagation();
              onChangeIndex(index - 1);
            }}
          >
            <ChevronLeft size={22} />
          </button>
        )}

        {asset.media_type === 'video' ? (
          <video
            ref={videoRef}
            src={api.originalUrl(asset.id)}
            autoPlay
            playsInline
            muted={videoMuted}
            className="lightbox-media"
            onPlay={() => setVideoPlaying(true)}
            onPause={() => setVideoPlaying(false)}
            onClick={(e) => {
              e.stopPropagation();
              setImmersive((v) => !v);
            }}
          />
        ) : (
          <img
            src={api.originalUrl(asset.id)}
            alt={asset.file_name}
            className="lightbox-media"
            style={{
              filter: buildCssFilter(asset.edit_params),
              transform: transformStyle,
            }}
          />
        )}

        {index < assets.length - 1 && !inspectorOpen && (
          <button
            className="lb-nav-arrow next"
            onClick={(e) => {
              e.stopPropagation();
              onChangeIndex(index + 1);
            }}
          >
            <ChevronRight size={22} />
          </button>
        )}
      </div>

      {/* Bottom Floating Controls (strictly hidden when inspector split-screen opens) */}
      <div className="lightbox-bottom-area">
        {/* Thin 34px video control capsule: short-press play/pause, long-press cycle speed */}
        {asset.media_type === 'video' && (
          <div className="video-pill">
            <button
              className="video-pill-btn"
              title="短按播放/暂停，长按切换倍速"
              onPointerDown={() => {
                pillLongPressed.current = false;
                if (pillPressRef.current) window.clearTimeout(pillPressRef.current);
                pillPressRef.current = window.setTimeout(() => {
                  pillLongPressed.current = true;
                  const speeds = [1.0, 1.5, 2.0, 0.5];
                  const next = speeds[(speeds.indexOf(videoSpeed) + 1) % speeds.length];
                  setVideoSpeed(next);
                }, 420);
              }}
              onPointerUp={() => {
                if (pillPressRef.current) window.clearTimeout(pillPressRef.current);
                if (!pillLongPressed.current && videoRef.current) {
                  if (videoRef.current.paused) videoRef.current.play().catch(() => {});
                  else videoRef.current.pause();
                }
              }}
              onPointerCancel={() => {
                if (pillPressRef.current) window.clearTimeout(pillPressRef.current);
              }}
            >
              {videoPlaying ? <Pause size={14} /> : <Play size={14} fill="#fff" />}
              <span>{videoSpeed.toFixed(1)}x</span>
            </button>
            <span className="video-pill-sep" />
            <button
              className="video-pill-btn"
              title={videoMuted ? '取消静音' : '静音'}
              onClick={() => setVideoMuted((m) => !m)}
            >
              {videoMuted ? <VolumeX size={14} /> : <Volume2 size={14} />}
            </button>
          </div>
        )}

        {/* Thin 30px Live Photo pill: short-press play/stop, long-press opens anchored prefs */}
        {asset.media_type === 'live_photo' && (
          <div style={{ position: 'relative' }}>
            <button
              className="live-pill"
              onPointerDown={() => {
                pillLongPressed.current = false;
                if (pillPressRef.current) window.clearTimeout(pillPressRef.current);
                pillPressRef.current = window.setTimeout(() => {
                  pillLongPressed.current = true;
                  setLivePrefsOpen((v) => !v);
                }, 420);
              }}
              onPointerUp={() => {
                if (pillPressRef.current) window.clearTimeout(pillPressRef.current);
                if (!pillLongPressed.current) {
                  setLivePlaying((v) => !v);
                }
              }}
              onPointerCancel={() => {
                if (pillPressRef.current) window.clearTimeout(pillPressRef.current);
              }}
            >
              <Radio size={14} />
              <span>{livePlaying ? '停止动态' : '查看动态照片'}</span>
            </button>
            {livePrefsOpen && (
              <div
                className="anchored-pop up"
                style={{ left: '50%', right: 'auto', transform: 'translateX(-50%)', width: 210, color: 'var(--text)' }}
              >
                <div className="search-section-label" style={{ padding: '4px 10px' }}>
                  动态照片偏好
                </div>
                <button
                  className={`pop-row ${livePrefs.autoPlay ? 'active' : ''}`}
                  onClick={() => updateLivePref({ autoPlay: !livePrefs.autoPlay })}
                >
                  <span>翻页自动播放</span>
                  <span style={{ fontSize: 11 }}>{livePrefs.autoPlay ? '开' : '关'}</span>
                </button>
                <button
                  className={`pop-row ${livePrefs.loop ? 'active' : ''}`}
                  onClick={() => updateLivePref({ loop: !livePrefs.loop })}
                >
                  <span>循环播放</span>
                  <span style={{ fontSize: 11 }}>{livePrefs.loop ? '开' : '关'}</span>
                </button>
                <button
                  className={`pop-row ${livePrefs.sound ? 'active' : ''}`}
                  onClick={() => updateLivePref({ sound: !livePrefs.sound })}
                >
                  <span>播放声音</span>
                  <span style={{ fontSize: 11 }}>{livePrefs.sound ? '开' : '关'}</span>
                </button>
              </div>
            )}
          </div>
        )}

        {/* Centered Filmstrip */}
        <div className="filmstrip">
          {assets.slice(Math.max(0, index - 8), Math.min(assets.length, index + 9)).map((item) => {
            const realIdx = assets.findIndex((a) => a.id === item.id);
            return (
              <img
                key={item.id}
                src={api.thumbUrl(item.id)}
                alt=""
                className={`film-thumb ${realIdx === index ? 'active' : ''}`}
                onClick={() => onChangeIndex(realIdx)}
              />
            );
          })}
        </div>

        {/* Centered Compact Bottom Capsule (48px tall, 22px icons) */}
        <div className="lb-bottom-capsule">
          <button onClick={() => onToggleFavorite(asset)} title="收藏">
            <Heart size={22} fill={asset.is_favorite ? '#fff' : 'none'} />
          </button>
          <button onClick={() => onOpenEditor(asset)} title="修图">
            <Sliders size={22} />
          </button>
          <button onClick={() => setInspectorOpen(true)} title="详情">
            <Info size={22} />
          </button>
          <button onClick={() => setDeleteOpen(true)} title="删除">
            <Trash2 size={22} />
          </button>
        </div>
      </div>

      {/* Douyin / Samsung Split-Screen 64vh Details Sheet */}
      {inspectorOpen && (
        <div className="inspector-sheet" onClick={(e) => e.stopPropagation()}>
          <div className="sheet-grab" />
          <div className="inspector-header">
            <div style={{ minWidth: 0 }}>
              <div style={{ fontSize: 16, fontWeight: 660, wordBreak: 'break-all' }}>
                {asset.file_name}
              </div>
              <div className="settings-desc">
                {new Date(asset.taken_at).toLocaleString()}
              </div>
            </div>
            <button
              className="icon-circle-btn"
              onClick={() => setInspectorOpen(false)}
              aria-label="Close details"
            >
              <X size={15} />
            </button>
          </div>

          <div className="inspector-card">
            <div className="settings-row" style={{ minHeight: 24 }}>
              <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6, fontWeight: 600 }}>
                {asset.cloud_status === 'synced' ? (
                  <CloudCheckIcon size={15} />
                ) : asset.cloud_status === 'cloud_only' ? (
                  <Cloud size={15} />
                ) : (
                  <CloudOff size={15} />
                )}
                {asset.cloud_status === 'synced'
                  ? '双端已有（本地 + 云端）'
                  : asset.cloud_status === 'cloud_only'
                    ? '仅在云端'
                    : '仅在本地'}
              </span>
              <span className="settings-desc">{formatBytes(asset.file_size)}</span>
            </div>
            <div className="settings-desc" style={{ wordBreak: 'break-all' }}>
              {asset.file_path}
            </div>
          </div>

          <div className="inspector-card">
            <div className="settings-row" style={{ minHeight: 26 }}>
              <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6, fontWeight: 600 }}>
                <Smartphone size={15} /> 拍摄设备
              </span>
              <span style={{ fontSize: 13 }}>
                {asset.device_tag || asset.camera_model || '未标注'}
              </span>
            </div>
            <div className="exif-grid">
              <div>
                <div className="exif-item-label">尺寸</div>
                <div>
                  {asset.width && asset.height ? `${asset.width} × ${asset.height}` : '—'}
                </div>
              </div>
              <div>
                <div className="exif-item-label">镜头</div>
                <div>{asset.lens_model || '—'}</div>
              </div>
              <div>
                <div className="exif-item-label">ISO</div>
                <div>{asset.iso || '—'}</div>
              </div>
              <div>
                <div className="exif-item-label">光圈</div>
                <div>{asset.aperture || '—'}</div>
              </div>
              <div>
                <div className="exif-item-label">快门</div>
                <div>{asset.shutter_speed || '—'}</div>
              </div>
              <div>
                <div className="exif-item-label">焦距</div>
                <div>{asset.focal_length || '—'}</div>
              </div>
            </div>
          </div>

          <div className="inspector-card">
            <div className="settings-row" style={{ minHeight: 24 }}>
              <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6, fontWeight: 600 }}>
                <MapPin size={15} /> 拍摄地点
              </span>
              <span className="settings-desc">
                {asset.location_name ||
                  (asset.latitude !== null && asset.longitude !== null
                    ? `${asset.latitude.toFixed(4)}, ${asset.longitude.toFixed(4)}`
                    : '暂无位置信息')}
              </span>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
