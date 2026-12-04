import React, { useState, useEffect } from 'react';
import {
  Star, ChevronRight, UserRoundCheck, Sparkles, ShoppingBag, Landmark, Play, Music,
  Video, BookOpen, Moon, Sunrise, Sunset, CalendarDays, BadgeCheck,
} from 'lucide-react';
import api from '../../../../lib/api';
import { useAuth } from '../../../../contexts/AuthContext';
import { useTranslation } from 'react-i18next';
import LanguageSelector from '../../../../components/LanguageSelector';
import { Enter, GreetingBanner, QuickAction, SectionHeader, Skeleton, GradientTile, Pill } from '../../../../components/ui/divine';
import { PostCard } from './FeedTab';

export function HomeTab({ setActiveTab, setSelectedPriest, isDesktop }) {
  const { user } = useAuth();
  const { t } = useTranslation();
  const [priests, setPriests] = useState([]);
  const [festivals, setFestivals] = useState([]);
  const [horoscope, setHoroscope] = useState(null);
  const [priestPosts, setPriestPosts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [panchang, setPanchang] = useState(null);

  useEffect(() => {
    fetchData();
  }, []);

  const fetchData = async () => {
    api.get('/api/panchang/today').then((r) => setPanchang(r.data)).catch(() => {});
    try {
      const requests = [
        api.get('/api/priests?limit=3'),
        api.get('/api/festivals/upcoming?limit=3'),
        api.get('/api/posts/feed?limit=5')
      ];
      if (user?.nakshatra || user?.date_of_birth) {
        requests.push(api.get('/api/horoscope/personalized'));
      }
      const results = await Promise.all(requests);
      setPriests(results[0].data.priests || []);
      setFestivals(results[1].data.festivals || []);
      setPriestPosts(results[2].data.posts || []);
      if (results[3]) setHoroscope(results[3].data);
    } catch (error) {
      console.error('Error:', error);
    } finally {
      setLoading(false);
    }
  };

  const firstName = (user?.name || '').trim().split(' ')[0];
  const cell = (label, v) => (
    <div className="min-w-0">
      <p className="text-[11px] font-bold uppercase tracking-wider text-white/60">{label}</p>
      <p className="truncate text-[15px] font-bold">{v?.name || v || '—'}</p>
    </div>
  );

  return (
    <div className={`pb-28 lg:pb-10 ${isDesktop ? 'px-8 pt-6 max-w-6xl mx-auto' : 'px-4 pt-3'}`}>
      {/* Top bar */}
      <div className="mb-4 flex items-center justify-between">
        <div className="flex items-center gap-3">
          {!isDesktop && (
            <img src="/temple-logo.png" alt="Divine" className="h-10 w-10 rounded-xl object-cover shadow-soft" />
          )}
          <span className="text-sm font-medium text-ink-soft">
            {new Date().toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' })}
          </span>
        </div>
        <LanguageSelector className="text-ink" />
      </div>

      <Enter>
        <GreetingBanner
          title={
            <button onClick={() => setActiveTab('profile')} className="text-left" data-testid="home-user-name">
              {t('dashboard.namaste')}{firstName ? `, ${firstName}` : ''} 🙏
            </button>
          }
          subtitle={t('dashboard.blessing', 'May your day be blessed')}
        />
      </Enter>

      {/* Quick actions */}
      <div className={`mt-6 grid grid-cols-4 ${isDesktop ? 'gap-6 rounded-[24px] bg-white p-4 shadow-soft' : 'gap-1'}`}>
        {[
          { icon: UserRoundCheck, label: t('nav.priests'), tab: 'priests', color: 'text-saffron' },
          { icon: Sparkles, label: t('nav.astrology'), tab: 'astrology', color: 'text-iris' },
          { icon: ShoppingBag, label: t('nav.store'), tab: 'shop', color: 'text-peacock' },
          { icon: Landmark, label: t('nav.temples'), tab: 'temples', color: 'text-lotus' },
        ].map((a, i) => (
          <Enter key={a.tab} index={i + 1}>
            <QuickAction icon={a.icon} label={a.label} color={a.color} onClick={() => setActiveTab(a.tab)} testId={`quick-${a.tab}`} />
          </Enter>
        ))}
      </div>

      {/* Explore */}
      <SectionHeader title={t('dashboard.explore', 'Explore')} />
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4 lg:gap-4">
        <GradientTile gradient="temple" icon={Play} title={t('sidebar.liveEvents')} caption="Aartis & pujas live" onClick={() => setActiveTab('live')} />
        <GradientTile gradient="saffron" icon={Music} title={t('sidebar.mantras')} caption="Bhajans, aartis, chants" onClick={() => setActiveTab('mantras')} />
        <GradientTile gradient="cosmic" icon={Video} title={t('astrology.consultation.title')} caption="Talk to an astrologer" onClick={() => setActiveTab('consultation')} />
        <GradientTile gradient="peacock" icon={BookOpen} title={t('scriptures.title')} caption="Gita, Vedas & more" onClick={() => setActiveTab('scriptures')} />
      </div>

      <div className={isDesktop ? 'grid grid-cols-2 gap-8' : ''}>
        {/* Panchang */}
        <div>
          <SectionHeader title={t('panchang.title', "Today's Panchang")} action={t('common.viewAll')} onAction={() => setActiveTab('calendar')} />
          {!panchang ? (
            <Skeleton className="h-[200px]" />
          ) : (
            <Enter className="relative overflow-hidden rounded-[24px] bg-temple-grad p-5 text-white shadow-temple">
              <div className="pointer-events-none absolute -right-20 -top-20 h-60 w-60 mandala-bg animate-spin-slower" />
              <div className="relative flex items-center justify-between gap-3">
                <p className="text-[17px] font-extrabold">{panchang.day_name} · {panchang.date}</p>
                <Pill className="bg-gold/20 text-gold"><Moon className="h-3.5 w-3.5" />{panchang.hindu_month}</Pill>
              </div>
              <div className="relative mt-5 grid grid-cols-2 gap-x-4 gap-y-4">
                {cell('Tithi', panchang.tithi && `${panchang.tithi.name}${panchang.tithi.paksha ? ` · ${panchang.tithi.paksha}` : ''}`)}
                {cell('Nakshatra', panchang.nakshatra)}
                {cell('Yoga', panchang.yoga)}
                {cell('Karana', panchang.karana)}
              </div>
              <div className="relative my-4 h-px bg-white/15" />
              <div className="relative grid grid-cols-2 gap-4">
                {[[Sunrise, 'Sunrise', panchang.sunrise], [Sunset, 'Sunset', panchang.sunset]].map(([Icon, label, v]) => (
                  <div key={label} className="flex items-center gap-2">
                    <span className="flex h-8 w-8 items-center justify-center rounded-full bg-white/10"><Icon className="h-4 w-4 text-gold" /></span>
                    <div>
                      <p className="text-[11px] text-white/60">{label}</p>
                      <p className="font-bold">{v}</p>
                    </div>
                  </div>
                ))}
              </div>
            </Enter>
          )}
        </div>

        {/* Horoscope */}
        <div>
          <SectionHeader title={t('astrology.horoscope.todaysHoroscope')} action={t('common.viewAll')} onAction={() => setActiveTab('astrology')} />
          {horoscope ? (
            <Enter className="relative h-[calc(100%-3.75rem)] min-h-[200px] overflow-hidden rounded-[24px] bg-cosmic-grad p-5 text-white shadow-cosmic">
              <div className="pointer-events-none absolute inset-0 opacity-60" style={{ backgroundImage: 'radial-gradient(1px 1px at 20% 30%, white, transparent), radial-gradient(1px 1px at 70% 20%, white, transparent), radial-gradient(1.5px 1.5px at 85% 70%, white, transparent), radial-gradient(1px 1px at 40% 80%, white, transparent)' }} />
              <div className="relative flex items-start justify-between">
                <div>
                  <p className="font-cinzel text-lg font-bold">{horoscope.user_sign_name} <span className="text-cosmic-accent">({horoscope.user_sign_hindi})</span></p>
                  {horoscope.user_nakshatra && <p className="text-sm text-white/70">{horoscope.user_nakshatra}</p>}
                </div>
                <span className="flex h-11 w-11 items-center justify-center rounded-full bg-white/10"><Star className="h-5 w-5 fill-gold text-gold" /></span>
              </div>
              <p className="relative mt-3 text-sm leading-relaxed text-white/90">
                {horoscope.data?.daily_prediction?.prediction || 'Today brings positive energy your way. Trust your instincts and embrace new opportunities.'}
              </p>
              <div className="relative mt-4 flex flex-wrap gap-2 text-xs">
                {horoscope.data?.daily_prediction?.lucky_number && <Pill className="bg-white/15">Lucky no. {horoscope.data.daily_prediction.lucky_number}</Pill>}
                {horoscope.data?.daily_prediction?.lucky_color && <Pill className="bg-white/15">Colour: {horoscope.data.daily_prediction.lucky_color}</Pill>}
              </div>
            </Enter>
          ) : (
            <Enter className="relative flex min-h-[200px] flex-col justify-between overflow-hidden rounded-[24px] bg-cosmic-grad p-5 text-white shadow-cosmic">
              <div className="pointer-events-none absolute inset-0 opacity-60" style={{ backgroundImage: 'radial-gradient(1px 1px at 20% 30%, white, transparent), radial-gradient(1px 1px at 70% 20%, white, transparent), radial-gradient(1.5px 1.5px at 85% 70%, white, transparent), radial-gradient(1px 1px at 40% 80%, white, transparent)' }} />
              <div className="relative">
                <Sparkles className="h-7 w-7 text-gold" />
                <p className="mt-3 font-cinzel text-lg font-bold">Your daily horoscope</p>
                <p className="mt-1 text-sm text-white/75">Add your birth date or nakshatra to see a reading made for you each day.</p>
              </div>
              <button onClick={() => setActiveTab('profile')} className="relative mt-4 self-start rounded-full bg-white px-4 py-2 text-sm font-bold text-cosmic-bg transition-transform active:scale-95">
                {t('profile.edit')}
              </button>
            </Enter>
          )}
        </div>
      </div>

      <div className={isDesktop ? 'grid grid-cols-2 gap-8' : ''}>
        {/* Upcoming festivals */}
        <div>
          <SectionHeader title={t('festivals.upcoming')} action={t('common.viewAll')} onAction={() => setActiveTab('calendar')} />
          <div className={`${isDesktop ? 'grid grid-cols-1 gap-3' : '-mx-4 flex snap-x gap-3 overflow-x-auto px-4 pb-2'} scrollbar-hide`}>
            {loading && festivals.length === 0 && [0, 1, 2].map((i) => <Skeleton key={i} className={isDesktop ? 'h-20' : 'h-32 w-48 flex-shrink-0'} />)}
            {festivals.map((festival, idx) => (
              <Enter key={idx} index={idx} className={`${isDesktop ? 'flex items-center gap-4' : 'w-48 flex-shrink-0 snap-start'} relative overflow-hidden rounded-[22px] p-4 text-white shadow-soft ${FESTIVAL_GRADIENTS[idx % FESTIVAL_GRADIENTS.length]}`}>
                <div className="pointer-events-none absolute -right-6 -top-6 h-20 w-20 rounded-full bg-white/15" />
                <span className={`relative flex h-11 w-11 flex-shrink-0 flex-col items-center justify-center rounded-2xl bg-white/20 leading-none backdrop-blur ${isDesktop ? '' : 'mb-3'}`}>
                  <CalendarDays className="h-5 w-5" />
                </span>
                <div className="relative min-w-0 flex-1">
                  <p className="truncate font-bold">{festival.name}</p>
                  <p className="text-xs text-white/85">{festival.display_date}</p>
                </div>
                <Pill className={`relative bg-white/25 ${isDesktop ? '' : 'mt-2'}`}>
                  {festival.days_until === 0 ? 'Today' : festival.days_until === 1 ? 'Tomorrow' : `in ${festival.days_until} days`}
                </Pill>
              </Enter>
            ))}
            {!loading && festivals.length === 0 && <p className="py-4 text-sm text-ink-soft">No upcoming festivals</p>}
          </div>
        </div>

        {/* Featured priests */}
        <div>
          <SectionHeader title={t('nav.priests')} action={t('common.viewAll')} onAction={() => setActiveTab('priests')} />
          {loading ? (
            <div className="space-y-3">{[0, 1, 2].map((i) => <Skeleton key={i} className="h-20" />)}</div>
          ) : (
            <div className="space-y-3">
              {priests.map((priest, i) => (
                <Enter key={priest.id} index={i}>
                  <button
                    onClick={() => { setSelectedPriest(priest); setActiveTab('priest-detail'); }}
                    className="group flex w-full items-center gap-4 rounded-[20px] bg-white p-3.5 text-left shadow-soft transition-all hover:-translate-y-0.5 hover:shadow-lift active:scale-[0.98]"
                    data-testid={`priest-${priest.id}`}
                  >
                    <span className="relative flex h-14 w-14 flex-shrink-0 items-center justify-center rounded-full bg-saffron-grad font-cinzel text-xl font-bold text-white shadow-soft">
                      {priest.user_name?.charAt(0)}
                      {priest.is_verified !== false && (
                        <BadgeCheck className="absolute -bottom-0.5 -right-0.5 h-5 w-5 rounded-full bg-white fill-leaf text-white" />
                      )}
                    </span>
                    <div className="min-w-0 flex-1">
                      <p className="truncate font-bold text-ink">{priest.user_name}</p>
                      <p className="truncate text-sm text-ink-soft">{priest.specializations?.slice(0, 2).join(' · ')}</p>
                      <Pill className="mt-1 bg-gold/15 text-gold-dark"><Star className="h-3 w-3 fill-gold text-gold" />{priest.rating} · {priest.total_reviews} reviews</Pill>
                    </div>
                    <span className="flex h-9 w-9 items-center justify-center rounded-full bg-cream text-saffron-dark transition-colors group-hover:bg-saffron group-hover:text-white">
                      <ChevronRight className="h-5 w-5" />
                    </span>
                  </button>
                </Enter>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Updates from priests */}
      {priestPosts.length > 0 && (
        <div>
          <SectionHeader title={t('sidebar.spiritualFeed')} action={t('common.viewAll')} onAction={() => setActiveTab('feed')} />
          <div className="space-y-4">
            {priestPosts.slice(0, 3).map((post) => (
              <PostCard key={post.id} post={post} />
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

const FESTIVAL_GRADIENTS = ['bg-saffron-grad', 'bg-temple-grad', 'bg-[linear-gradient(135deg,#E84A8A,#A3283C)]', 'bg-[linear-gradient(135deg,#0E9F9A,#2E9E5B)]'];
