import React, { useState } from 'react';
import { 
  Sun, ShoppingBag, User, Calendar, Menu,
  LogOut, BookOpen, Play, Music, Rss, MessageSquare, Video, X, UserRoundCheck, Bell, Landmark, ClipboardList
} from 'lucide-react';
import { useCart } from '../../../../contexts/CartContext';
import { useAuth } from '../../../../contexts/AuthContext';
import { useTranslation } from 'react-i18next';
import { OmIcon } from './shared';
import NotificationBell from '../../../../components/NotificationBell';

// Sidebar Navigation for Desktop
export function Sidebar({ activeTab, setActiveTab, user, unreadMessages }) {
  const { cartCount } = useCart();
  const { logout } = useAuth();
  const { t } = useTranslation();
  
  const tabs = [
    { id: 'home', icon: OmIcon, label: t('nav.home') },
    { id: 'activity', icon: ClipboardList, label: t('sidebar.myActivity') },
    { id: 'messages', icon: MessageSquare, label: t('sidebar.messages'), badge: unreadMessages },
    { id: 'consultation', icon: Video, label: t('astrology.consultation.title') },
    { id: 'classes', icon: BookOpen, label: t('nav.classes') },
    { id: 'live', icon: Play, label: t('sidebar.liveEvents') },
    { id: 'feed', icon: Rss, label: t('sidebar.spiritualFeed') },
    { id: 'mantras', icon: Music, label: t('sidebar.mantras') },
    { id: 'scriptures', icon: BookOpen, label: t('scriptures.title') },
    { id: 'calendar', icon: Calendar, label: t('nav.festivals') },
    { id: 'priests', icon: UserRoundCheck, label: t('nav.priests') },
    { id: 'temples', icon: Landmark, label: t('nav.temples') },
    { id: 'astrology', icon: Sun, label: t('nav.astrology') },
    { id: 'shop', icon: ShoppingBag, label: t('nav.store') },
    { id: 'profile', icon: User, label: t('sidebar.myAccount') },
  ];

  return (
    <div className="fixed left-0 top-0 bottom-0 w-64 bg-white/90 backdrop-blur-xl shadow-[4px_0_30px_rgba(217,83,11,0.08)] flex flex-col z-40">
      {/* Logo */}
      <div className="px-5 pt-6 pb-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <img 
              src="/temple-logo.png" 
              alt="Divine Logo" 
              className="w-10 h-10 rounded-xl object-cover shadow-soft"
            />
            <span className="font-cinzel text-xl font-bold text-maroon tracking-wide">DIVINE</span>
          </div>
          <NotificationBell />
        </div>
      </div>

      {/* User Info - Clickable to go to profile */}
      <button 
        onClick={() => setActiveTab('profile')}
        className="mx-4 mb-2 rounded-[20px] bg-temple-grad p-3 text-left text-white shadow-temple transition-transform hover:-translate-y-0.5 relative overflow-hidden"
      >
        <div className="pointer-events-none absolute -right-10 -top-10 h-32 w-32 mandala-bg" />
        <div className="relative flex items-center gap-3">
          <div className="w-11 h-11 bg-gold-grad rounded-full flex items-center justify-center text-maroon-dark font-cinzel font-bold text-lg ring-2 ring-white/40">
            {user?.name?.charAt(0)}
          </div>
          <div className="min-w-0">
            <p className="font-bold truncate">{user?.name}</p>
            <p className="text-xs text-white/70 capitalize">{user?.role?.replace('_', ' ')}</p>
          </div>
        </div>
      </button>

      {/* Navigation - scrollable if needed */}
      <nav className="flex-1 px-3 py-2 space-y-1 overflow-y-auto min-h-0 custom-scrollbar">
        {tabs.map((tab) => (
          <button
            key={tab.id}
            onClick={() => setActiveTab(tab.id)}
            className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-2xl text-[15px] transition-all ${
              activeTab === tab.id 
                ? 'bg-saffron-grad text-white font-semibold shadow-soft' 
                : 'text-ink-soft hover:bg-cream hover:text-ink'
            }`}
            data-testid={`sidebar-${tab.id}`}
          >
            <div className="relative">
              <tab.icon className="w-5 h-5" />
              {tab.id === 'shop' && cartCount > 0 && (
                <span className="absolute -top-1 -right-1 bg-sindoor text-white text-[10px] font-bold w-4 h-4 rounded-full flex items-center justify-center">
                  {cartCount}
                </span>
              )}
              {tab.id === 'messages' && tab.badge > 0 && (
                <span className="absolute -top-1 -right-1 bg-sindoor text-white text-[10px] font-bold w-4 h-4 rounded-full flex items-center justify-center">
                  {tab.badge > 9 ? '9+' : tab.badge}
                </span>
              )}
            </div>
            <span>{tab.label}</span>
          </button>
        ))}
      </nav>

      {/* Logout - always visible at bottom */}
      <div className="p-3 flex-shrink-0">
        <button 
          onClick={logout}
          className="w-full flex items-center gap-3 px-3 py-2.5 rounded-2xl text-sindoor hover:bg-sindoor/10 transition-colors"
          data-testid="sidebar-logout"
        >
          <LogOut className="w-5 h-5" />
          <span>{t('nav.logout')}</span>
        </button>
      </div>
    </div>
  );
}

// Bottom Navigation Component for Mobile
export function BottomNav({ activeTab, setActiveTab, unreadMessages }) {
  const { cartCount } = useCart();
  const [showMore, setShowMore] = useState(false);
  const { t } = useTranslation();
  
  const mainTabs = [
    { id: 'home', icon: OmIcon, label: t('nav.home') },
    { id: 'activity', icon: ClipboardList, label: t('sidebar.myActivity') },
    { id: 'priests', icon: UserRoundCheck, label: t('nav.priests') },
    { id: 'shop', icon: ShoppingBag, label: t('nav.store') },
    { id: 'more', icon: Menu, label: t('sidebar.more'), isMore: true },
  ];

  const moreTabs = [
    { id: 'consultation', icon: Video, label: t('astrology.consultation.title') },
    { id: 'classes', icon: BookOpen, label: t('nav.classes') },
    { id: 'live', icon: Play, label: t('sidebar.liveEvents') },
    { id: 'mantras', icon: Music, label: t('sidebar.mantras') },
    { id: 'scriptures', icon: BookOpen, label: t('scriptures.title') },
    { id: 'temples', icon: Landmark, label: t('nav.temples') },
    { id: 'astrology', icon: Sun, label: t('nav.astrology') },
    { id: 'calendar', icon: Calendar, label: t('nav.festivals') },
    { id: 'feed', icon: Rss, label: t('sidebar.spiritualFeed') },
    { id: 'messages', icon: MessageSquare, label: t('sidebar.messages'), badge: unreadMessages },
    { id: 'profile', icon: User, label: t('sidebar.myAccount') },
  ];

  return (
    <>
      {/* More Menu Overlay */}
      {showMore && (
        <div className="fixed inset-0 z-40 bg-ink/30 backdrop-blur-[2px] animate-rise" onClick={() => setShowMore(false)}>
          <div className="absolute bottom-24 left-3 right-3 bg-white rounded-[28px] shadow-lift p-5" onClick={e => e.stopPropagation()}>
            <div className="mx-auto -mt-2 mb-3 h-1 w-10 rounded-full bg-line" />
            <div className="flex justify-between items-center mb-4">
              <h3 className="font-cinzel font-semibold text-maroon">{t('priest.profile.services')}</h3>
              <button onClick={() => setShowMore(false)} className="p-1">
                <X className="w-5 h-5 text-gray-400" />
              </button>
            </div>
            <div className="grid grid-cols-4 gap-3">
              {moreTabs.map((tab) => (
                <button
                  key={tab.id}
                  onClick={() => {
                    setActiveTab(tab.id);
                    setShowMore(false);
                  }}
                  className="flex flex-col items-center p-2 rounded-2xl hover:bg-cream transition-colors active:scale-95"
                >
                  <div className="relative">
                    <div className="icon-bubble text-saffron w-12 h-12 mb-1">
                      <tab.icon className="w-5 h-5" />
                    </div>
                    {tab.badge > 0 && (
                      <span className="absolute -top-1 -right-1 bg-red-500 text-white text-xs w-5 h-5 rounded-full flex items-center justify-center">
                        {tab.badge > 9 ? '9+' : tab.badge}
                      </span>
                    )}
                  </div>
                  <span className="text-xs text-gray-600 text-center leading-tight">{tab.label}</span>
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Bottom Navigation Bar */}
      <div className="fixed bottom-3 left-3 right-3 bg-white/95 backdrop-blur-xl rounded-[26px] shadow-lift px-1.5 py-1.5 z-50 lg:hidden" style={{ marginBottom: 'env(safe-area-inset-bottom)' }}>
      <div className="flex justify-around items-center">
        {mainTabs.map((tab) => (
          <button
            key={tab.id}
            onClick={() => tab.isMore ? setShowMore(!showMore) : setActiveTab(tab.id)}
            className={`flex flex-col items-center py-1.5 px-3 rounded-2xl transition-all active:scale-95 ${
              (tab.isMore && showMore) || (activeTab === tab.id && !tab.isMore) ? 'text-saffron-dark bg-saffron/10' : 'text-ink-soft'
            }`}
            data-testid={`nav-${tab.id}`}
          >
            <div className="relative">
              <tab.icon className={`w-6 h-6 ${(activeTab === tab.id || (tab.isMore && showMore)) ? 'stroke-[2.5]' : ''}`} />
              {tab.id === 'shop' && cartCount > 0 && (
                <span className="absolute -top-1 -right-1 bg-sindoor text-white text-[10px] font-bold w-4 h-4 rounded-full flex items-center justify-center">
                  {cartCount}
                </span>
              )}
            </div>
            <span className={`text-xs mt-1 ${(activeTab === tab.id || (tab.isMore && showMore)) ? 'font-semibold' : ''}`}>
              {tab.label}
            </span>
          </button>
        ))}
      </div>
    </div>
    </>
  );
}
