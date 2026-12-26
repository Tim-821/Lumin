import React, { useState } from 'react';
import { FolderOpen, Plus, Trash2 } from 'lucide-react';
import type { Album, FolderSummary } from '../api/types';
import { api } from '../api/client';

interface AlbumsViewProps {
  albums: Album[];
  folders: FolderSummary[];
  onOpenAlbum: (album: Album) => void;
  onCreateAlbum: (name: string) => Promise<void>;
  onDeleteAlbum: (id: string) => Promise<void>;
  onOpenFolder: (folder: FolderSummary) => void;
}

export const AlbumsView: React.FC<AlbumsViewProps> = ({
  albums,
  folders,
  onOpenAlbum,
  onCreateAlbum,
  onDeleteAlbum,
  onOpenFolder,
}) => {
  const [popOpen, setPopOpen] = useState(false);
  const [newName, setNewName] = useState('');

  const handleCreate = async () => {
    const clean = newName.trim();
    if (!clean) return;
    await onCreateAlbum(clean);
    setNewName('');
    setPopOpen(false);
  };

  return (
    <div className="grid-scroll">
      <div style={{ display: 'flex', justifyContent: 'flex-end', marginBottom: 8, position: 'relative' }}>
        <button className="pill-btn primary" onClick={() => setPopOpen((v) => !v)}>
          <Plus size={14} /> 新建相簿
        </button>

        {popOpen && (
          <div className="anchored-pop" style={{ width: 250 }}>
            <div className="search-section-label" style={{ padding: '2px 4px' }}>
              新建相簿
            </div>
            <input
              className="text-input"
              value={newName}
              placeholder="输入相簿名称…"
              autoFocus
              onChange={(e) => setNewName(e.target.value)}
              onKeyDown={(e) => e.key === 'Enter' && handleCreate()}
            />
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 6, marginTop: 4 }}>
              <button className="pill-btn" onClick={() => setPopOpen(false)}>
                取消
              </button>
              <button className="pill-btn primary" onClick={handleCreate}>
                创建
              </button>
            </div>
          </div>
        )}
      </div>

      {albums.length === 0 ? (
        <div className="empty-state" style={{ height: '38vh' }}>
          <FolderOpen size={36} style={{ opacity: 0.4 }} />
          <h3>还没有相簿</h3>
          <p>点击右上角「+ 新建相簿」整理你的照片集。</p>
        </div>
      ) : (
        <div className="albums-grid">
          {albums.map((al) => (
            <div className="album-card" key={al.id} onClick={() => onOpenAlbum(al)}>
              <div className="album-cover" style={{ position: 'relative' }}>
                {al.cover_asset_id ? (
                  <img src={api.thumbUrl(al.cover_asset_id)} alt={al.name} />
                ) : (
                  <FolderOpen size={32} />
                )}
                <button
                  className="tile-tr"
                  title="删除相簿"
                  onClick={(e) => {
                    e.stopPropagation();
                    onDeleteAlbum(al.id);
                  }}
                >
                  <Trash2 size={12} />
                </button>
              </div>
              <div className="album-name">{al.name}</div>
              <div className="album-meta">{al.asset_count} 项</div>
            </div>
          ))}
        </div>
      )}

      {/* Horizontal local folders strip (design parity rule) */}
      {folders.length > 0 && (
        <section className="folders-section">
          <div className="folders-section-title">本地文件夹</div>
          <div className="folders-strip">
            {folders.map((f) => (
              <button
                key={f.path}
                className="folder-pill-card"
                onClick={() => onOpenFolder(f)}
              >
                <div className="folder-pill-thumb">
                  {f.cover_asset_id ? (
                    <img src={api.thumbUrl(f.cover_asset_id)} alt={f.name} />
                  ) : (
                    <FolderOpen size={18} />
                  )}
                </div>
                <div className="folder-pill-meta">
                  <span className="folder-pill-name">{f.name}</span>
                  <span className="album-meta">{f.count} 项</span>
                </div>
              </button>
            ))}
          </div>
        </section>
      )}
    </div>
  );
};
