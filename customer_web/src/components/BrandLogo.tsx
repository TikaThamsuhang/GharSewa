interface BrandLogoProps {
  variant?: 'default' | 'inverted';
  showTagline?: boolean;
}

/**
 * Compact geometric GharSewa lockup matching the Logo Showcase:
 * Deep Hearth Teal G + Roof Amber angled roof & 4-pane window paired with
 * crisp Outfit wordmark (balanced proportions, never stretched) and subtle roof bar.
 */
export function BrandLogo({
  variant = 'default',
  showTagline = false,
}: BrandLogoProps) {
  const isInverted = variant === 'inverted';

  return (
    <div className="inline-flex items-center gap-2.5 select-none">
      <svg
        width="38"
        height="38"
        viewBox="0 0 64 64"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
        aria-hidden="true"
        className="shrink-0"
      >
        {/* Pitched roof */}
        <path
          d="M10 26L32 10L54 26V33L32 17L10 33V26Z"
          fill="#F5820D"
        />
        {/* 4-pane window */}
        <rect x="26" y="23" width="5" height="5" rx="0.7" fill="#F5820D" />
        <rect x="33" y="23" width="5" height="5" rx="0.7" fill="#F5820D" />
        <rect x="26" y="30" width="5" height="5" rx="0.7" fill="#F5820D" />
        <rect x="33" y="30" width="5" height="5" rx="0.7" fill="#F5820D" />
        {/* Geometric G foundation */}
        <path
          d="M11 36.5V41C11 50.9 19.8 57 32 57C43.5 57 52 50.4 52 40.5V37.5H32.5V43.5H45.2C44 48.2 38.9 51 32 51C23.5 51 17.5 46.7 17.5 39.8V32.5L11 36.5Z"
          fill={isInverted ? '#FFFFFF' : '#073B3E'}
        />
      </svg>

      <div className="leading-none">
        <div className="font-brand text-[1.38rem] font-extrabold tracking-[-0.025em] inline-flex items-baseline">
          <span className={isInverted ? 'text-white' : 'text-hearth'}>Ghar</span>
          <span className="relative text-roof">
            Sewa
            <span
              aria-hidden="true"
              className="block h-[2.5px] w-full bg-roof/85 rounded-full mt-[1px]"
            />
          </span>
        </div>

        <p
          className={`mt-1 text-[9.5px] font-semibold tracking-[0.09em] uppercase ${
            isInverted ? 'text-white/70' : 'text-subtle'
          }`}
        >
          {showTagline ? 'Your Home, Our Responsibility' : 'Ghorahi, Dang'}
        </p>
      </div>
    </div>
  );
}
