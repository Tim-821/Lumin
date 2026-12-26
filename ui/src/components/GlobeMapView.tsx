import React, { useEffect, useMemo, useRef, useState } from 'react';
import { ArrowLeft, Check, X } from 'lucide-react';
import type { Asset } from '../api/types';
import { api } from '../api/client';
import { wgs84ToGcj02 } from '../utils/coords';

interface GlobeMapViewProps {
  assets: Asset[];
  initialMode?: 'vector' | 'satellite' | 'grid';
  onBack: () => void;
  onOpenLightbox: (asset: Asset) => void;
}

declare global {
  interface Window {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    maplibregl?: any;
  }
}

interface Cluster {
  id: string;
  lat: number;
  lon: number;
  label: string;
  items: Asset[];
}

export const GlobeMapView: React.FC<GlobeMapViewProps> = ({
  assets,
  initialMode = 'vector',
  onBack,
  onOpenLightbox,
}) => {
  const [mode, setMode] = useState<'vector' | 'satellite' | 'grid'>(initialMode);
  const [activeCluster, setActiveCluster] = useState<Cluster | null>(null);
  const [drawerSelected, setDrawerSelected] = useState<Set<string>>(new Set());
  const containerRef = useRef<HTMLDivElement>(null);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const mapRef = useRef<any>(null);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const markersRef = useRef<any[]>([]);

  const geoAssets = useMemo(
    () => assets.filter((a) => a.latitude !== null && a.longitude !== null),
    [assets],
  );

  // Simple spatial clustering so nearby pins group cleanly
  const clusters = useMemo<Cluster[]>(() => {
    const bucket = new Map<string, Cluster>();
    for (const a of geoAssets) {
      const lat = a.latitude!;
      const lon = a.longitude!;
      const key = `${Math.round(lat * 4) / 4}_${Math.round(lon * 4) / 4}`;
      let c = bucket.get(key);
      if (!c) {
        c = {
          id: key,
          lat,
          lon,
          label: a.location_name || `${lat.toFixed(2)}, ${lon.toFixed(2)}`,
          items: [],
        };
        bucket.set(key, c);
      }
      c.items.push(a);
    }
    return Array.from(bucket.values());
  }, [geoAssets]);

  useEffect(() => {
    if (mode === 'grid') return;
    const container = containerRef.current;
    const maplibregl = window.maplibregl;
    if (!container || !maplibregl) return;

    const style =
      mode === 'satellite'
        ? {
            version: 8,
            sources: {
              amap_sat: {
                type: 'raster',
                tiles: [
                  'https://webst01.is.autonavi.com/appmaptile?style=6&x={x}&y={y}&z={z}',
                  'https://webst02.is.autonavi.com/appmaptile?style=6&x={x}&y={y}&z={z}',
                ],
                tileSize: 256,
              },
            },
            layers: [{ id: 'amap_sat_layer', type: 'raster', source: 'amap_sat' }],
          }
        : 'https://tiles.openfreemap.org/styles/bright';

    const map = new maplibregl.Map({
      container,
      style,
      center: geoAssets.length
        ? [geoAssets[0].longitude!, geoAssets[0].latitude!]
        : [108.9, 34.3],
      zoom: geoAssets.length ? 3.5 : 2.2,
      attributionControl: false,
      projection: { type: 'globe' },
    });

    map.on('style.load', () => {
      try {
        map.setProjection({ type: 'globe' });
      } catch {
        // Fallback flat view if WebGL globe unavailable
      }
    });

    mapRef.current = map;

    const addMarkers = () => {
      markersRef.current.forEach((m) => m.remove());
      markersRef.current = [];

      for (const c of clusters) {
        // Auto-correct WGS-84 -> GCJ-02 only when AMap satellite tiles are active
        const [lat, lon] = mode === 'satellite' ? wgs84ToGcj02(c.lat, c.lon) : [c.lat, c.lon];

        // Pure outer wrapper element (zero transform/position-relative bugs!)
        const wrap = document.createElement('div');
        wrap.className = 'lumin-marker-wrap';
        wrap.innerHTML = `
          <div class="lumin-marker-pin">
            <img src="${api.thumbUrl(c.items[0].id)}" alt="" />
          </div>
          ${c.items.length > 1 ? `<span class="lumin-marker-count">${c.items.length}</span>` : ''}
        `;
        wrap.onclick = (e) => {
          e.stopPropagation();
          setActiveCluster(c);
          setDrawerSelected(new Set());
        };

        const marker = new maplibregl.Marker({ element: wrap, anchor: 'center' })
          .setLngLat([lon, lat])
          .addTo(map);
        markersRef.current.push(marker);
      }
    };

    map.on('load', addMarkers);

    return () => {
      markersRef.current.forEach((m) => m.remove());
      markersRef.current = [];
      map.remove();
      mapRef.current = null;
    };
  }, [mode, clusters, geoAssets]);

  const toggleDrawerSelectAll = () => {
    if (!activeCluster) return;
    if (drawerSelected.size === activeCluster.items.length) {
      setDrawerSelected(new Set());
    } else {
      setDrawerSelected(new Set(activeCluster.items.map((a) => a.id)));
    }
  };

  return (
    <div className="globe-page">
      <div className="globe-controls">
        <button className="icon-circle-btn" onClick={onBack} title="返回" style={{ background: 'var(--dark-glass-bg)', borderColor: 'var(--dark-glass-border)', color: '#fff' }}>
          <ArrowLeft size={16} />
        </button>

        <div className="globe-mode-seg">
          {(
            [
              { id: 'vector', label: '地图' },
              { id: 'satellite', label: '卫星' },
              { id: 'grid', label: '网格' },
            ] as const
          ).map((opt) => (
            <button
              key={opt.id}
              className={`globe-mode-btn ${mode === opt.id ? 'active' : ''}`}
              onClick={() => setMode(opt.id)}
            >
              {opt.label}
            </button>
          ))}
        </div>
      </div>

      {mode === 'grid' ? (
        <div className="grid-scroll" style={{ paddingTop: 64, background: 'var(--bg)', height: '100%' }}>
          {geoAssets.length === 0 ? (
            <div className="empty-state">
              <h3>暂无带位置的照片</h3>
              <p>包含 GPS 信息的照片会自动出现在地球与地点网格中。</p>
            </div>
          ) : (
            <div className="photo-grid">
              {geoAssets.map((a) => (
                <div key={a.id} className="photo-tile" onClick={() => onOpenLightbox(a)}>
                  <img src={api.thumbUrl(a.id)} alt={a.file_name} loading="lazy" />
                  {a.location_name && <div className="tile-bl">{a.location_name}</div>}
                </div>
              ))}
            </div>
          )}
        </div>
      ) : (
        <div ref={containerRef} className="globe-container" />
      )}

      {activeCluster && mode !== 'grid' && (
        <div className="globe-drawer">
          <div className="globe-drawer-head">
            <div style={{ minWidth: 0 }}>
              <div style={{ fontWeight: 650, fontSize: 14, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                {activeCluster.label}
              </div>
              <div className="settings-desc">{activeCluster.items.length} 项照片</div>
            </div>
            <div style={{ display: 'flex', gap: 6 }}>
              <button className="pill-btn" style={{ height: 28, fontSize: 12 }} onClick={toggleDrawerSelectAll}>
                {drawerSelected.size === activeCluster.items.length ? '取消' : '全选'}
              </button>
              <button className="icon-circle-btn" style={{ width: 28, height: 28 }} onClick={() => setActiveCluster(null)}>
                <X size={14} />
              </button>
            </div>
          </div>
          <div className="globe-drawer-grid">
            {activeCluster.items.map((a) => {
              const sel = drawerSelected.has(a.id);
              return (
                <div
                  key={a.id}
                  className={`photo-tile ${sel ? 'selected' : ''}`}
                  onClick={() => {
                    if (drawerSelected.size > 0) {
                      const next = new Set(drawerSelected);
                      if (next.has(a.id)) next.delete(a.id);
                      else next.add(a.id);
                      setDrawerSelected(next);
                    } else {
                      onOpenLightbox(a);
                    }
                  }}
                >
                  <img src={api.thumbUrl(a.id)} alt={a.file_name} />
                  <button
                    className={`tile-tl mono-check ${sel ? 'tile-checked' : ''}`}
                    style={{ opacity: drawerSelected.size > 0 ? 1 : undefined }}
                    onClick={(e) => {
                      e.stopPropagation();
                      const next = new Set(drawerSelected);
                      if (next.has(a.id)) next.delete(a.id);
                      else next.add(a.id);
                      setDrawerSelected(next);
                    }}
                  >
                    {sel && <Check size={11} strokeWidth={2.8} />}
                  </button>
                </div>
              );
            })}
          </div>
        </div>
      )}
    </div>
  );
};
