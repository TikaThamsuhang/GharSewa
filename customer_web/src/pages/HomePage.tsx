import { useEffect, useMemo, useState, type ComponentType, type FormEvent } from 'react';
import { useQuery } from '@tanstack/react-query';
import {
  AirVent,
  ArrowRight,
  CheckCircle2,
  Droplets,
  Gauge,
  Hammer,
  Home,
  LogOut,
  MapPin,
  Menu,
  MessageCircle,
  Paintbrush,
  Phone,
  RotateCcw,
  Search,
  ShieldCheck,
  Sparkles,
  Star,
  Tv,
  Wrench,
  X,
  Zap,
} from 'lucide-react';
import {
  customerTokenStorage,
  discoveryApi,
  extractApiError,
  type CustomerUser,
  type PublicTechnician,
  type ServiceCategory,
  type ServiceItem,
} from '../api/discoveryApi';
import { BrandLogo } from '../components/BrandLogo';
import {
  buildTelUrl,
  buildWhatsAppUrl,
  CustomerAuthModal,
  MyBookingsDrawer,
  ServiceRequestModal,
} from '../components/CustomerManagedModals';

const GHORAHI_WARDS = Array.from({ length: 19 }, (_, idx) => idx + 1);

const POPULAR_SEARCHES = [
  { label: 'Plumbing', query: 'plumbing' },
  { label: 'Electrical', query: 'electrical' },
  { label: 'AC & Fridge', query: 'ac' },
  { label: 'Water Pump', query: 'pump' },
];

function getCategoryIcon(slug: string, name: string): ComponentType<{ className?: string }> {
  const key = `${slug} ${name}`.toLowerCase();
  if (key.includes('plumb')) return Droplets;
  if (key.includes('electr')) return Zap;
  if (key.includes('appliance')) return Tv;
  if (key.includes('ac') || key.includes('refriger')) return AirVent;
  if (key.includes('pump') || key.includes('motor')) return Gauge;
  if (key.includes('carpent')) return Hammer;
  if (key.includes('paint')) return Paintbrush;
  if (key.includes('clean')) return Sparkles;
  if (key.includes('maint')) return Home;
  return Wrench;
}

function formatPriceRange(min: string | null, max: string | null): string {
  if (min && max) {
    return `NPR ${Number(min).toLocaleString()} – ${Number(max).toLocaleString()}`;
  }
  if (min) return `From NPR ${Number(min).toLocaleString()}`;
  if (max) return `Up to NPR ${Number(max).toLocaleString()}`;
  return 'By quote / inspection';
}

function formatWardList(tech: PublicTechnician): string {
  if (!tech.service_areas.length) return 'Ghorahi';
  const wards = tech.service_areas
    .filter((a) => a.ward_number !== null)
    .map((a) => a.ward_number as number)
    .sort((a, b) => a - b);
  const uniqueWards = [...new Set(wards)];
  if (uniqueWards.length > 0) {
    const shown = uniqueWards.slice(0, 4).join(', ');
    const more = uniqueWards.length > 4 ? ` +${uniqueWards.length - 4}` : '';
    return `Ghorahi Wards ${shown}${more}`;
  }
  return `${tech.service_areas[0].city} (All Wards)`;
}

function technicianMatchesWard(tech: PublicTechnician, ward: number | null): boolean {
  if (ward === null) return true;
  return tech.service_areas.some(
    (area) => area.ward_number === ward || area.ward_number === null,
  );
}

function getInitials(name: string): string {
  return name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase() ?? '')
    .join('');
}

