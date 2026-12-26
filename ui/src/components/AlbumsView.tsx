import React, { useState } from 'react';
import { FolderOpen, Plus, Trash2 } from 'lucide-react';
import type { Album } from '../api/types';
import { api } from '../api/client';

interface AlbumsViewProps {
  albums: Album[];
  onOpenAlbum: (album: Album) => void;
  onCreateAlbum: (name: string) => Promise<void>;
  onDeleteAlbum: (id: string) => Promise<void>;
}

export const AlbumsView: React.FC<AlbumsViewProps> = ({
  albums,
  onOpenAlbum,
  onCreateAlbum,
  onDeleteAlbum,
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
        <div className="empty-state">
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
    </div>
  );
};
