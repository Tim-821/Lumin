import React from 'react';
import { FolderOpen, Globe, Heart, Image as ImageIcon } from 'lucide-react';
import type { NavSection } from '../api/types';
import { t } from '../i18n/languages';

interface MobileTabBarProps {
  lang: string;
  active: NavSection;
  onSelect: (nav: NavSection) => void;
  hidden?: boolean;
}

export const MobileTabBar: React.FC<MobileTabBarProps> = ({
  lang,
  active,
  onSelect,
  hidden,
}) => {
  // Strictly hide bottom bar on Places view (design rule)
  if (hidden || active === 'places') return null;

  const tabs: { id: NavSection; label: string; icon: React.ReactNode }[] = [
    { id: 'library', label: t(lang, 'library'), icon: <ImageIcon size={20} /> },
    { id: 'favorites', label: t(lang, 'favorites'), icon: <Heart size={20} /> },
    { id: 'places', label: t(lang, 'places'), icon: <Globe size={20} /> },
    { id: 'albums', label: t(lang, 'albums'), icon: <FolderOpen size={20} /> },
  ];

  return (
    <nav className="mobile-tabbar">
      {tabs.map((tab) => (
        <button
          key={tab.id}
          className={`mobile-tab-btn ${active === tab.id ? 'active' : ''}`}
          onClick={() => onSelect(tab.id)}
        >
          {tab.icon}
          <span>{tab.label}</span>
        </button>
      ))}
    </nav>
  );
};
