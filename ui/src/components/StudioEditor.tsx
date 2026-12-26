import React, { useEffect, useRef, useState } from 'react';
import {
  Check,
  Download,
  Eye,
  FlipHorizontal,
  FlipVertical,
  RotateCcw,
  RotateCw,
  X,
} from 'lucide-react';
import type { Asset, EditParams } from '../api/types';
import { DEFAULT_EDIT_PARAMS } from '../api/types';
import { api } from '../api/client';
import { buildCssFilter } from '../utils/coords';

interface StudioEditorProps {
  asset: Asset;
  onClose: () => void;
  onSave: (assetId: string, params: EditParams) => Promise<void>;
}

const SLIDERS: { key: keyof EditParams; label: string; min: number; max: number }[] = [
  { key: 'brightness', label: '光感', min: -100, max: 100 },
  { key: 'exposure', label: '曝光', min: -100, max: 100 },
  { key: 'contrast', label: '对比度', min: -100, max: 100 },
  { key: 'highlights', label: '高光', min: -100, max: 100 },
  { key: 'shadows', label: '阴影', min: -100, max: 100 },
  { key: 'saturation', label: '饱和度', min: -100, max: 100 },
  { key: 'warmth', label: '色温', min: -100, max: 100 },
  { key: 'sharpness', label: '锐化', min: -100, max: 100 },
];

const FILTERS: { id: EditParams['filter']; label: string }[] = [
  { id: 'original', label: '原图' },
  { id: 'vivid', label: '鲜明' },
  { id: 'film', label: '胶片' },
  { id: 'warm', label: '暖阳' },
  { id: 'cool', label: '清冷' },
  { id: 'bw', label: '黑白' },
  { id: 'fade', label: '褪色' },
];

const ASPECTS: { id: EditParams['crop_aspect']; label: string; ratio?: number }[] = [
  { id: 'free', label: '自由' },
  { id: '1:1', label: '1:1', ratio: 1 },
  { id: '4:3', label: '4:3', ratio: 4 / 3 },
  { id: '16:9', label: '16:9', ratio: 16 / 9 },
];