export function HomePage() {
  const [searchInput, setSearchInput] = useState('');
  const [submittedSearch, setSubmittedSearch] = useState('');
  const [selectedCategorySlug, setSelectedCategorySlug] = useState<string>('');
  const [selectedServiceId, setSelectedServiceId] = useState<string>('');
  const [selectedWard, setSelectedWard] = useState<number | null>(null);
  const [availableOnly, setAvailableOnly] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [inspectedTech, setInspectedTech] = useState<PublicTechnician | null>(null);
  const [currentUser, setCurrentUser] = useState<CustomerUser | null>(null);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [requestService, setRequestService] = useState<ServiceItem | null>(null);
  const [choiceService, setChoiceService] = useState<ServiceItem | null>(null);
  const [bookingsOpen, setBookingsOpen] = useState(false);

  useEffect(() => {
    if (customerTokenStorage.getAccess()) {
      void discoveryApi
        .getMe()
        .then((u) => setCurrentUser(u))
        .catch(() => customerTokenStorage.clear());
    }
  }, []);

  const configQuery = useQuery({
    queryKey: ['public-platform-config'],
    queryFn: discoveryApi.getConfig,
  });

  const config = configQuery.data;
  const isManaged = config ? config.managed_services_enabled : true;

  const categoriesQuery = useQuery({
    queryKey: ['public-categories'],
    queryFn: discoveryApi.getCategories,
  });

  const servicesQuery = useQuery({
    queryKey: ['public-services', selectedCategorySlug, submittedSearch],
    queryFn: () =>
      discoveryApi.getServices({
        category: selectedCategorySlug || undefined,
        search: submittedSearch.trim() || undefined,
      }),
  });

  const techniciansQuery = useQuery({
    queryKey: [
      'public-technicians',
      selectedCategorySlug,
      selectedServiceId,
      submittedSearch,
      availableOnly,
    ],
    enabled: Boolean(config && !isManaged),
    queryFn: () =>
      discoveryApi.getTechnicians({
        category: selectedCategorySlug || undefined,
        service: selectedServiceId || undefined,
        search: submittedSearch.trim() || undefined,
        is_available: availableOnly ? true : undefined,
      }),
  });

  const categories = categoriesQuery.data ?? [];
  const services = servicesQuery.data ?? [];
  const allTechnicians = techniciansQuery.data ?? [];

  const filteredTechnicians = useMemo(
    () => allTechnicians.filter((t) => technicianMatchesWard(t, selectedWard)),
    [allTechnicians, selectedWard],
  );

  const activeCategory = useMemo(
    () => categories.find((c) => c.slug === selectedCategorySlug) ?? null,
    [categories, selectedCategorySlug],
  );

  const activeService = useMemo(
    () => services.find((s) => s.id === selectedServiceId) ?? null,
    [services, selectedServiceId],
  );

  const hasActiveFilters = Boolean(
    selectedCategorySlug ||
      selectedServiceId ||
      submittedSearch ||
      selectedWard !== null ||
      availableOnly,
  );

  const handleSearchSubmit = (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    setSubmittedSearch(searchInput.trim());
    setSelectedServiceId('');
    const target = document.getElementById('technicians');
    target?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };

  const handleCategorySelect = (cat: ServiceCategory) => {
    if (selectedCategorySlug === cat.slug) {
      setSelectedCategorySlug('');
      setSelectedServiceId('');
    } else {
      setSelectedCategorySlug(cat.slug);
      setSelectedServiceId('');
    }
    const target = document.getElementById('technicians');
    target?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };

  const handleQuickPopular = (query: string) => {
    setSearchInput(query);
    setSubmittedSearch(query);
    setSelectedCategorySlug('');
    setSelectedServiceId('');
    const target = document.getElementById('technicians');
    target?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };

  const clearAllFilters = () => {
    setSearchInput('');
    setSubmittedSearch('');
    setSelectedCategorySlug('');
    setSelectedServiceId('');
    setSelectedWard(null);
    setAvailableOnly(false);
  };

  return (
    <div className="min-h-screen flex flex-col bg-canvas text-ink font-sans">
      {/* Top Navigation */}
      <header className="sticky top-0 z-30 bg-canvas/95 backdrop-blur-xs border-b border-hairline">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-18 flex items-center justify-between gap-4">
          <div className="flex items-center gap-6">
            <a href="#top" aria-label="GharSewa Home">
              <BrandLogo />
            </a>

            <div className="hidden md:flex items-center gap-1.5 pl-5 border-l border-hairline text-xs">
              <MapPin className="h-3.5 w-3.5 text-teal shrink-0" />
              <label htmlFor="nav-ward-select" className="sr-only">
                Select Ghorahi Ward
              </label>
              <select
                id="nav-ward-select"
                value={selectedWard ?? ''}
                onChange={(e) =>
                  setSelectedWard(e.target.value ? Number(e.target.value) : null)
                }
                className="bg-transparent font-semibold text-hearth focus:outline-none cursor-pointer pr-1"
              >
                <option value="">All Ghorahi Wards</option>
                {GHORAHI_WARDS.map((w) => (
                  <option key={w} value={w}>
                    Ward {w}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <nav className="hidden md:flex items-center gap-7 text-sm font-semibold text-ink/75">
            <a href="#services" className="hover:text-teal transition-colors">
              Services
            </a>
            {!isManaged && (
              <a href="#technicians" className="hover:text-teal transition-colors">
                Verified Pros
              </a>
            )}
            <a href="#pricing-model" className="hover:text-teal transition-colors">
              How It Works
            </a>
          </nav>

          <div className="hidden md:flex items-center gap-3">
            {currentUser ? (
              <>
                <button
                  type="button"
                  onClick={() => setBookingsOpen(true)}
                  className="rounded-sm bg-teal hover:bg-teal-dark px-3.5 py-2 text-xs font-semibold text-white cursor-pointer"
                >
                  My Bookings ({currentUser.first_name})
                </button>
                <button
                  type="button"
                  onClick={() => {
                    customerTokenStorage.clear();
                    setCurrentUser(null);
                  }}
                  title="Sign Out"
                  className="rounded-sm border border-hairline px-2.5 py-2 text-xs font-semibold text-hearth hover:bg-paper cursor-pointer"
                >
                  <LogOut className="h-3.5 w-3.5" />
                </button>
              </>
            ) : (
              <button
                type="button"
                onClick={() => setAuthModalOpen(true)}
                className="rounded-sm border border-hairline bg-paper px-3.5 py-2 text-xs font-semibold text-hearth hover:border-teal cursor-pointer"
              >
                Sign In
              </button>
            )}
            <a
              href="#services"
              className="rounded-sm bg-hearth hover:bg-teal-dark px-4 py-2 text-xs font-semibold text-white transition-colors"
            >
              Request Service
            </a>
          </div>

          <button
            type="button"
            onClick={() => setMobileMenuOpen((v) => !v)}
            aria-label="Toggle navigation menu"
            className="md:hidden p-2 rounded-sm border border-hairline bg-paper text-hearth cursor-pointer"
          >
            {mobileMenuOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </button>
        </div>

        {/* Mobile Drawer */}
        {mobileMenuOpen && (
          <div className="md:hidden border-t border-hairline bg-paper px-4 py-4 space-y-3">
            <div className="flex items-center gap-2 rounded-sm border border-hairline px-3 py-2 text-sm">
              <MapPin className="h-4 w-4 text-teal shrink-0" />
              <select
                aria-label="Ghorahi Ward Filter"
                value={selectedWard ?? ''}
                onChange={(e) =>
                  setSelectedWard(e.target.value ? Number(e.target.value) : null)
                }
                className="w-full bg-transparent font-medium text-hearth focus:outline-none"
              >
                <option value="">All Ghorahi Wards (1–19)</option>
                {GHORAHI_WARDS.map((w) => (
                  <option key={w} value={w}>
                    Ghorahi • Ward {w}
                  </option>
                ))}
              </select>
            </div>
            <div className="flex flex-col gap-2 text-sm font-semibold text-ink">
              <a
                href="#services"
                onClick={() => setMobileMenuOpen(false)}
                className="py-1.5 border-b border-hairline/60"
              >
                Services
              </a>
              <a
                href="#technicians"
                onClick={() => setMobileMenuOpen(false)}
                className="py-1.5 border-b border-hairline/60"
              >
                Verified Pros
              </a>
              <a
                href="#pricing-model"
                onClick={() => setMobileMenuOpen(false)}
                className="py-1.5"
              >
                How Pricing Works
              </a>
            </div>
          </div>
        )}
      </header>

      <main id="top" className="flex-1">
        {/* Split Editorial Hero */}
        <section className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-8 pb-10 lg:pt-11 lg:pb-12">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-10 items-center">
            <div className="lg:col-span-7 space-y-5">
              <div className="inline-flex items-center gap-2 border border-hearth/15 bg-paper px-3 py-1 rounded-sm text-[11px] font-bold tracking-[0.08em] uppercase text-hearth">
                <span className="h-1.5 w-1.5 rounded-full bg-roof" />
                Ghorahi, Dang &bull; Wards 1–19
              </div>

              <h1 className="font-display text-3xl sm:text-4xl lg:text-[2.75rem] font-extrabold tracking-[-0.025em] text-hearth leading-[1.08]">
                Skilled technicians for your home, priced clearly before work begins.
              </h1>

              <p className="text-[15px] sm:text-base text-muted max-w-xl leading-relaxed">
                Find citizenship-verified plumbers, electricians, AC specialists, and motor
                repair pros in Ghorahi—with itemized quotes upfront or on-site inspection
                first.
              </p>

              {/* High-Contrast Search + Ward Composer (Primary Conversion Action) */}
              <form
                onSubmit={handleSearchSubmit}
                className="bg-paper border border-hearth/25 focus-within:border-teal focus-within:ring-2 focus-within:ring-teal/15 rounded-md p-1.5 shadow-[0_4px_16px_rgba(7,59,62,0.06)] flex flex-col sm:flex-row items-stretch sm:items-center gap-1.5 transition-shadow"
              >
                <div className="flex items-center gap-2.5 flex-1 px-3 py-2">
                  <Search className="h-4 w-4 text-teal shrink-0" />
                  <input
                    type="text"
                    value={searchInput}
                    onChange={(e) => setSearchInput(e.target.value)}
                    placeholder="What needs fixing? (e.g. pipe leak, AC, wiring)"
                    aria-label="Search home services or technicians"
                    className="w-full text-sm font-medium text-ink placeholder:text-subtle bg-transparent focus:outline-none"
                  />
                  {searchInput && (
                    <button
                      type="button"
                      onClick={() => {
                        setSearchInput('');
                        setSubmittedSearch('');
                      }}
                      aria-label="Clear search text"
                      className="text-subtle hover:text-ink cursor-pointer"
                    >
                      <X className="h-4 w-4" />
                    </button>
                  )}
                </div>

                <div className="hidden sm:block w-px h-7 bg-hairline" />

                <div className="flex items-center gap-2 px-3 py-2 sm:w-40">
                  <MapPin className="h-4 w-4 text-teal shrink-0" />
                  <select
                    aria-label="Select Ghorahi Ward"
                    value={selectedWard ?? ''}
                    onChange={(e) =>
                      setSelectedWard(e.target.value ? Number(e.target.value) : null)
                    }
                    className="w-full text-sm font-semibold text-hearth bg-transparent focus:outline-none cursor-pointer"
                  >
                    <option value="">All Wards</option>
                    {GHORAHI_WARDS.map((w) => (
                      <option key={w} value={w}>
                        Ward {w}
                      </option>
                    ))}
                  </select>
                </div>

                <button
                  type="submit"
                  className="rounded-sm bg-teal hover:bg-teal-dark px-5 py-2.5 text-sm font-semibold text-white transition-colors shrink-0 cursor-pointer"
                >
                  Find Pros
                </button>
              </form>

              <div className="flex flex-wrap items-center gap-x-4 gap-y-2 text-xs text-muted pt-0.5">
                <span className="font-semibold uppercase tracking-wider text-subtle">
                  Popular:
                </span>
                {POPULAR_SEARCHES.map((item) => (
                  <button
                    key={item.label}
                    type="button"
                    onClick={() => handleQuickPopular(item.query)}
                    className="font-medium underline decoration-hearth/25 underline-offset-4 hover:text-teal hover:decoration-teal transition-colors cursor-pointer"
                  >
                    {item.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Editorial Photography Frame */}
            <div className="lg:col-span-5">
              <figure className="border border-hairline bg-paper rounded-md overflow-hidden">
                <div className="aspect-[16/11] bg-teal-soft overflow-hidden">
                  <img
                    src="/images/hero-technician.jpg"
                    alt="Verified GharSewa technician inspecting a split AC unit inside a Ghorahi home"
                    className="w-full h-full object-cover object-center"
                  />
                </div>
                <figcaption className="px-4 py-2.5 border-t border-hairline flex items-center justify-between gap-3 text-xs">
                  <span className="inline-flex items-center gap-1.5 font-semibold text-hearth">
                    <ShieldCheck className="h-4 w-4 text-teal shrink-0" />
                    Citizenship ID checked before listing
                  </span>
                  <span className="tabular-nums font-medium text-subtle shrink-0">
                    NPR quotes
                  </span>
                </figcaption>
              </figure>
            </div>
          </div>

          {/* Grounded 3-Column Trust Ledger */}
          <div className="mt-9 border border-hairline bg-paper rounded-sm grid grid-cols-1 md:grid-cols-3 divide-y md:divide-y-0 md:divide-x divide-hairline">
            <div className="px-5 py-4">
              <p className="text-[11px] font-bold uppercase tracking-wider text-roof">
                01 / Identity Verified
              </p>
              <p className="mt-1 text-sm font-semibold text-hearth">
                Manual ID approval for every pro
              </p>
              <p className="mt-0.5 text-xs text-muted leading-relaxed">
                Technicians submit citizenship or national ID for review before appearing
                in public search.
              </p>
            </div>
            <div className="px-5 py-4">
              <p className="text-[11px] font-bold uppercase tracking-wider text-roof">
                02 / Price Transparency
              </p>
              <p className="mt-1 text-sm font-semibold text-hearth">
                No surprise billing at completion
              </p>
              <p className="mt-0.5 text-xs text-muted leading-relaxed">
                Approve an itemized labour + material quote upfront or agree on scope after
                inspection.
              </p>
            </div>
            <div className="px-5 py-4">
              <p className="text-[11px] font-bold uppercase tracking-wider text-roof">
                03 / Ghorahi Coverage
              </p>
              <p className="mt-1 text-sm font-semibold text-hearth">
                Ward-by-ward matching (1–19)
              </p>
              <p className="mt-0.5 text-xs text-muted leading-relaxed">
                See which verified tradespeople actively serve your Ghorahi ward with tracked
                support.
              </p>
            </div>
          </div>
        </section>

        {/* Service Categories Grid (Uniform Borders, Zero Orphan Gaps) */}
        <section id="services" className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-9">
          <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4 mb-6">
            <div>
              <p className="text-xs font-bold uppercase tracking-wider text-teal">
                Service Directory
              </p>
              <h2 className="mt-1 font-display text-2xl sm:text-3xl font-bold tracking-tight text-hearth">
                Browse trades for your home
              </h2>
            </div>
            <p className="text-sm text-muted max-w-md">
              Pick a category to filter specific household services and matching verified
              technicians below.
            </p>
          </div>

          {categoriesQuery.isLoading ? (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
              {Array.from({ length: 6 }).map((_, idx) => (
                <div
                  key={idx}
                  className="p-5 border border-hairline bg-paper rounded-sm animate-pulse space-y-3"
                >
                  <div className="h-8 w-8 bg-hairline rounded-xs" />
                  <div className="h-5 w-40 bg-hairline rounded-xs" />
                  <div className="h-3.5 w-full bg-hairline/70 rounded-xs" />
                </div>
              ))}
            </div>
          ) : categoriesQuery.isError ? (
            <div className="border border-hairline bg-paper p-6 rounded-sm flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <p className="text-sm font-semibold text-hearth">
                  Could not load service categories
                </p>
                <p className="text-xs text-muted mt-1">
                  {extractApiError(categoriesQuery.error)}
                </p>
              </div>
              <button
                type="button"
                onClick={() => void categoriesQuery.refetch()}
                className="inline-flex items-center gap-1.5 rounded-sm border border-hearth px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-hearth hover:text-white transition-colors cursor-pointer shrink-0"
              >
                <RotateCcw className="h-3.5 w-3.5" /> Retry
              </button>
            </div>
          ) : categories.length === 0 ? (
            <div className="border border-hairline bg-paper p-8 text-center text-sm text-muted rounded-sm">
              No active service categories are published yet.
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
              {categories.map((cat, idx) => {
                const Icon = getCategoryIcon(cat.slug, cat.name);
                const selected = selectedCategorySlug === cat.slug;
                return (
                  <button
                    key={cat.id}
                    type="button"
                    aria-pressed={selected}
                    onClick={() => handleCategorySelect(cat)}
                    className={`group text-left p-5 rounded-sm border transition-all cursor-pointer flex flex-col justify-between ${
                      selected
                        ? 'border-teal bg-teal-soft/55 ring-1 ring-teal/25'
                        : 'border-hairline bg-paper hover:border-hearth/40'
                    }`}
                  >
                    <div>
                      <div className="flex items-center justify-between mb-3.5">
                        <div
                          className={`h-9 w-9 rounded-sm border flex items-center justify-center transition-colors ${
                            selected
                              ? 'bg-teal text-white border-teal'
                              : 'bg-canvas text-hearth border-hairline group-hover:border-teal/40 group-hover:text-teal'
                          }`}
                        >
                          <Icon className="h-4 w-4" />
                        </div>
                        <span className="tabular-nums text-[11px] font-semibold text-subtle">
                          {String(idx + 1).padStart(2, '0')}
                        </span>
                      </div>

                      <h3 className="font-display text-base font-bold text-hearth">
                        {cat.name}
                      </h3>
                      <p className="mt-1 text-xs text-muted line-clamp-2 leading-relaxed">
                        {cat.description ||
                          'Verified household installation, diagnosis, and repair.'}
                      </p>
                    </div>

                    <div className="mt-4 pt-3 border-t border-hairline/70 flex items-center justify-between text-xs font-semibold">
                      <span className={selected ? 'text-teal' : 'text-hearth/80 group-hover:text-teal'}>
                        {selected ? 'Selected filter' : 'Explore services'}
                      </span>
                      <ArrowRight
                        className={`h-3.5 w-3.5 transition-transform ${
                          selected
                            ? 'text-teal translate-x-0.5'
                            : 'text-subtle group-hover:text-teal group-hover:translate-x-0.5'
                        }`}
                      />
                    </div>
                  </button>
                );
              })}
            </div>
          )}
        </section>

        {/* Integrated Service / Verified Technicians Discovery */}
        {isManaged ? (
          <section id="technicians" className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-9">
            <div className="border-b border-hairline pb-4 mb-5 flex flex-col md:flex-row md:items-end justify-between gap-4">
              <div>
                <p className="text-xs font-bold uppercase tracking-wider text-teal">
                  GHARSEWA Managed Services
                </p>
                <h2 className="mt-1 font-display text-2xl sm:text-3xl font-bold tracking-tight text-hearth">
                  {activeCategory ? `${activeCategory.name} Services` : 'Available Home Services'}
                </h2>
              </div>
              {config && (
                <div className="inline-flex flex-wrap items-center gap-2">
                  <a
                    href={buildWhatsAppUrl(
                      config.support_whatsapp,
                      'Namaste GHARSEWA Support, I would like to enquire about a home service.',
                    )}
                    target="_blank"
                    rel="noreferrer"
                    className="inline-flex items-center gap-1.5 rounded-sm bg-emerald-600 hover:bg-emerald-700 px-3.5 py-2 text-xs font-semibold text-white"
                  >
                    <MessageCircle className="h-3.5 w-3.5" />
                    Chat with Support
                  </a>
                  <a
                    href={buildTelUrl(config.support_phone)}
                    className="inline-flex items-center gap-1.5 rounded-sm border border-hairline bg-paper hover:bg-canvas px-3.5 py-2 text-xs font-semibold text-hearth"
                  >
                    <Phone className="h-3.5 w-3.5 text-teal" />
                    Call Support ({config.support_phone})
                  </a>
                </div>
              )}
            </div>

            {servicesQuery.isLoading ? (
              <p className="text-sm text-muted">Loading available services...</p>
            ) : services.length === 0 ? (
              <div className="border border-hairline bg-paper p-6 rounded-sm text-center">
                <p className="text-sm font-semibold text-hearth">No services match your filter.</p>
                {hasActiveFilters && (
                  <button
                    type="button"
                    onClick={clearAllFilters}
                    className="mt-3 rounded-sm border border-hairline px-3.5 py-1.5 text-xs font-semibold text-hearth cursor-pointer"
                  >
                    Reset Filters
                  </button>
                )}
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
                {services.map((svc) => (
                  <ManagedServiceCard
                    key={svc.id}
                    service={svc}
                    ward={selectedWard}
                    whatsappNumber={config?.support_whatsapp}
                    onRequest={() => setChoiceService(svc)}
                  />
                ))}
              </div>
            )}
          </section>
        ) : (
        <section id="technicians" className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-9">
          <div className="border-b border-hairline pb-4 mb-5 flex flex-col md:flex-row md:items-end justify-between gap-4">
            <div>
              <p className="text-xs font-bold uppercase tracking-wider text-teal">
                Verified Workforce
              </p>
              <h2 className="mt-1 font-display text-2xl sm:text-3xl font-bold tracking-tight text-hearth">
                {activeService
                  ? `Verified Pros for ${activeService.name}`
                  : activeCategory
                    ? `Verified ${activeCategory.name} Pros`
                    : 'Verified Professionals in Ghorahi'}
              </h2>
            </div>

            <div className="flex flex-wrap items-center gap-3">
              <label className="inline-flex items-center gap-2 text-xs font-semibold text-ink border border-hairline bg-paper px-3 py-1.5 rounded-sm cursor-pointer">
                <input
                  type="checkbox"
                  checked={availableOnly}
                  onChange={(e) => setAvailableOnly(e.target.checked)}
                  className="accent-teal"
                />
                Available now only
              </label>

              {hasActiveFilters && (
                <button
                  type="button"
                  onClick={clearAllFilters}
                  className="inline-flex items-center gap-1.5 rounded-sm border border-hairline bg-paper px-3 py-1.5 text-xs font-semibold text-hearth hover:bg-canvas cursor-pointer"
                >
                  <RotateCcw className="h-3.5 w-3.5" />
                  Reset Filters
                </button>
              )}
            </div>
          </div>

          {/* Seamless Persistent Filter & Sub-Service Bar */}
          <div className="mb-6 space-y-3">
            {hasActiveFilters && (
              <div className="flex flex-wrap items-center gap-2 text-xs text-muted">
                <span className="font-medium">Active:</span>
                {selectedCategorySlug && (
                  <span className="border border-teal/30 bg-teal-soft/70 px-2.5 py-0.5 rounded-sm font-semibold text-hearth">
                    {activeCategory?.name ?? selectedCategorySlug}
                  </span>
                )}
                {activeService && (
                  <span className="border border-teal/30 bg-teal-soft/70 px-2.5 py-0.5 rounded-sm font-semibold text-hearth">
                    {activeService.name}
                  </span>
                )}
                {submittedSearch && (
                  <span className="border border-hairline bg-paper px-2.5 py-0.5 rounded-sm font-medium text-hearth">
                    &ldquo;{submittedSearch}&rdquo;
                  </span>
                )}
                {selectedWard !== null && (
                  <span className="border border-hairline bg-paper px-2.5 py-0.5 rounded-sm font-medium text-hearth">
                    Ghorahi Ward {selectedWard}
                  </span>
                )}
              </div>
            )}

            {(selectedCategorySlug || submittedSearch) && services.length > 0 && (
              <div className="border border-hairline bg-paper px-4 py-3 rounded-sm flex flex-wrap items-center gap-2">
                <span className="text-[11px] font-bold uppercase tracking-wider text-subtle mr-1">
                  Services:
                </span>
                <button
                  type="button"
                  onClick={() => setSelectedServiceId('')}
                  className={`rounded-sm border px-2.5 py-1 text-xs font-semibold transition-colors cursor-pointer ${
                    !selectedServiceId
                      ? 'border-hearth bg-hearth text-white'
                      : 'border-hairline bg-canvas text-ink hover:border-hearth'
                  }`}
                >
                  All ({services.length})
                </button>
                {services.map((svc: ServiceItem) => {
                  const isSvcSelected = selectedServiceId === svc.id;
                  return (
                    <button
                      key={svc.id}
                      type="button"
                      onClick={() =>
                        setSelectedServiceId(isSvcSelected ? '' : svc.id)
                      }
                      className={`rounded-sm border px-2.5 py-1 text-xs font-medium transition-colors cursor-pointer ${
                        isSvcSelected
                          ? 'border-teal bg-teal text-white'
                          : 'border-hairline bg-canvas text-ink hover:border-hearth'
                      }`}
                    >
                      {svc.name}
                    </button>
                  );
                })}
              </div>
            )}
          </div>

          {techniciansQuery.isLoading ? (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
              {Array.from({ length: 3 }).map((_, idx) => (
                <div
                  key={idx}
                  className="border border-hairline bg-paper p-5 rounded-sm animate-pulse space-y-4"
                >
                  <div className="flex items-center gap-3">
                    <div className="h-11 w-11 rounded-full bg-hairline" />
                    <div className="space-y-2 flex-1">
                      <div className="h-4 w-32 bg-hairline rounded-xs" />
                      <div className="h-3 w-24 bg-hairline/70 rounded-xs" />
                    </div>
                  </div>
                  <div className="h-16 w-full bg-hairline/50 rounded-xs" />
                </div>
              ))}
            </div>
          ) : techniciansQuery.isError ? (
            <div className="border border-hairline bg-paper p-6 rounded-sm flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <p className="text-sm font-semibold text-hearth">
                  Unable to load verified technicians
                </p>
                <p className="text-xs text-muted mt-1">
                  {extractApiError(techniciansQuery.error)}
                </p>
              </div>
              <button
                type="button"
                onClick={() => void techniciansQuery.refetch()}
                className="inline-flex items-center gap-1.5 rounded-sm border border-hearth px-3.5 py-2 text-xs font-semibold text-hearth hover:bg-hearth hover:text-white cursor-pointer shrink-0"
              >
                <RotateCcw className="h-3.5 w-3.5" /> Try Again
              </button>
            </div>
          ) : filteredTechnicians.length === 0 ? (
            <div className="border border-hairline bg-paper p-8 rounded-sm text-center max-w-xl mx-auto">
              <p className="font-display text-base font-bold text-hearth">
                No verified technicians match these criteria yet
              </p>
              <p className="mt-1.5 text-xs text-muted leading-relaxed">
                {selectedWard !== null
                  ? 'Try viewing all Ghorahi wards or clearing your current service filter.'
                  : 'Try broadening your search keyword or clearing active filters.'}
              </p>
              {hasActiveFilters && (
                <div className="mt-4 flex flex-wrap justify-center gap-2">
                  {selectedWard !== null && (
                    <button
                      type="button"
                      onClick={() => setSelectedWard(null)}
                      className="rounded-sm bg-teal hover:bg-teal-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer"
                    >
                      Show All Ghorahi Wards
                    </button>
                  )}
                  <button
                    type="button"
                    onClick={clearAllFilters}
                    className="rounded-sm border border-hairline px-4 py-2 text-xs font-semibold text-hearth hover:bg-canvas cursor-pointer"
                  >
                    Clear All Filters
                  </button>
                </div>
              )}
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
              {filteredTechnicians.map((tech) => {
                const topOfferings = tech.services.slice(0, 2);
                const ratingNum = Number(tech.average_rating);
                return (
                  <article
                    key={tech.id}
                    className="border border-hairline bg-paper rounded-sm flex flex-col justify-between h-full hover:border-hearth/45 transition-colors"
                  >
                    <div className="p-5 flex-1 flex flex-col gap-3.5">
                      <div className="flex items-start justify-between gap-3">
                        <div className="flex items-center gap-3 min-w-0">
                          {tech.profile_photo ? (
                            <img
                              src={tech.profile_photo}
                              alt={tech.full_name}
                              className="h-11 w-11 rounded-full object-cover border border-hairline shrink-0"
                            />
                          ) : (
                            <div className="h-11 w-11 rounded-full bg-hearth text-white font-display font-bold text-sm flex items-center justify-center shrink-0">
                              {getInitials(tech.full_name)}
                            </div>
                          )}
                          <div className="min-w-0">
                            <div className="flex items-center gap-1.5">
                              <h3 className="font-display text-base font-bold text-hearth truncate">
                                {tech.full_name}
                              </h3>
                              {tech.is_verified && (
                                <ShieldCheck
                                  className="h-4 w-4 text-teal shrink-0"
                                  aria-label="Verified Technician"
                                />
                              )}
                            </div>
                            <div className="flex items-center gap-2 text-xs text-muted tabular-nums mt-0.5">
                              <span>
                                {tech.years_experience}{' '}
                                {tech.years_experience === 1 ? 'yr' : 'yrs'} exp
                              </span>
                              <span>&bull;</span>
                              {tech.total_reviews > 0 ? (
                                <span className="inline-flex items-center gap-1 font-semibold text-hearth">
                                  <Star className="h-3 w-3 fill-roof text-roof" />
                                  {ratingNum.toFixed(1)} ({tech.total_reviews})
                                </span>
                              ) : (
                                <span className="text-teal font-medium">Newly verified</span>
                              )}
                            </div>
                          </div>
                        </div>

                        <span
                          className={`inline-flex items-center gap-1.5 rounded-xs px-2 py-0.5 text-[11px] font-semibold shrink-0 ${
                            tech.is_available
                              ? 'bg-emerald-50 text-emerald-700'
                              : 'bg-slate-100 text-slate-600'
                          }`}
                        >
                          <span
                            className={`h-1.5 w-1.5 rounded-full ${
                              tech.is_available ? 'bg-emerald-600' : 'bg-slate-400'
                            }`}
                          />
                          {tech.is_available ? 'Available' : 'Busy'}
                        </span>
                      </div>

                      <p className="text-xs text-muted line-clamp-2 leading-relaxed min-h-[2.25rem]">
                        {tech.bio ||
                          'Verified Ghorahi specialist providing household service calls and itemized quotes.'}
                      </p>

                      <div className="mt-auto rounded-sm border border-hairline/80 bg-canvas px-3 py-2.5 space-y-1.5">
                        {topOfferings.length > 0 ? (
                          topOfferings.map((svc) => (
                            <div
                              key={svc.id}
                              className="flex items-baseline justify-between gap-2 text-xs"
                            >
                              <span className="font-semibold text-ink truncate">
                                {svc.service_name}
                              </span>
                              <span className="tabular-nums font-medium text-hearth shrink-0">
                                {formatPriceRange(svc.min_price, svc.max_price)}
                              </span>
                            </div>
                          ))
                        ) : (
                          <p className="text-xs text-subtle">Rates listed on profile</p>
                        )}
                        {tech.services.length > 2 && (
                          <p className="text-[11px] text-subtle">
                            +{tech.services.length - 2} additional services
                          </p>
                        )}
                      </div>
                    </div>

                    <div className="px-5 py-3 border-t border-hairline bg-paper flex items-center justify-between gap-2 text-xs">
                      <span className="text-muted truncate inline-flex items-center gap-1">
                        <MapPin className="h-3.5 w-3.5 text-subtle shrink-0" />
                        {formatWardList(tech)}
                      </span>
                      <button
                        type="button"
                        onClick={() => setInspectedTech(tech)}
                        className="font-semibold text-teal hover:text-teal-dark inline-flex items-center gap-1 shrink-0 cursor-pointer"
                      >
                        View Rates <ArrowRight className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </article>
                );
              })}
            </div>
          )}
        </section>
        )}

        {/* How Pricing Clarity Works */}
        <section
          id="pricing-model"
          className="border-t border-hairline bg-paper py-12 lg:py-14 mt-4"
        >
          <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div className="max-w-2xl mb-8">
              <p className="text-xs font-bold uppercase tracking-wider text-teal">
                How Booking &amp; Pricing Work
              </p>
              <h2 className="mt-1 font-display text-2xl sm:text-3xl font-bold tracking-tight text-hearth">
                Two honest ways to agree on a job—never guesswork
              </h2>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 border border-hairline rounded-sm divide-y md:divide-y-0 md:divide-x divide-hairline">
              <div className="p-6 lg:p-8 space-y-3.5">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-bold uppercase tracking-wider text-roof">
                    Option A &bull; Quote Before Work
                  </span>
                  <span className="text-xs font-medium text-muted">
                    Best for known jobs
                  </span>
                </div>
                <h3 className="font-display text-xl font-bold text-hearth">
                  Itemized Quotation Upfront
                </h3>
                <p className="text-sm text-muted leading-relaxed">
                  Describe the repair or installation. The technician sends an itemized
                  breakdown—labour, materials, and validity time—before any work starts.
                </p>
                <ul className="space-y-2 text-xs text-ink pt-1.5">
                  <li className="flex items-start gap-2">
                    <CheckCircle2 className="h-4 w-4 text-teal shrink-0 mt-0.5" />
                    Approve or decline the quote directly with zero pressure
                  </li>
                  <li className="flex items-start gap-2">
                    <CheckCircle2 className="h-4 w-4 text-teal shrink-0 mt-0.5" />
                    Agreed total is locked before repair begins
                  </li>
                </ul>
              </div>

              <div className="p-6 lg:p-8 space-y-3.5">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-bold uppercase tracking-wider text-teal">
                    Option B &bull; Inspection First
                  </span>
                  <span className="text-xs font-medium text-muted">
                    Best for fault diagnosis
                  </span>
                </div>
                <h3 className="font-display text-xl font-bold text-hearth">
                  Inspect On-Site, Then Agree
                </h3>
                <p className="text-sm text-muted leading-relaxed">
                  When an electrical fault, hidden leak, or motor issue needs hands-on
                  inspection first, schedule a visit and agree on final pricing on the
                  record.
                </p>
                <ul className="space-y-2 text-xs text-ink pt-1.5">
                  <li className="flex items-start gap-2">
                    <CheckCircle2 className="h-4 w-4 text-teal shrink-0 mt-0.5" />
                    Technician records diagnosis notes before work proceeds
                  </li>
                  <li className="flex items-start gap-2">
                    <CheckCircle2 className="h-4 w-4 text-teal shrink-0 mt-0.5" />
                    Every status transition stays logged for dispute protection
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </section>
      </main>

      {/* Grounded Footer */}
      <footer className="bg-hearth text-white">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10">
          <div className="flex flex-col md:flex-row md:items-center justify-between gap-6 pb-8 border-b border-white/15">
            <BrandLogo variant="inverted" showTagline />
            <p className="text-xs text-white/75 max-w-md leading-relaxed">
              Serving Ghorahi Sub-Metropolitan City (Wards 1–19), Dang, Nepal with verified
              tradespeople, transparent NPR quotations, and tracked job support.
            </p>
          </div>
          <div className="pt-6 flex flex-col sm:flex-row sm:items-center justify-between gap-3 text-xs text-white/65">
            <span>GharSewa &bull; Phase 1 Service Discovery Preview</span>
            <div className="flex items-center gap-5">
              <a href="#services" className="hover:text-white">
                Service Categories
              </a>
              <a href="#technicians" className="hover:text-white">
                Verified Technicians
              </a>
              <a href="#pricing-model" className="hover:text-white">
                Pricing Policy
              </a>
            </div>
          </div>
        </div>
      </footer>

      {/* Technician Rate & Ward Quick-Inspect Modal */}
      {inspectedTech && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label={`${inspectedTech.full_name} rates and coverage`}
          className="fixed inset-0 z-50 flex items-center justify-center bg-hearth/45 p-4"
        >
          <div className="w-full max-w-lg bg-paper border border-hairline rounded-sm overflow-hidden">
            <div className="px-5 py-4 border-b border-hairline flex items-start justify-between gap-4">
              <div>
                <div className="flex items-center gap-1.5">
                  <h3 className="font-display text-lg font-bold text-hearth">
                    {inspectedTech.full_name}
                  </h3>
                  {inspectedTech.is_verified && (
                    <ShieldCheck className="h-4 w-4 text-teal" />
                  )}
                </div>
                <p className="text-xs text-muted mt-0.5 tabular-nums">
                  {inspectedTech.years_experience} yrs experience &bull;{' '}
                  {inspectedTech.is_available ? 'Currently available' : 'Currently busy'}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setInspectedTech(null)}
                aria-label="Close modal"
                className="p-1 text-subtle hover:text-ink cursor-pointer"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <div className="p-5 space-y-4 max-h-[70vh] overflow-y-auto">
              {inspectedTech.bio && (
                <p className="text-sm text-muted leading-relaxed">{inspectedTech.bio}</p>
              )}

              <div>
                <p className="text-xs font-bold uppercase tracking-wider text-subtle mb-2">
                  Published Service Rates (NPR)
                </p>
                <div className="border border-hairline divide-y divide-hairline rounded-sm">
                  {inspectedTech.services.map((svc) => (
                    <div
                      key={svc.id}
                      className="px-3.5 py-2.5 flex items-center justify-between gap-3 text-xs"
                    >
                      <div>
                        <p className="font-semibold text-ink">{svc.service_name}</p>
                        <p className="text-subtle">{svc.category_name}</p>
                      </div>
                      <span className="font-semibold text-hearth tabular-nums shrink-0">
                        {formatPriceRange(svc.min_price, svc.max_price)}
                      </span>
                    </div>
                  ))}
                </div>
              </div>

              <div>
                <p className="text-xs font-bold uppercase tracking-wider text-subtle mb-1.5">
                  Service Coverage
                </p>
                <p className="text-xs text-ink">{formatWardList(inspectedTech)}</p>
              </div>
            </div>

            <div className="px-5 py-3.5 border-t border-hairline bg-canvas flex items-center justify-between gap-3">
              <span className="text-[11px] text-muted">
                Full Technician Profile &amp; Booking Flow is next once Screen 1 is approved.
              </span>
              <button
                type="button"
                onClick={() => setInspectedTech(null)}
                className="rounded-sm bg-teal hover:bg-teal-dark px-4 py-2 text-xs font-semibold text-white cursor-pointer shrink-0"
              >
                Done
              </button>
            </div>
          </div>
        </div>
      )}

      <CustomerAuthModal
        open={authModalOpen}
        onClose={() => setAuthModalOpen(false)}
        onAuthenticated={(u) => setCurrentUser(u)}
      />

      {choiceService && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-900/50 p-4">
          <div className="w-full max-w-md rounded-sm border border-hairline bg-paper shadow-xl p-5 space-y-4">
            <div className="flex items-start justify-between gap-3">
              <div>
                <p className="text-[11px] font-bold uppercase tracking-wider text-teal">
                  Choose How to Proceed
                </p>
                <h3 className="font-display text-lg font-bold text-hearth">{choiceService.name}</h3>
              </div>
              <button
                type="button"
                onClick={() => setChoiceService(null)}
                className="text-muted hover:text-hearth cursor-pointer"
                aria-label="Close"
              >
                <X className="h-5 w-5" />
              </button>
            </div>
            <p className="text-xs text-muted">
              You can talk directly with GHARSEWA Support on WhatsApp or Phone, or submit the booking form yourself.
            </p>
            <div className="space-y-2.5">
              <a
                href={buildWhatsAppUrl(
                  config?.support_whatsapp || '+9779800000000',
                  `Namaste GHARSEWA Support, I would like to enquire about ${choiceService.name}.`,
                )}
                target="_blank"
                rel="noreferrer"
                onClick={() => setChoiceService(null)}
                className="flex w-full items-center justify-center gap-2 rounded-sm bg-emerald-600 hover:bg-emerald-700 py-2.5 text-sm font-semibold text-white"
              >
                <MessageCircle className="h-4 w-4" />
                Option A: Enquire on WhatsApp
              </a>
              {config && (
                <a
                  href={buildTelUrl(config.support_phone)}
                  onClick={() => setChoiceService(null)}
                  className="flex w-full items-center justify-center gap-2 rounded-sm border border-hairline bg-canvas hover:bg-paper py-2.5 text-sm font-semibold text-hearth"
                >
                  <Phone className="h-4 w-4 text-teal" />
                  Call Support ({config.support_phone})
                </a>
              )}
              <button
                type="button"
                onClick={() => {
                  const svc = choiceService;
                  setChoiceService(null);
                  setRequestService(svc);
                }}
                className="flex w-full items-center justify-center gap-2 rounded-sm bg-hearth hover:bg-teal-dark py-2.5 text-sm font-semibold text-white cursor-pointer"
              >
                Option B: Fill Booking Form
                <ArrowRight className="h-4 w-4" />
              </button>
            </div>
          </div>
        </div>
      )}

      <ServiceRequestModal
        service={requestService}
        user={currentUser}
        config={config}
        onClose={() => setRequestService(null)}
        onOpenAuth={() => setAuthModalOpen(true)}
        onSuccess={() => setBookingsOpen(true)}
      />

      <MyBookingsDrawer
        open={bookingsOpen}
        user={currentUser}
        config={config}
        onClose={() => setBookingsOpen(false)}
      />
    </div>
  );
}

function ManagedServiceCard({
  service,
  ward,
  whatsappNumber,
  onRequest,
}: {
  service: ServiceItem;
  ward: number | null;
  whatsappNumber?: string;
  onRequest: () => void;
}) {
  const availQuery = useQuery({
    queryKey: ['public-service-availability', service.id, ward],
    queryFn: () =>
      discoveryApi.getServiceAvailability(
        service.id,
        ward ? { ward_number: ward } : undefined,
      ),
  });
  const availStatus = availQuery.data?.availability_status;
  const badgeStyle =
    availStatus === 'AVAILABLE'
      ? 'bg-emerald-50 text-emerald-700'
      : availStatus === 'LIMITED'
        ? 'bg-amber-50 text-amber-800'
        : 'bg-slate-100 text-slate-600';
  const badgeLabel =
    availStatus === 'AVAILABLE'
      ? 'Available'
      : availStatus === 'LIMITED'
        ? 'Limited Availability'
        : availQuery.isLoading
          ? 'Checking...'
          : 'Unavailable';

  return (
    <article className="border border-hairline bg-paper rounded-sm p-5 flex flex-col justify-between gap-4 hover:border-hearth/45 transition-colors">
      <div className="space-y-2">
        <div className="flex items-start justify-between gap-2">
          <div>
            <p className="text-[11px] font-bold uppercase tracking-wider text-subtle">
              {service.category_name}
            </p>
            <h3 className="font-display text-base font-bold text-hearth">{service.name}</h3>
          </div>
          <span className={`rounded-xs px-2 py-0.5 text-[11px] font-semibold shrink-0 ${badgeStyle}`}>
            {badgeLabel}
          </span>
        </div>
        <p className="text-xs text-muted leading-relaxed">
          {service.description ||
            'Verified GHARSEWA home service with Support coordination and upfront Price Estimate.'}
        </p>
      </div>
      <div className="pt-2 border-t border-hairline flex flex-wrap items-center justify-between gap-2 text-xs">
        <a
          href={buildWhatsAppUrl(
            whatsappNumber || '+9779800000000',
            `Namaste GHARSEWA Support, I would like to enquire about ${service.name}.`,
          )}
          target="_blank"
          rel="noreferrer"
          className="inline-flex items-center gap-1 font-semibold text-emerald-700 hover:underline"
        >
          <MessageCircle className="h-3.5 w-3.5" />
          Enquire on WhatsApp
        </a>
        <button
          type="button"
          onClick={onRequest}
          className="inline-flex items-center gap-1 font-semibold text-teal hover:text-teal-dark cursor-pointer"
        >
          Request Service <ArrowRight className="h-3.5 w-3.5" />
        </button>
      </div>
    </article>
  );
}