export const StudioEditor: React.FC<StudioEditorProps> = ({ asset, onClose, onSave }) => {
  const [params, setParams] = useState<EditParams>(() => ({
    ...DEFAULT_EDIT_PARAMS,
    ...(asset.edit_params || {}),
  }));
  const [tab, setTab] = useState<'adjust' | 'filter' | 'crop'>('adjust');
  const [comparing, setComparing] = useState(false);
  const [saving, setSaving] = useState(false);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const imgRef = useRef<HTMLImageElement | null>(null);

  const drawCanvas = (p: EditParams, showOriginal: boolean) => {
    const canvas = canvasRef.current;
    const img = imgRef.current;
    if (!canvas || !img) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const active = showOriginal ? DEFAULT_EDIT_PARAMS : p;
    const rot = ((active.rotate_deg % 360) + 360) % 360;
    const swapped = rot === 90 || rot === 270;
    let srcW = img.naturalWidth;
    let srcH = img.naturalHeight;
    let sx = 0;
    let sy = 0;

    const aspectDef = ASPECTS.find((a) => a.id === active.crop_aspect);
    if (aspectDef?.ratio) {
      const targetRatio = swapped ? 1 / aspectDef.ratio : aspectDef.ratio;
      const curRatio = srcW / srcH;
      if (curRatio > targetRatio) {
        const nw = srcH * targetRatio;
        sx = (srcW - nw) / 2;
        srcW = nw;
      } else {
        const nh = srcW / targetRatio;
        sy = (srcH - nh) / 2;
        srcH = nh;
      }
    }

    const maxEdge = 1280;
    const baseW = swapped ? srcH : srcW;
    const baseH = swapped ? srcW : srcH;
    const scale = Math.min(1, maxEdge / Math.max(baseW, baseH));
    canvas.width = Math.max(1, Math.round(baseW * scale));
    canvas.height = Math.max(1, Math.round(baseH * scale));

    ctx.save();
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.filter = buildCssFilter(active);
    ctx.translate(canvas.width / 2, canvas.height / 2);
    ctx.rotate((rot * Math.PI) / 180);
    ctx.scale(active.flip_h ? -1 : 1, active.flip_v ? -1 : 1);
    const drawW = swapped ? canvas.height : canvas.width;
    const drawH = swapped ? canvas.width : canvas.height;
    ctx.drawImage(img, sx, sy, srcW, srcH, -drawW / 2, -drawH / 2, drawW, drawH);
    ctx.restore();
  };

  useEffect(() => {
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.onload = () => {
      imgRef.current = img;
      drawCanvas(params, comparing);
    };
    img.src = api.originalUrl(asset.id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [asset.id]);

  useEffect(() => {
    drawCanvas(params, comparing);
  }, [params, comparing]);

  const handleExport = () => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const a = document.createElement('a');
    a.download = `edited_${asset.file_name.replace(/\.[^.]+$/, '')}.png`;
    a.href = canvas.toDataURL('image/png');
    a.click();
  };

  return (
    <div className="studio-overlay">
      <div className="studio-topbar">
        <button className="lb-icon-btn" onClick={onClose} title="取消">
          <X size={20} />
        </button>

        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <button
            className="live-pill"
            onPointerDown={() => setComparing(true)}
            onPointerUp={() => setComparing(false)}
            onPointerLeave={() => setComparing(false)}
          >
            <Eye size={14} /> 按住对比原图
          </button>
          <button
            className="live-pill"
            onClick={() => setParams(DEFAULT_EDIT_PARAMS)}
          >
            <RotateCcw size={13} /> 重置
          </button>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <button className="lb-icon-btn" onClick={handleExport} title="导出">
            <Download size={18} />
          </button>
          <button
            className="pill-btn primary"
            disabled={saving}
            onClick={async () => {
              setSaving(true);
              try {
                await onSave(asset.id, params);
                onClose();
              } finally {
                setSaving(false);
              }
            }}
          >
            <Check size={14} /> {saving ? '保存中…' : '保存'}
          </button>
        </div>
      </div>

      <div className="studio-canvas-wrap">
        <canvas ref={canvasRef} className="studio-canvas" />
      </div>

      <div className="studio-dock">
        <div className="studio-tabs">
          <button
            className={`studio-tab ${tab === 'adjust' ? 'active' : ''}`}
            onClick={() => setTab('adjust')}
          >
            调节
          </button>
          <button
            className={`studio-tab ${tab === 'filter' ? 'active' : ''}`}
            onClick={() => setTab('filter')}
          >
            滤镜
          </button>
          <button
            className={`studio-tab ${tab === 'crop' ? 'active' : ''}`}
            onClick={() => setTab('crop')}
          >
            裁剪与旋转
          </button>
        </div>

        {tab === 'adjust' && (
          <div className="studio-sliders">
            {SLIDERS.map((s) => (
              <div className="studio-slider-item" key={s.key}>
                <div className="studio-slider-head">
                  <span>{s.label}</span>
                  <span>{String(params[s.key])}</span>
                </div>
                <input
                  type="range"
                  min={s.min}
                  max={s.max}
                  value={params[s.key] as number}
                  onChange={(e) =>
                    setParams((prev) => ({
                      ...prev,
                      [s.key]: Number(e.target.value),
                    }))
                  }
                />
              </div>
            ))}
          </div>
        )}

        {tab === 'filter' && (
          <div className="studio-filter-strip">
            {FILTERS.map((f) => (
              <button
                key={f.id}
                className={`studio-chip ${params.filter === f.id ? 'active' : ''}`}
                onClick={() => setParams((prev) => ({ ...prev, filter: f.id }))}
              >
                {f.label}
              </button>
            ))}
          </div>
        )}

        {tab === 'crop' && (
          <div className="studio-filter-strip">
            {ASPECTS.map((a) => (
              <button
                key={a.id}
                className={`studio-chip ${params.crop_aspect === a.id ? 'active' : ''}`}
                onClick={() => setParams((prev) => ({ ...prev, crop_aspect: a.id }))}
              >
                {a.label}
              </button>
            ))}
            <button
              className="studio-chip"
              onClick={() =>
                setParams((prev) => ({ ...prev, rotate_deg: (prev.rotate_deg + 90) % 360 }))
              }
            >
              <RotateCw size={14} style={{ verticalAlign: 'middle', marginRight: 4 }} />
              旋转 90°
            </button>
            <button
              className={`studio-chip ${params.flip_h ? 'active' : ''}`}
              onClick={() => setParams((prev) => ({ ...prev, flip_h: !prev.flip_h }))}
            >
              <FlipHorizontal size={14} style={{ verticalAlign: 'middle', marginRight: 4 }} />
              水平翻转
            </button>
            <button
              className={`studio-chip ${params.flip_v ? 'active' : ''}`}
              onClick={() => setParams((prev) => ({ ...prev, flip_v: !prev.flip_v }))}
            >
              <FlipVertical size={14} style={{ verticalAlign: 'middle', marginRight: 4 }} />
              垂直翻转
            </button>
          </div>
        )}
      </div>
    </div>
  );
};
